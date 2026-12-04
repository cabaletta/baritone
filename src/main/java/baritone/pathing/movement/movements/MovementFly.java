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

package baritone.pathing.movement.movements;

import baritone.api.pathing.movement.ActionCosts;
import baritone.api.pathing.movement.MovementStatus;
import baritone.api.utils.BetterBlockPos;
import baritone.api.utils.Rotation;
import baritone.api.utils.RotationUtils;
import baritone.api.utils.input.Input;
import baritone.pathing.movement.CalculationContext;
import baritone.pathing.movement.Movement;
import baritone.pathing.movement.MovementHelper;
import baritone.pathing.movement.MovementState;
import com.google.common.collect.ImmutableSet;

import net.minecraft.world.phys.Vec3;

import java.util.Set;

/**
 * A neighboring-block Creative-flight step. This movement is only considered while the player
 * already has flight permission and is actively flying; it never grants flight permission.
 */
public final class MovementFly extends Movement {

    private static final double FLIGHT_STEP_COST = ActionCosts.WALK_ONE_BLOCK_COST;
    private static final double BRAKE_SPEED_SQUARED = 0.0144;
    private static final double BRAKE_ALIGNMENT = 0.65;
    private static final double VERTICAL_BRAKE_SPEED = 0.10;

    public MovementFly(baritone.api.IBaritone baritone, BetterBlockPos src, BetterBlockPos dest) {
        super(baritone, src, dest, new BetterBlockPos[0]);
    }

    public static double cost(CalculationContext context, int x, int y, int z, int destX, int destY, int destZ) {
        if (!context.canCreativeFly) {
            return ActionCosts.COST_INF;
        }

        int dx = destX - x;
        int dy = destY - y;
        int dz = destZ - z;
        if ((dx == 0 && dy == 0 && dz == 0)
                || Math.abs(dx) > 1 || Math.abs(dy) > 1 || Math.abs(dz) > 1
                || destY < context.minY || destY + 1 > context.maxY) {
            return ActionCosts.COST_INF;
        }
        if (!context.isLoaded(destX, destZ) || !context.worldBorder.entirelyContains(destX, destZ)) {
            return ActionCosts.COST_INF;
        }
        // Check the full swept volume to prevent diagonal corner clipping.
        for (int checkX = Math.min(x, destX); checkX <= Math.max(x, destX); checkX++) {
            for (int checkY = Math.min(y, destY); checkY <= Math.max(y, destY); checkY++) {
                for (int checkZ = Math.min(z, destZ); checkZ <= Math.max(z, destZ); checkZ++) {
                    if (!context.isLoaded(checkX, checkZ) || !canOccupy(context, checkX, checkY, checkZ)) {
                        return ActionCosts.COST_INF;
                    }
                }
            }
        }

        return FLIGHT_STEP_COST * Math.sqrt(dx * dx + dy * dy + dz * dz);
    }

    private static boolean canOccupy(CalculationContext context, int x, int y, int z) {
        // A standing player occupies the feet and head cells. Do not plan through either.
        return MovementHelper.canWalkThrough(context, x, y, z)
                && MovementHelper.canWalkThrough(context, x, y + 1, z);
    }

    @Override
    public double calculateCost(CalculationContext context) {
        return cost(context, src.x, src.y, src.z, dest.x, dest.y, dest.z);
    }

    @Override
    protected Set<BetterBlockPos> calculateValidPositions() {
        return validPositions(src, dest);
    }

    static Set<BetterBlockPos> validPositions(BetterBlockPos src, BetterBlockPos dest) {
        ImmutableSet.Builder<BetterBlockPos> positions = ImmutableSet.builder();
        for (int x = Math.min(src.x, dest.x); x <= Math.max(src.x, dest.x); x++) {
            for (int y = Math.min(src.y, dest.y); y <= Math.max(src.y, dest.y); y++) {
                for (int z = Math.min(src.z, dest.z); z <= Math.max(src.z, dest.z); z++) {
                    positions.add(new BetterBlockPos(x, y, z));
                }
            }
        }
        return positions.build();
    }

    @Override
    protected boolean shouldDisableFlight() {
        return false;
    }

    @Override
    protected boolean shouldHandleLiquidMovement() {
        return false;
    }

    @Override
    protected boolean shouldHandleWallCollision() {
        return false;
    }

    @Override
    public MovementState updateState(MovementState state) {
        if (!ctx.player().getAbilities().mayfly || !ctx.player().getAbilities().flying) {
            return state.setStatus(MovementStatus.UNREACHABLE);
        }

        super.updateState(state);
        if (state.getStatus() != MovementStatus.RUNNING) {
            return state;
        }
        if (ctx.playerFeet().equals(dest)) {
            return state.setStatus(MovementStatus.SUCCESS);
        }
        if (!playerInValidPosition()) {
            return state.setStatus(MovementStatus.UNREACHABLE);
        }

        Vec3 motion = ctx.playerMotion();
        double targetX = dest.x + 0.5 - ctx.player().position().x;
        double targetZ = dest.z + 0.5 - ctx.player().position().z;
        double horizontalSpeedSquared = motion.x * motion.x + motion.z * motion.z;
        double targetLength = Math.sqrt(targetX * targetX + targetZ * targetZ);
        double motionLength = Math.sqrt(horizontalSpeedSquared);
        double alignment = targetLength == 0 || motionLength == 0
                ? 1
                : (motion.x * targetX + motion.z * targetZ) / (motionLength * targetLength);

        // Counter-steer before a sharp turn instead of carrying the previous velocity through it.
        boolean brakingHorizontal = horizontalSpeedSquared > BRAKE_SPEED_SQUARED
                && (alignment < BRAKE_ALIGNMENT || targetLength < 0.25);
        if (brakingHorizontal) {
            Rotation brakeRotation = RotationUtils.calcRotationFromVec3d(
                    ctx.playerHead(),
                    ctx.playerHead().subtract(motion.x, 0, motion.z),
                    ctx.playerRotations()
            ).withPitch(ctx.playerRotations().getPitch());
            state.setTarget(new MovementState.MovementTarget(brakeRotation, false))
                    .setInput(Input.MOVE_FORWARD, true);
        } else if (targetLength > 0.05) {
            MovementHelper.moveTowards(ctx, state, dest);
        }

        // In vanilla Creative flight, jump/sneak control vertical movement independently of yaw.
        boolean movingAgainstVerticalTarget = (dest.y > src.y && motion.y < 0)
                || (dest.y < src.y && motion.y > 0);
        boolean shouldBrakeVertical = Math.abs(motion.y) > VERTICAL_BRAKE_SPEED
                && (dest.y == src.y || movingAgainstVerticalTarget);
        if (shouldBrakeVertical) {
            state.setInput(motion.y > 0 ? Input.SNEAK : Input.JUMP, true);
        } else if (dest.y > src.y) {
            state.setInput(Input.JUMP, true);
        } else if (dest.y < src.y) {
            state.setInput(Input.SNEAK, true);
        }
        return state;
    }
}
