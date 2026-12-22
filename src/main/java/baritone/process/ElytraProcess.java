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

package baritone.process;

import baritone.Baritone;
import baritone.api.IBaritone;
import baritone.api.event.events.*;
import baritone.api.event.events.type.EventState;
import baritone.api.event.listener.AbstractGameEventListener;
import baritone.api.pathing.goals.Goal;
import baritone.api.pathing.goals.GoalBlock;
import baritone.api.pathing.goals.GoalXZ;
import baritone.api.pathing.goals.GoalYLevel;
import baritone.api.pathing.movement.IMovement;
import baritone.api.pathing.path.IPathExecutor;
import baritone.api.process.IBaritoneProcess;
import baritone.api.process.IElytraProcess;
import baritone.api.process.PathingCommand;
import baritone.api.process.PathingCommandType;
import baritone.api.utils.BetterBlockPos;
import baritone.api.utils.Rotation;
import baritone.api.utils.RotationUtils;
import baritone.api.utils.input.Input;
import baritone.pathing.movement.CalculationContext;
import baritone.pathing.movement.movements.MovementFall;
import baritone.process.elytra.*;
import baritone.utils.BaritoneProcessHelper;
import baritone.utils.PathingCommandContext;
import net.minecraft.ChatFormatting;
import net.minecraft.core.BlockPos;
import net.minecraft.core.NonNullList;
import net.minecraft.world.entity.EquipmentSlot;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.item.Items;
import net.minecraft.world.level.Level;
import net.minecraft.world.level.block.AirBlock;
import net.minecraft.world.level.block.Block;
import net.minecraft.world.level.block.Blocks;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.level.chunk.ChunkSource;
import net.minecraft.world.level.chunk.LevelChunk;
import net.minecraft.world.level.chunk.LevelChunkSection;
import net.minecraft.world.level.dimension.DimensionType;
import net.minecraft.world.level.levelgen.Heightmap;
import net.minecraft.world.phys.Vec3;

import java.util.*;
import java.util.concurrent.Semaphore;
import java.util.concurrent.TimeUnit;

import static baritone.api.pathing.movement.ActionCosts.COST_INF;

public class ElytraProcess extends BaritoneProcessHelper implements IBaritoneProcess, IElytraProcess, AbstractGameEventListener {
    public State state;
    private boolean goingToLandingSpot;
    private BetterBlockPos landingSpot;
    private boolean reachedGoal; // this basically just prevents potential notification spam
    private Goal goal;
    private ElytraBehavior behavior;
    private NetherPathfinderContext npfContext;
    private boolean predictingTerrain;
    private boolean allowTight;
    private boolean allowAboveBuildLimit;
    private boolean allowAboveRoof;
    private final Semaphore npfSema = new Semaphore(1);

    private static final int SHORT_LANDING_COLUMN_HEIGHT = 15;
    private static final int LONG_LANDING_COLUMN_HEIGHT = 39;
    private static final int LANDING_BUBBLE_RADIUS = 4; // how far the air around the aim point has to reach in each direction
    private static final long LANDING_SEARCH_BUDGET_NANOS = TimeUnit.MILLISECONDS.toNanos(2);
    private static final int LANDING_SEARCH_RETRY_TICKS = 200;
    private static final int BAD_LANDING_SPOT_RADIUS = 8;
    private int landingColumnHeight = SHORT_LANDING_COLUMN_HEIGHT;
    private Set<BetterBlockPos> badLandingSpots = new HashSet<>();
    private LandingSearch landingSearch;
    private int landingSearchPause; // ticks left before looking again, after a search that found nothing
    private boolean landingSearchCameUpEmpty;
    private ElytraBehavior landingApproach; // has a landing spot for a destination, and no path to it yet

    @Override
    public void onLostControl() {
        onLostControl(true);
    }

    public void onLostControl(boolean destroyNpf) {
        this.state = State.START_FLYING; // TODO: null state?
        this.goingToLandingSpot = false;
        this.landingSpot = null;
        this.landingSearch = null;
        this.landingSearchPause = 0;
        this.landingSearchCameUpEmpty = false;
        this.reachedGoal = false;
        this.goal = null;
        this.abandonLandingApproach();
        destroyBehaviorAsync();
        if (destroyNpf) {
            destroyNpfContextAsync();
        }
    }

    private ElytraProcess(Baritone baritone) {
        super(baritone);
        baritone.getGameEventHandler().registerEventListener(this);
    }

    public static IElytraProcess create(final Baritone baritone) {
        return new ElytraProcess(baritone);
    }

