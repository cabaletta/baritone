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

import baritone.api.utils.BetterBlockPos;
import baritone.pathing.movement.movements.*;
import baritone.utils.pathing.MutableMoveResult;
import net.minecraft.core.Direction;

/**
 * An enum of all possible movements attached to all possible directions they could be taken in
 *
 * @author leijurv
 */
public enum Moves {
    FLY_UP(0, +1, 0, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return new MovementFly(context.getBaritone(), src, src.above());
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return MovementFly.cost(context, x, y, z, x, y + 1, z);
        }
    },

    FLY_DOWN(0, -1, 0, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return new MovementFly(context.getBaritone(), src, src.below());
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return MovementFly.cost(context, x, y, z, x, y - 1, z);
        }
    },

    FLY_NORTH(0, 0, -1, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return new MovementFly(context.getBaritone(), src, src.north());
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return MovementFly.cost(context, x, y, z, x, y, z - 1);
        }
    },

    FLY_SOUTH(0, 0, +1, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return new MovementFly(context.getBaritone(), src, src.south());
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return MovementFly.cost(context, x, y, z, x, y, z + 1);
        }
    },

    FLY_EAST(+1, 0, 0, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return new MovementFly(context.getBaritone(), src, src.east());
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return MovementFly.cost(context, x, y, z, x + 1, y, z);
        }
    },

    FLY_WEST(-1, 0, 0, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return new MovementFly(context.getBaritone(), src, src.west());
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return MovementFly.cost(context, x, y, z, x - 1, y, z);
        }
    },

    FLY_NORTH_EAST(1, 0, -1, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return flightMovement(context, src, 1, 0, -1);
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return flightCost(context, x, y, z, 1, 0, -1);
        }
    },

    FLY_NORTH_WEST(-1, 0, -1, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return flightMovement(context, src, -1, 0, -1);
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return flightCost(context, x, y, z, -1, 0, -1);
        }
    },

    FLY_SOUTH_EAST(1, 0, 1, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return flightMovement(context, src, 1, 0, 1);
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return flightCost(context, x, y, z, 1, 0, 1);
        }
    },

    FLY_SOUTH_WEST(-1, 0, 1, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return flightMovement(context, src, -1, 0, 1);
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return flightCost(context, x, y, z, -1, 0, 1);
        }
    },

    FLY_UP_NORTH(0, 1, -1, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return flightMovement(context, src, 0, 1, -1);
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return flightCost(context, x, y, z, 0, 1, -1);
        }
    },

    FLY_UP_SOUTH(0, 1, 1, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return flightMovement(context, src, 0, 1, 1);
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return flightCost(context, x, y, z, 0, 1, 1);
        }
    },

    FLY_UP_EAST(1, 1, 0, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return flightMovement(context, src, 1, 1, 0);
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return flightCost(context, x, y, z, 1, 1, 0);
        }
    },

    FLY_UP_WEST(-1, 1, 0, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return flightMovement(context, src, -1, 1, 0);
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return flightCost(context, x, y, z, -1, 1, 0);
        }
    },

    FLY_DOWN_NORTH(0, -1, -1, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return flightMovement(context, src, 0, -1, -1);
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return flightCost(context, x, y, z, 0, -1, -1);
        }
    },

    FLY_DOWN_SOUTH(0, -1, 1, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return flightMovement(context, src, 0, -1, 1);
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return flightCost(context, x, y, z, 0, -1, 1);
        }
    },

    FLY_DOWN_EAST(1, -1, 0, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return flightMovement(context, src, 1, -1, 0);
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return flightCost(context, x, y, z, 1, -1, 0);
        }
    },

    FLY_DOWN_WEST(-1, -1, 0, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return flightMovement(context, src, -1, -1, 0);
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return flightCost(context, x, y, z, -1, -1, 0);
        }
    },

    FLY_UP_NORTH_EAST(1, 1, -1, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return flightMovement(context, src, 1, 1, -1);
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return flightCost(context, x, y, z, 1, 1, -1);
        }
    },

    FLY_UP_NORTH_WEST(-1, 1, -1, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return flightMovement(context, src, -1, 1, -1);
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return flightCost(context, x, y, z, -1, 1, -1);
        }
    },

    FLY_UP_SOUTH_EAST(1, 1, 1, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return flightMovement(context, src, 1, 1, 1);
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return flightCost(context, x, y, z, 1, 1, 1);
        }
    },

    FLY_UP_SOUTH_WEST(-1, 1, 1, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return flightMovement(context, src, -1, 1, 1);
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return flightCost(context, x, y, z, -1, 1, 1);
        }
    },

    FLY_DOWN_NORTH_EAST(1, -1, -1, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return flightMovement(context, src, 1, -1, -1);
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return flightCost(context, x, y, z, 1, -1, -1);
        }
    },

    FLY_DOWN_NORTH_WEST(-1, -1, -1, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return flightMovement(context, src, -1, -1, -1);
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return flightCost(context, x, y, z, -1, -1, -1);
        }
    },

    FLY_DOWN_SOUTH_EAST(1, -1, 1, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return flightMovement(context, src, 1, -1, 1);
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return flightCost(context, x, y, z, 1, -1, 1);
        }
    },

    FLY_DOWN_SOUTH_WEST(-1, -1, 1, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return flightMovement(context, src, -1, -1, 1);
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return flightCost(context, x, y, z, -1, -1, 1);
        }
    },

    DOWNWARD(0, -1, 0) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return new MovementDownward(context.getBaritone(), src, src.below());
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return MovementDownward.cost(context, x, y, z);
        }
    },

    PILLAR(0, +1, 0) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return new MovementPillar(context.getBaritone(), src, src.above());
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return MovementPillar.cost(context, x, y, z);
        }
    },

    TRAVERSE_NORTH(0, 0, -1) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return new MovementTraverse(context.getBaritone(), src, src.north());
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return MovementTraverse.cost(context, x, y, z, x, z - 1);
        }
    },

    TRAVERSE_SOUTH(0, 0, +1) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return new MovementTraverse(context.getBaritone(), src, src.south());
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return MovementTraverse.cost(context, x, y, z, x, z + 1);
        }
    },

    TRAVERSE_EAST(+1, 0, 0) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return new MovementTraverse(context.getBaritone(), src, src.east());
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return MovementTraverse.cost(context, x, y, z, x + 1, z);
        }
    },

    TRAVERSE_WEST(-1, 0, 0) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return new MovementTraverse(context.getBaritone(), src, src.west());
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return MovementTraverse.cost(context, x, y, z, x - 1, z);
        }
    },

    ASCEND_NORTH(0, +1, -1) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return new MovementAscend(context.getBaritone(), src, new BetterBlockPos(src.x, src.y + 1, src.z - 1));
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return MovementAscend.cost(context, x, y, z, x, z - 1);
        }
    },

    ASCEND_SOUTH(0, +1, +1) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return new MovementAscend(context.getBaritone(), src, new BetterBlockPos(src.x, src.y + 1, src.z + 1));
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return MovementAscend.cost(context, x, y, z, x, z + 1);
        }
    },

    ASCEND_EAST(+1, +1, 0) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return new MovementAscend(context.getBaritone(), src, new BetterBlockPos(src.x + 1, src.y + 1, src.z));
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return MovementAscend.cost(context, x, y, z, x + 1, z);
        }
    },

    ASCEND_WEST(-1, +1, 0) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return new MovementAscend(context.getBaritone(), src, new BetterBlockPos(src.x - 1, src.y + 1, src.z));
        }

        @Override
        public double cost(CalculationContext context, int x, int y, int z) {
            return MovementAscend.cost(context, x, y, z, x - 1, z);
        }
    },

    DESCEND_EAST(+1, -1, 0, false, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            MutableMoveResult res = new MutableMoveResult();
            apply(context, src.x, src.y, src.z, res);
            if (res.y == src.y - 1) {
                return new MovementDescend(context.getBaritone(), src, new BetterBlockPos(res.x, res.y, res.z));
            } else {
                return new MovementFall(context.getBaritone(), src, new BetterBlockPos(res.x, res.y, res.z));
            }
        }

        @Override
        public void apply(CalculationContext context, int x, int y, int z, MutableMoveResult result) {
            MovementDescend.cost(context, x, y, z, x + 1, z, result);
        }
    },

    DESCEND_WEST(-1, -1, 0, false, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            MutableMoveResult res = new MutableMoveResult();
            apply(context, src.x, src.y, src.z, res);
            if (res.y == src.y - 1) {
                return new MovementDescend(context.getBaritone(), src, new BetterBlockPos(res.x, res.y, res.z));
            } else {
                return new MovementFall(context.getBaritone(), src, new BetterBlockPos(res.x, res.y, res.z));
            }
        }

        @Override
        public void apply(CalculationContext context, int x, int y, int z, MutableMoveResult result) {
            MovementDescend.cost(context, x, y, z, x - 1, z, result);
        }
    },

    DESCEND_NORTH(0, -1, -1, false, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            MutableMoveResult res = new MutableMoveResult();
            apply(context, src.x, src.y, src.z, res);
            if (res.y == src.y - 1) {
                return new MovementDescend(context.getBaritone(), src, new BetterBlockPos(res.x, res.y, res.z));
            } else {
                return new MovementFall(context.getBaritone(), src, new BetterBlockPos(res.x, res.y, res.z));
            }
        }

        @Override
        public void apply(CalculationContext context, int x, int y, int z, MutableMoveResult result) {
            MovementDescend.cost(context, x, y, z, x, z - 1, result);
        }
    },

    DESCEND_SOUTH(0, -1, +1, false, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            MutableMoveResult res = new MutableMoveResult();
            apply(context, src.x, src.y, src.z, res);
            if (res.y == src.y - 1) {
                return new MovementDescend(context.getBaritone(), src, new BetterBlockPos(res.x, res.y, res.z));
            } else {
                return new MovementFall(context.getBaritone(), src, new BetterBlockPos(res.x, res.y, res.z));
            }
        }

        @Override
        public void apply(CalculationContext context, int x, int y, int z, MutableMoveResult result) {
            MovementDescend.cost(context, x, y, z, x, z + 1, result);
        }
    },

    DIAGONAL_NORTHEAST(+1, 0, -1, false, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            MutableMoveResult res = new MutableMoveResult();
            apply(context, src.x, src.y, src.z, res);
            return new MovementDiagonal(context.getBaritone(), src, Direction.NORTH, Direction.EAST, res.y - src.y);
        }

        @Override
        public void apply(CalculationContext context, int x, int y, int z, MutableMoveResult result) {
            MovementDiagonal.cost(context, x, y, z, x + 1, z - 1, result);
        }
    },

    DIAGONAL_NORTHWEST(-1, 0, -1, false, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            MutableMoveResult res = new MutableMoveResult();
            apply(context, src.x, src.y, src.z, res);
            return new MovementDiagonal(context.getBaritone(), src, Direction.NORTH, Direction.WEST, res.y - src.y);
        }

        @Override
        public void apply(CalculationContext context, int x, int y, int z, MutableMoveResult result) {
            MovementDiagonal.cost(context, x, y, z, x - 1, z - 1, result);
        }
    },

    DIAGONAL_SOUTHEAST(+1, 0, +1, false, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            MutableMoveResult res = new MutableMoveResult();
            apply(context, src.x, src.y, src.z, res);
            return new MovementDiagonal(context.getBaritone(), src, Direction.SOUTH, Direction.EAST, res.y - src.y);
        }

        @Override
        public void apply(CalculationContext context, int x, int y, int z, MutableMoveResult result) {
            MovementDiagonal.cost(context, x, y, z, x + 1, z + 1, result);
        }
    },

    DIAGONAL_SOUTHWEST(-1, 0, +1, false, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            MutableMoveResult res = new MutableMoveResult();
            apply(context, src.x, src.y, src.z, res);
            return new MovementDiagonal(context.getBaritone(), src, Direction.SOUTH, Direction.WEST, res.y - src.y);
        }

        @Override
        public void apply(CalculationContext context, int x, int y, int z, MutableMoveResult result) {
            MovementDiagonal.cost(context, x, y, z, x - 1, z + 1, result);
        }
    },

    PARKOUR_NORTH(0, 0, -4, true, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return MovementParkour.cost(context, src, Direction.NORTH);
        }

        @Override
        public void apply(CalculationContext context, int x, int y, int z, MutableMoveResult result) {
            MovementParkour.cost(context, x, y, z, Direction.NORTH, result);
        }
    },

    PARKOUR_SOUTH(0, 0, +4, true, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return MovementParkour.cost(context, src, Direction.SOUTH);
        }

        @Override
        public void apply(CalculationContext context, int x, int y, int z, MutableMoveResult result) {
            MovementParkour.cost(context, x, y, z, Direction.SOUTH, result);
        }
    },

    PARKOUR_EAST(+4, 0, 0, true, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return MovementParkour.cost(context, src, Direction.EAST);
        }

        @Override
        public void apply(CalculationContext context, int x, int y, int z, MutableMoveResult result) {
            MovementParkour.cost(context, x, y, z, Direction.EAST, result);
        }
    },

    PARKOUR_WEST(-4, 0, 0, true, true) {
        @Override
        public Movement apply0(CalculationContext context, BetterBlockPos src) {
            return MovementParkour.cost(context, src, Direction.WEST);
        }

        @Override
        public void apply(CalculationContext context, int x, int y, int z, MutableMoveResult result) {
            MovementParkour.cost(context, x, y, z, Direction.WEST, result);
        }
    };

    public final boolean dynamicXZ;
    public final boolean dynamicY;
    private final boolean creativeFlightMovement;

    public final int xOffset;
    public final int yOffset;
    public final int zOffset;

    Moves(int x, int y, int z, boolean dynamicXZ, boolean dynamicY) {
        this(x, y, z, dynamicXZ, dynamicY, false);
    }

    Moves(int x, int y, int z, boolean creativeFlightMovement) {
        this(x, y, z, false, false, creativeFlightMovement);
    }

    Moves(int x, int y, int z) {
        this(x, y, z, false, false, false);
    }

    private Moves(int x, int y, int z, boolean dynamicXZ, boolean dynamicY, boolean creativeFlightMovement) {
        this.xOffset = x;
        this.yOffset = y;
        this.zOffset = z;
        this.dynamicXZ = dynamicXZ;
        this.dynamicY = dynamicY;
        this.creativeFlightMovement = creativeFlightMovement;
    }

    private static Movement flightMovement(CalculationContext context, BetterBlockPos src, int dx, int dy, int dz) {
        return new MovementFly(context.getBaritone(), src, new BetterBlockPos(src.x + dx, src.y + dy, src.z + dz));
    }

    private static double flightCost(CalculationContext context, int x, int y, int z, int dx, int dy, int dz) {
        return MovementFly.cost(context, x, y, z, x + dx, y + dy, z + dz);
    }

    public boolean isCreativeFlightMovement() {
        return creativeFlightMovement;
    }

    /**
     * Keep the movement graph in one mode for the entire calculation. A* nodes are
     * keyed only by position, so mixing ground and flight edges would allow a route
     * to land and later plan another flight step that cannot be executed.
     */
    public boolean isAvailable(boolean canCreativeFly) {
        return creativeFlightMovement == canCreativeFly;
    }

    public abstract Movement apply0(CalculationContext context, BetterBlockPos src);

    public void apply(CalculationContext context, int x, int y, int z, MutableMoveResult result) {
        if (dynamicXZ || dynamicY) {
            throw new UnsupportedOperationException("Movements with dynamic offset must override `apply`");
        }
        result.x = x + xOffset;
        result.y = y + yOffset;
        result.z = z + zOffset;
        result.cost = cost(context, x, y, z);
    }

    public double cost(CalculationContext context, int x, int y, int z) {
        throw new UnsupportedOperationException("Movements must override `cost` or `apply`");
    }
}
