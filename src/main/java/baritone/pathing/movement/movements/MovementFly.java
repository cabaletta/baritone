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
import baritone.api.utils.input.Input;
import baritone.pathing.movement.CalculationContext;
import baritone.pathing.movement.Movement;
import baritone.pathing.movement.MovementHelper;
import baritone.pathing.movement.MovementState;
import com.google.common.collect.ImmutableSet;

import java.util.Set;

/**
 * A one-block Creative-flight step. This movement is only considered while the player
 * already has flight permission and is actively flying; it never grants flight permission.
 */
public final class MovementFly extends Movement {

    private static final double FLIGHT_STEP_COST = ActionCosts.WALK_ONE_BLOCK_COST;

    public MovementFly(baritone.api.IBaritone baritone, BetterBlockPos src, BetterBlockPos dest) {
        super(baritone, src, dest, new BetterBlockPos[0]);
    }

    public static double cost(CalculationContext context, int x, int y, int z, int destX, int destY, int destZ) {
        if (!context.canCreativeFly) {
            return ActionCosts.COST_INF;
        }

        int distance = Math.abs(destX - x) + Math.abs(destY - y) + Math.abs(destZ - z);
        if (distance != 1 || destY < context.minY || destY + 1 > context.maxY) {
            return ActionCosts.COST_INF;
        }
        if (!context.isLoaded(destX, destZ) || !context.worldBorder.entirelyContains(destX, destZ)) {
            return ActionCosts.COST_INF;
        }
        if (!canOccupy(context, x, y, z) || !canOccupy(context, destX, destY, destZ)) {
            return ActionCosts.COST_INF;
        }

        return FLIGHT_STEP_COST;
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
        return ImmutableSet.of(src, dest);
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

        if (dest.y > src.y) {
            state.setInput(Input.JUMP, true);
        } else if (dest.y < src.y) {
            state.setInput(Input.SNEAK, true);
        } else {
            MovementHelper.moveTowards(ctx, state, dest);
            // Creative flight follows the view pitch as well as yaw; keep horizontal steps level.
            state.getTarget().rotation = state.getTarget().rotation.withPitch(0);
        }
        return state;
    }
}