    @Override
    public boolean isActive() {
        return this.behavior != null;
    }

    @Override
    public void resetState() {
        BlockPos destination = this.currentDestination();
        this.onLostControl();
        if (destination != null) {
            this.pathTo(destination);
            this.repackChunks();
        }
    }

    private static final String AUTO_JUMP_FAILURE_MSG = "Failed to compute a walking path to a spot to jump off from. Consider starting from a higher location, near an overhang. Or, you can disable elytraAutoJump and just manually begin gliding.";

    @Override
    public PathingCommand onTick(boolean calcFailed, boolean isSafeToCancel) {
        try {
            final long seedSetting = Baritone.settings().elytraNetherSeed.value;
            if (seedSetting != this.behavior.npfContext.getSeed()) {
                logDirect("Nether seed changed, recalculating path");
                this.resetState();
            }
            if (predictingTerrain != Baritone.settings().elytraPredictTerrain.value && ctx.player().level().dimension() == Level.NETHER) {
                logDirect("elytraPredictTerrain setting changed, recalculating path from scratch");
                predictingTerrain = Baritone.settings().elytraPredictTerrain.value;
                this.resetState();
            }
            if (allowTight != Baritone.settings().elytraAllowTightSpaces.value) {
                logDirect("elytraAllowTightSpaces setting changed, recalculating path from scratch");
                allowTight = Baritone.settings().elytraAllowTightSpaces.value;
                this.resetState();
            }
            if (allowAboveBuildLimit != Baritone.settings().elytraAllowAboveBuildLimit.value) {
                logDirect("elytraAllowAboveBuildLimit setting changed, recalculating path from scratch");
                allowAboveBuildLimit = Baritone.settings().elytraAllowAboveBuildLimit.value;
                this.resetState();
            }
            if (allowAboveRoof != Baritone.settings().elytraAllowAboveRoof.value && ctx.player().level().dimension() == Level.NETHER) {
                logDirect("elytraAllowAboveRoof setting changed, recalculating path from scratch");
                allowAboveRoof = Baritone.settings().elytraAllowAboveRoof.value;
                this.resetState();
            }
        } catch (IllegalArgumentException e) {
            logDirect(e.getMessage(), ChatFormatting.RED);
            return new PathingCommand(null, PathingCommandType.CANCEL_AND_SET_GOAL);
        }

        if (this.landingApproach != null && !this.landingApproach.pathManager.getPath().isEmpty()) {
            // the way to the landing spot is known, so from this tick on that is the path to fly
            logDirect("Found potential landing spot.");
            final ElytraBehavior arrived = this.behavior;
            this.behavior = this.landingApproach;
            this.landingApproach = null;
            this.landingSpot = this.behavior.destination;
            this.goingToLandingSpot = true;
            this.reachedGoal = false;
            Baritone.getExecutor().execute(arrived::destroy);
        }

        this.behavior.onTick();

        if (calcFailed) {
            onLostControl();
            logDirect(AUTO_JUMP_FAILURE_MSG);
            return new PathingCommand(null, PathingCommandType.CANCEL_AND_SET_GOAL);
        }

        boolean safetyLanding = false;
        if (ctx.player().isFallFlying() && shouldLandForSafety()) {
            if (Baritone.settings().elytraAllowEmergencyLand.value) {
                logDirect("Emergency landing - almost out of elytra durability or fireworks");
                safetyLanding = true;
            } else {
                logDirect("almost out of elytra durability or fireworks, but I'm going to continue since elytraAllowEmergencyLand is false");
            }
        }
        if (ctx.player().isFallFlying() && this.state != State.LANDING && (this.behavior.pathManager.isComplete() || safetyLanding)) {
            final BetterBlockPos last = this.behavior.pathManager.path.getLast();
            if (last != null && (ctx.player().position().distanceToSqr(last.getCenter()) < (48 * 48) || safetyLanding) && (!goingToLandingSpot || (safetyLanding && this.landingSpot == null)) && this.landingApproach == null) {
                // until this finds somewhere and the way there is known, we keep orbiting the last node
                final BetterBlockPos landingSpot = findSafeLandingSpot(ctx.playerFeet());
                if (landingSpot != null) {
                    this.approachLandingSpot(landingSpot);
                }
            }

            if (last != null && ctx.player().position().distanceToSqr(last.getCenter()) < 1) {
                if (Baritone.settings().notificationOnPathComplete.value && !reachedGoal) {
                    logNotification("Pathing complete", false);
                }
                if (Baritone.settings().disconnectOnArrival.value && !reachedGoal) {
                    // don't be active when the user logs back in
                    this.onLostControl();
                    ctx.world().disconnect();
                    return new PathingCommand(null, PathingCommandType.CANCEL_AND_SET_GOAL);
                }
                reachedGoal = true;

                // we are goingToLandingSpot and we are in the last node of the path
                if (this.goingToLandingSpot && landingSpot != null) {
                    this.state = State.LANDING;
                    logDirect("Above the landing spot, landing...");
                }
            }
        }

        if (this.state == State.LANDING) {
            final BetterBlockPos endPos = this.landingSpot != null ? this.landingSpot : behavior.pathManager.path.getLast();
            if (ctx.player().isFallFlying() && endPos != null) {
                Vec3 from = ctx.player().position();
                Vec3 to = new Vec3(((double) endPos.x) + 0.5, from.y, ((double) endPos.z) + 0.5);
                Rotation rotation = RotationUtils.calcRotationFromVec3d(from, to, ctx.playerRotations());
                baritone.getLookBehavior().updateTarget(new Rotation(rotation.getYaw(), 0), false); // this will be overwritten, probably, by behavior tick

                if (ctx.player().position().y < endPos.y - this.landingColumnHeight) {
                    logDirect("bad landing spot, trying again...");
                    landingSpotIsBad(endPos);
                }
            }
        }

        if (ctx.player().isFallFlying()) {
            behavior.landingMode = this.state == State.LANDING;
            this.goal = null;
            baritone.getInputOverrideHandler().clearAllKeys();
            // every tick that doesn't steer flies wherever the free look camera points
            this.behavior.npfContext.acquireReadLock();
            try {
                behavior.tick();
            } finally {
                this.behavior.npfContext.releaseReadLock();
            }
            return new PathingCommand(null, PathingCommandType.CANCEL_AND_SET_GOAL);
        } else if (this.state == State.LANDING) {
            if (ctx.playerMotion().multiply(1, 0, 1).length() > 0.001) {
                logDirect("Landed, but still moving, waiting for velocity to die down... ");
                baritone.getInputOverrideHandler().setInputForceState(Input.SNEAK, true);
                return new PathingCommand(null, PathingCommandType.REQUEST_PAUSE);
            }
            logDirect("Done :)");
            baritone.getInputOverrideHandler().clearAllKeys();
            this.onLostControl();
            return new PathingCommand(null, PathingCommandType.REQUEST_PAUSE);
        }

        if (this.state == State.FLYING || this.state == State.START_FLYING) {
            this.state = ctx.player().onGround() && Baritone.settings().elytraAutoJump.value
                    ? State.LOCATE_JUMP
                    : State.START_FLYING;
        }

        if (this.state == State.LOCATE_JUMP) {
            if (shouldLandForSafety()) {
                logDirect("Not taking off, because elytra durability or fireworks are so low that I would immediately emergency land anyway.");
                onLostControl();
                return new PathingCommand(null, PathingCommandType.CANCEL_AND_SET_GOAL);
            }
            if (this.goal == null) {
                this.goal = new GoalYLevel(31);
            }
            final IPathExecutor executor = baritone.getPathingBehavior().getCurrent();
            if (executor != null && executor.getPath().getGoal() == this.goal) {
                final IMovement fall = executor.getPath().movements().stream()
                        .filter(movement -> movement instanceof MovementFall)
                        .findFirst().orElse(null);

                if (fall != null) {
                    final BetterBlockPos from = new BetterBlockPos(
                            (fall.getSrc().x + fall.getDest().x) / 2,
                            (fall.getSrc().y + fall.getDest().y) / 2,
                            (fall.getSrc().z + fall.getDest().z) / 2
                    );
                    behavior.pathManager.pathToDestination(from).whenComplete((result, ex) -> {
                        if (ex == null) {
                            this.state = State.GET_TO_JUMP;
                            return;
                        }
                        onLostControl();
                    });
                    this.state = State.PAUSE;
                } else {
                    onLostControl();
                    logDirect(AUTO_JUMP_FAILURE_MSG);
                    return new PathingCommand(null, PathingCommandType.CANCEL_AND_SET_GOAL);
                }
            }
            return new PathingCommandContext(this.goal, PathingCommandType.SET_GOAL_AND_PAUSE, new WalkOffCalculationContext(baritone));
        }

        // yucky
        if (this.state == State.PAUSE) {
            return new PathingCommand(null, PathingCommandType.REQUEST_PAUSE);
        }

        if (this.state == State.GET_TO_JUMP) {
            final IPathExecutor executor = baritone.getPathingBehavior().getCurrent();
            // TODO 1.21.5: replace `ctx.player().getDeltaMovement().y < -0.377` with `ctx.player().fallDistance > 1.0f`
            final boolean canStartFlying = ctx.player().getDeltaMovement().y < -0.377
                    && !isSafeToCancel
                    && executor != null
                    && executor.getPath().movements().get(executor.getPosition()) instanceof MovementFall;

            if (canStartFlying) {
                this.state = State.START_FLYING;
            } else {
                return new PathingCommand(null, PathingCommandType.SET_GOAL_AND_PATH);
            }
        }

        if (this.state == State.START_FLYING) {
            if (!isSafeToCancel) {
                // owned
                baritone.getPathingBehavior().secretInternalSegmentCancel();
            }
            baritone.getInputOverrideHandler().clearAllKeys();
            // TODO 1.21.5: replace `ctx.player().getDeltaMovement().y < -0.377` with `ctx.player().fallDistance > 1.0f`
            if (ctx.player().getDeltaMovement().y < -0.377) {
                baritone.getInputOverrideHandler().setInputForceState(Input.JUMP, true);
            }
        }
        return new PathingCommand(null, PathingCommandType.CANCEL_AND_SET_GOAL);
    }

    public void landingSpotIsBad(BetterBlockPos endPos) {
        badLandingSpots.add(endPos);
        if (this.landingApproach != null && endPos.equals(this.landingApproach.destination)) {
            // never set off for this one, so the search carries on from the next column
            this.abandonLandingApproach();
        } else if (endPos.equals(this.landingSpot)) {
            goingToLandingSpot = false;
            this.landingSpot = null;
            this.landingSearch = null;
            this.state = State.FLYING;
        }
    }

    /**
     * Starts working out how to fly to a landing spot. The path we have keeps being flown until that is known: a
     * behavior with no path yet does not steer, and a tick that does not steer flies wherever the camera points.
     */
    private void approachLandingSpot(BetterBlockPos spot) {
        final ElytraBehavior approach = new ElytraBehavior(this.baritone, this, this.getNpfContext(), spot, true);
        this.landingApproach = approach;
        approach.pathManager.pathToDestination().whenComplete((result, ex) -> {
            if (ex != null) {
                ctx.minecraft().execute(() -> {
                    if (this.landingApproach == approach) {
                        this.landingSpotIsBad(spot);
                    }
                });
            }
        });
    }

    private void abandonLandingApproach() {
        final ElytraBehavior approach = this.landingApproach;
        if (approach != null) {
            this.landingApproach = null;
            Baritone.getExecutor().execute(approach::destroy);
        }
    }

    private void destroyBehaviorAsync() {
        ElytraBehavior behavior = this.behavior;
        if (behavior != null) {
            this.behavior = null;
            Baritone.getExecutor().execute(() -> {
                behavior.destroy();
            });
        }
    }

    @Override
    public double priority() {
        return 0; // higher priority than CustomGoalProcess
    }

    @Override
    public String displayName0() {
        return "Elytra - " + this.state.description;
    }

    @Override
    public void repackChunks() {
        if (this.npfContext == null) return;

        ChunkSource chunkProvider = ctx.world().getChunkSource();
        BetterBlockPos playerPos = ctx.playerFeet();

        int playerChunkX = playerPos.getX() >> 4;
        int playerChunkZ = playerPos.getZ() >> 4;

        int minX = playerChunkX - 40;
        int minZ = playerChunkZ - 40;
        int maxX = playerChunkX + 40;
        int maxZ = playerChunkZ + 40;

        for (int x = minX; x <= maxX; x++) {
            for (int z = minZ; z <= maxZ; z++) {
                LevelChunk chunk = chunkProvider.getChunk(x, z, false);

                if (chunk != null && !chunk.isEmpty()) {
                    npfContext.queueForPacking(chunk);
                }
            }
        }
    }

    @Override
    public BlockPos currentDestination() {
        return this.behavior != null ? this.behavior.destination : null;
    }

    @Override
    public List<BetterBlockPos> getPath() {
        return this.behavior != null ? behavior.pathManager.getPath() : Collections.emptyList();
    }

    @Override
    public void pathTo(BlockPos destination) {
        if (!isSupportedPos(destination)) {
            throw new IllegalArgumentException("The goal must be within bounds to use elytra flight.");
        }

        if (ctx.player() != null && !isSupportedPos(ctx.playerFeet())) {
            throw new IllegalArgumentException("The player must be within bounds to use elytra flight.");
        }

        this.badLandingSpots.clear();
        this.pathTo0(destination, false);
    }

    private void pathTo0(BlockPos destination, boolean appendDestination) {
        if (ctx.player() == null) {
            return;
        }
        this.onLostControl(false);
        this.predictingTerrain = ctx.player().level().dimension() == Level.NETHER && Baritone.settings().elytraPredictTerrain.value;
        this.allowTight = Baritone.settings().elytraAllowTightSpaces.value;
        this.allowAboveBuildLimit = Baritone.settings().elytraAllowAboveBuildLimit.value;
        this.allowAboveRoof = Baritone.settings().elytraAllowAboveRoof.value;
        this.behavior = new ElytraBehavior(this.baritone, this, getNpfContext(), destination, appendDestination);

        if (ctx.world() != null) {
            this.repackChunks();
        }
        this.behavior.pathTo();
    }

    @Override
    public void pathTo(Goal iGoal) {
        final int x;
        final int y;
        final int z;
        if (iGoal instanceof GoalXZ) {
            GoalXZ goal = (GoalXZ) iGoal;
            x = goal.getX();
            // ElytraBehavior will automatically change the destination height depending on if we're above or below the roof
            y = 64;
            z = goal.getZ();
        } else if (iGoal instanceof GoalBlock) {
            GoalBlock goal = (GoalBlock) iGoal;
            x = goal.x;
            y = goal.y;
            z = goal.z;
        } else {
            throw new IllegalArgumentException("The goal must be a GoalXZ or GoalBlock");
        }

        this.pathTo((new BlockPos(x, y, z)));
    }

    private boolean isSupportedPos(BlockPos pos) {
        final boolean isNether = ctx.world().dimension() == Level.NETHER;
        final int minY = ctx.world().dimensionType().minY();
        final int maxY = (isNether && !Baritone.settings().elytraAllowAboveRoof.value) ? 127 : Math.min(minY + 384, ctx.world().dimensionType().height() + minY);

        final boolean aboveRoof = Baritone.settings().elytraAllowAboveRoof.value;
        final boolean aboveBuild = Baritone.settings().elytraAllowAboveBuildLimit.value;

        final boolean enforceMaxY = isNether ? !(aboveRoof && aboveBuild) : !aboveBuild;

        if (pos.getY() < minY) {
            return false;
        }

        return !enforceMaxY || pos.getY() < maxY;
    }

    private boolean shouldLandForSafety() {
        ItemStack chest = ctx.player().getItemBySlot(EquipmentSlot.CHEST);
        if (chest.getItem() != Items.ELYTRA || chest.getMaxDamage() - chest.getDamageValue() < Baritone.settings().elytraMinimumDurability.value) {
            // elytrabehavior replaces when durability <= minimumDurability, so if durability < minimumDurability then we can reasonably assume that the elytra will soon be broken without replacement
            return true;
        }

        NonNullList<ItemStack> inv = ctx.player().getInventory().items;
        int qty = 0;
        for (int i = 0; i < 36; i++) {
            if (ElytraBehavior.isFireworks(inv.get(i))) {
                qty += inv.get(i).getCount();
            }
        }
        if (qty <= Baritone.settings().elytraMinFireworksBeforeLanding.value) {
            return true;
        }
        return false;
    }

    @Override
    public boolean isLoaded() {
        return true;
    }

    @Override
    public boolean isSafeToCancel() {
        return !this.isActive() || !(this.state == State.FLYING || this.state == State.START_FLYING);
    }

    public enum State {
        LOCATE_JUMP("Finding spot to jump off"),
        PAUSE("Waiting for elytra path"),
        GET_TO_JUMP("Walking to takeoff"),
        START_FLYING("Begin flying"),
        FLYING("Flying"),
        LANDING("Landing");

        public final String description;

        State(String desc) {
            this.description = desc;
        }
    }

    @Override
    public void onRenderPass(RenderEvent event) {
        if (this.behavior != null) this.behavior.onRenderPass(event);
    }

    @Override
    public void onWorldEvent(WorldEvent event) {
        if (event.getWorld() != null && event.getState() == EventState.POST) {
            // Exiting the world, just destroy
            destroyBehaviorAsync();
        }
    }

    @Override
    public void onChunkEvent(ChunkEvent event) {
        if (event.isPostPopulate()) {
            // somewhere a search that found nothing hasn't looked
            this.landingSearchPause = 0;
        }
        if (this.behavior != null) this.behavior.onChunkEvent(event);
    }

    @Override
    public void onBlockChange(BlockChangeEvent event) {
        if (this.behavior != null) this.behavior.onBlockChange(event);
    }

    @Override
    public void onReceivePacket(PacketEvent event) {
        if (this.behavior != null) this.behavior.onReceivePacket(event);
    }

    @Override
    public void onPostTick(TickEvent event) {
        IBaritoneProcess procThisTick = baritone.getPathingControlManager().mostRecentInControl().orElse(null);
        if (this.behavior != null && procThisTick == this) this.behavior.onPostTick(event);
    }

    /**
     * Custom calculation context which makes the player fall into lava
     */
    public static final class WalkOffCalculationContext extends CalculationContext {

        public WalkOffCalculationContext(IBaritone baritone) {
            super(baritone, true);
            this.allowFallIntoLava = true;
            this.minFallHeight = 8;
            this.maxFallHeightNoWater = 10000;
        }

        @Override
        public double costOfPlacingAt(int x, int y, int z, BlockState current) {
            return COST_INF;
        }

        @Override
        public double breakCostMultiplierAt(int x, int y, int z, BlockState current) {
            return COST_INF;
        }

        @Override
        public double placeBucketCost() {
            return COST_INF;
        }
    }

    private static boolean isInBounds(Level dim, BlockPos pos) {
        DimensionType dimType = dim.dimensionType();
        int minY = dimType.minY();
        int maxY = (dim.dimension() == Level.NETHER && !Baritone.settings().elytraAllowAboveRoof.value) ? 127 : Math.min(minY + 384, dimType.height() + minY);
        return pos.getY() >= minY && pos.getY() < maxY;
    }

    private boolean isSafeBlock(Block block) {
        return block == Blocks.NETHERRACK || block == Blocks.GRAVEL || block == Blocks.SOUL_SAND || block == Blocks.SOUL_SOIL || (block == Blocks.NETHER_BRICKS && Baritone.settings().elytraAllowLandOnNetherFortress.value)
                || block == Blocks.CRIMSON_NYLIUM || block == Blocks.WARPED_NYLIUM || block == Blocks.BASALT || block == Blocks.BLACKSTONE
                || block == Blocks.STONE || block == Blocks.DEEPSLATE || block == Blocks.GRASS_BLOCK || block == Blocks.SAND || block == Blocks.RED_SAND || block == Blocks.TERRACOTTA
                || block == Blocks.SNOW || block == Blocks.ICE || block == Blocks.MYCELIUM || block == Blocks.PODZOL
                || block == Blocks.DARK_OAK_LEAVES || block == Blocks.JUNGLE_LEAVES
                || block == Blocks.END_STONE || block == Blocks.BEDROCK
                || block == Blocks.OBSIDIAN || block == Blocks.COBBLESTONE;
    }

    private boolean isSafeBlock(BlockPos pos) {
        return isSafeBlock(ctx.world().getBlockState(pos).getBlock());
    }

    private boolean isAtEdge(BlockPos pos) {
        return !isSafeBlock(pos.north())
                || !isSafeBlock(pos.south())
                || !isSafeBlock(pos.east())
                || !isSafeBlock(pos.west())
                // corners
                || !isSafeBlock(pos.north().west())
                || !isSafeBlock(pos.north().east())
                || !isSafeBlock(pos.south().west())
                || !isSafeBlock(pos.south().east());
    }

    /**
     * How far out from the middle of its column a descent has to have room, by how far below the aim point it has
     * sunk. The glide into the aim point turns into a spiral, which is still as wide as the bubble around the aim
     * point for a few blocks below it, and it is most of the way down before it has closed up into a straight drop.
     * These cover all but a few in a hundred of the landings they were measured over.
     */
    private static int descentRadius(int depth) {
        if (depth <= 6) {
            return LANDING_BUBBLE_RADIUS;
        }
        if (depth <= 8) {
            return 3;
        }
        if (depth <= 13) {
            return 2;
        }
        return 1;
    }

    /**
     * Anything in the way down gets landed on instead of the block we picked, and then slid off of.
     *
     * @param pos    the block to land on
     * @param height how far above it the aim point is
     */
    private boolean isDescentClear(BlockPos pos, int height) {
        BlockPos.MutableBlockPos mut = new BlockPos.MutableBlockPos();
        for (int y = 1; y <= height + LANDING_BUBBLE_RADIUS; y++) {
            final int radius = descentRadius(height - y);
            for (int x = -radius; x <= radius; x++) {
                for (int z = -radius; z <= radius; z++) {
                    mut.set(pos.getX() + x, pos.getY() + y, pos.getZ() + z);
                    if (!(ctx.world().getBlockState(mut).getBlock() instanceof AirBlock)) {
                        return false;
                    }
                }
            }
        }
        return true;
    }

    /**
     * Spends this tick's share of time on the search for a landing spot, starting one if there isn't one.
     *
     * @return somewhere to aim for, that many blocks of air above the block to land on, if this tick found one
     */
    private BetterBlockPos findSafeLandingSpot(BetterBlockPos start) {
        if (this.landingSearchPause > 0) {
            this.landingSearchPause--;
            return null;
        }
        final boolean aboveTerrain = ctx.player().getY() > ctx.world().getHeight(Heightmap.Types.MOTION_BLOCKING, start.getX(), start.getZ());
        if (this.landingSearch == null || !this.landingSearch.isCompatible(aboveTerrain)) {
            if (this.landingSearch == null && !this.landingSearchCameUpEmpty) {
                logDirect("Path complete, searching for safe landing spot...");
            }
            this.landingSearch = new LandingSearch(isChunkLoaded(this.behavior.destination) ? this.behavior.destination : start, aboveTerrain);
        }

        final BetterBlockPos landingSpot = this.landingSearch.advance();
        if (landingSpot != null) {
            this.landingColumnHeight = this.landingSearch.columnHeight;
            this.landingSearchCameUpEmpty = false;
        } else if (this.landingSearch.exhausted) {
            if (!this.landingSearchCameUpEmpty) {
                logDirect("No safe landing spot in the loaded chunks. Staying in the air, and looking again when more load or every " + (LANDING_SEARCH_RETRY_TICKS / 20) + " seconds");
            }
            // with nowhere else left, the ones that didn't work out are worth another go
            this.badLandingSpots.clear();
            this.landingSearchCameUpEmpty = true;
            this.landingSearch = null;
            this.landingSearchPause = LANDING_SEARCH_RETRY_TICKS;
        }
        return landingSpot;
    }

    /**
     * A spot we couldn't get to, or that we missed, is usually one of many in the same cave or on the same ledge.
     * Without this the search offers each of those in turn, and every one costs a path calculation to turn down.
     */
    private boolean isNearBadLandingSpot(BetterBlockPos aim) {
        for (BetterBlockPos bad : badLandingSpots) {
            if (Math.abs(bad.x - aim.x) <= BAD_LANDING_SPOT_RADIUS && Math.abs(bad.y - aim.y) <= BAD_LANDING_SPOT_RADIUS && Math.abs(bad.z - aim.z) <= BAD_LANDING_SPOT_RADIUS) {
                return true;
            }
        }
        return false;
    }

    private boolean isChunkLoaded(BetterBlockPos pos) {
        return ctx.world().getChunkSource().hasChunk(pos.x >> 4, pos.z >> 4);
    }

    /**
     * Looks for a place to land one column of blocks at a time, in squares that grow outwards from the destination,
     * and stops for the tick when its time is up. A column is read from the top down, which costs nothing to
     * remember and so can cover every loaded chunk if it has to.
     */
    private final class LandingSearch {
        private final BetterBlockPos center;
        // above the terrain, the only block of a column we can come down onto is its highest
        private final boolean aboveTerrain;
        // under something, any floor with enough room over it will do. that includes the highest block of a column,
        // unless what we are under is the roof of the nether, which has that block on its other side
        private final boolean skyFloors;
        private int ring; // how far out this square is
        private int index; // how far around it
        private boolean ringLoaded;
        private boolean exhausted;
        private int columnHeight;
        private LevelChunk chunk;
        private boolean lookedClosely; // at the room over some block of the column just read, which is the slow part

        private LandingSearch(BetterBlockPos center, boolean aboveTerrain) {
            this.center = center;
            this.aboveTerrain = aboveTerrain;
            this.skyFloors = aboveTerrain || !ctx.world().dimensionType().hasCeiling();
        }

        private boolean isCompatible(boolean aboveTerrain) {
            // an emergency landing is centered on where we were, and that gets left behind
            return this.aboveTerrain == aboveTerrain && isChunkLoaded(this.center);
        }

        private BetterBlockPos advance() {
            final long deadline = System.nanoTime() + LANDING_SEARCH_BUDGET_NANOS;
            this.chunk = null; // it could have unloaded since last tick
            for (int columns = 1; !this.exhausted; columns++) {
                final int side = this.index / Math.max(1, 2 * this.ring);
                final int along = this.index - side * 2 * this.ring;
                final int dx;
                final int dz;
                switch (side) {
                    case 0:
                        dx = along - this.ring;
                        dz = -this.ring;
                        break;
                    case 1:
                        dx = this.ring;
                        dz = along - this.ring;
                        break;
                    case 2:
                        dx = this.ring - along;
                        dz = this.ring;
                        break;
                    default:
                        dx = -this.ring;
                        dz = this.ring - along;
                        break;
                }
                final BetterBlockPos landingSpot = this.scanColumn(this.center.x + dx, this.center.z + dz);
                if (++this.index >= Math.max(1, 8 * this.ring)) {
                    // the loaded chunks are one patch around the player, so a square that misses it entirely is past it
                    this.exhausted = !this.ringLoaded;
                    this.ring++;
                    this.index = 0;
                    this.ringLoaded = false;
                }
                if (landingSpot != null) {
                    return landingSpot;
                }
                if ((this.lookedClosely || (columns & 7) == 0) && System.nanoTime() >= deadline) {
                    return null;
                }
                this.lookedClosely = false;
            }
            return null;
        }

        private BetterBlockPos scanColumn(int x, int z) {
            if (this.chunk == null || this.chunk.getPos().x != x >> 4 || this.chunk.getPos().z != z >> 4) {
                this.chunk = ctx.world().getChunkSource().getChunk(x >> 4, z >> 4, false);
            }
            if (this.chunk == null || this.chunk.isEmpty()) {
                return null;
            }
            this.ringLoaded = true;
            final LevelChunkSection[] sections = this.chunk.getSections();
            boolean sky = true; // nothing but air from here up
            int air = 0; // how much air there is right above this block
            for (int section = sections.length - 1; section >= 0; section--) {
                if (sections[section].hasOnlyAir()) {
                    air += 16;
                    continue;
                }
                for (int y = 15; y >= 0; y--) {
                    final Block block = sections[section].getBlockState(x & 15, y, z & 15).getBlock();
                    if (block instanceof AirBlock) {
                        air++;
                        continue;
                    }
                    if ((sky ? this.skyFloors : !this.aboveTerrain) && isSafeBlock(block)) {
                        final BetterBlockPos landingSpot = this.checkLandingSpot(x, this.chunk.getMinY() + (section << 4) + y, z, sky, air);
                        if (landingSpot != null) {
                            return landingSpot;
                        }
                    }
                    if (this.aboveTerrain) {
                        return null;
                    }
                    sky = false;
                    air = 0;
                }
            }
            return null;
        }

        /**
         * @param sky      whether there is only air above this block, which is one that is safe to stand on
         * @param airAbove how many blocks of air are right above it, as far as the top of the world
         */
        private BetterBlockPos checkLandingSpot(int x, int y, int z, boolean sky, int airAbove) {
            final int height = sky && ctx.playerFeet().y - y >= LONG_LANDING_COLUMN_HEIGHT ? LONG_LANDING_COLUMN_HEIGHT : SHORT_LANDING_COLUMN_HEIGHT;
            // the aim point is that far above the block, and the air has to reach that far above the aim point
            if (!sky && airAbove < height + LANDING_BUBBLE_RADIUS) {
                return null;
            }
            final BetterBlockPos pos = new BetterBlockPos(x, y, z);
            final BetterBlockPos aim = pos.above(height);
            if (!isInBounds(ctx.world(), pos.above()) || isNearBadLandingSpot(aim) || isAtEdge(pos)) {
                return null;
            }
            this.lookedClosely = true;
            if (!isDescentClear(pos, height)) {
                return null;
            }
            this.columnHeight = height;
            return aim;
        }
    }

    private NetherPathfinderContext getNpfContext() {
        if(this.npfContext == null) {
            npfSema.acquireUninterruptibly();
            this.npfContext = new NetherPathfinderContext(
                    Baritone.settings().elytraNetherSeed.value,
                    Baritone.settings().elytraUseCache.value ? baritone.getWorldProvider().getCurrentWorld().directory.resolve("cache") : null,
                    ctx.world()
            );
        }
        return this.npfContext;
    }

    private void destroyNpfContextAsync() {
        NetherPathfinderContext npf = this.npfContext;
        if (npf != null) {
            this.npfContext = null;
            Baritone.getExecutor().execute(() -> {
                npf.destroy();
                npfSema.release();
            });
        }
    }
}
