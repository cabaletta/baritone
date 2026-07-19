#!/usr/bin/env python3
"""Targeted fortress constructions attacking the bottom-thaw obligation.

A "fortress" tries to freeze a min-level slice M legally: ring R at y=2 whose
last unbuilt gates form M (a snake at y=0), a drain U (covered so its leave
rank exceeds R's head rank), built seal shells at y=1 hiding the seed columns,
pending sacrificial canopies grading the ranks, and a leave window keeping M's
own leave rank low. Seals adjacent to the round-0 flood would carry rank 0 -
illegal against the drain's charge (PeelSoundB) - so seal placement runs to a
FIXPOINT: delete seals adjacent to the flood, recompute the flood, repeat.
These states are what forced the reservation into its direct-support form: a
snake two below a ring can be that ring's unbuilt GATE, but never its reserve,
so the seal shells (the direct-support row itself) may not complete while the
drain pends - verify() reports every assembled trap RESERVED-broken, i.e.
unreachable, and mutual_dynamic.py confirms no conforming rollout can walk
into one. Hypothesis-selection only - NEVER part of the trust chain.
"""
import sys
from collections import deque

from progress_fuzz import World, Sim, gate_box
from static_hthaw_search import (good_slices, slice_dep_masks, peel_sound_b,
                                 reserved_ok)

DIRS = [(1, 0), (-1, 0), (0, 1), (0, -1)]


def nbrs(c):
    return [(c[0] + dx, c[1] + dz) for (dx, dz) in DIRS]


def flood0(schematic, lo, hi):
    """Round-0 band flood at feet y=1 (rows 1,2), erasure empty, box-bounded."""
    reached, dq = set(), deque()
    for x in range(lo, hi + 1):
        for z in (lo, hi):
            for c in ((x, z), (z, x)):
                if c not in reached:
                    reached.add(c)
                    dq.append(c)
    while dq:
        c = dq.popleft()
        for n in nbrs(c):
            if n in reached or not (lo <= n[0] <= hi and lo <= n[1] <= hi):
                continue
            if (n[0], 1, n[1]) in schematic or (n[0], 2, n[1]) in schematic:
                continue
            reached.add(n)
            dq.append(n)
    return reached


def verify(cells, built_cells, label, verbose=False):
    """Check all static WalkSched facts for (schematic, built); report the
    freeze/menu status at the bottom. Returns a status string."""
    w = World(cells)
    sim = Sim(w)
    built_cells = set(built_cells)
    built_ids, pending_ids = [], []
    for i, S in enumerate(w.slices):
        inb = [q in built_cells for q in S]
        if all(inb):
            built_ids.append(i)
        elif not any(inb):
            pending_ids.append(i)
        else:
            return (f"{label}: ATOMICITY BROKEN (slice {i} mixes built+"
                    f"pending: {sorted(w.slices[i])[:6]})")
    for i, S in enumerate(w.slices):
        if not any(q[1] < 0 or q in w.schematic
                   for b in S for q in gate_box(b)):
            return f"{label}: slice {i} NOT SEEDED {sorted(S)[:3]}"
        if w.has_peel(w.lvl[i], i) is None:
            return f"{label}: slice {i} has NO reach-band peel (hrkP)"
    for q in built_cells:
        for g in gate_box(q):
            if g in w.schematic and g not in built_cells:
                return (f"{label}: GATESOUND broken: built {q} over "
                        f"unbuilt gate {g}")
    for iw in built_ids:
        for y in (w.lvl[iw], w.lvl[iw] - 1):
            r = w.has_peel(y, iw)
            if r is None:
                continue
            for iu in pending_ids:
                d = sim.charges(y, iu)
                if d is not None and d > r:
                    return (f"{label}: PEELSOUNDB broken: built slice {iw} "
                            f"(lvl {w.lvl[iw]}, {sorted(w.slices[iw])[:3]}) "
                            f"rank {r} in band y={y} < charge {d} of "
                            f"pending {iu} (lvl {w.lvl[iu]}, "
                            f"{sorted(w.slices[iu])[:3]})")
    if not reserved_ok(w, sim, built_cells, pending_ids):
        return f"{label}: RESERVED broken"
    if not pending_ids:
        return f"{label}: nothing pending"
    min_lvl = min(w.lvl[i] for i in pending_ids)
    pending = set(pending_ids)
    bottom = [i for i in pending_ids if w.lvl[i] == min_lvl]
    frozen = {i for i in bottom if sim.frozen(built_cells, i, pending)}
    elig_ok = [i for i in bottom if i not in frozen
               and sim.eligible(i, pending)]
    status = (f"{label}: LEGAL STATE; bottom lvl {min_lvl}: "
              f"{len(bottom)} slices, frozen={sorted(frozen)}, "
              f"eligible-unfrozen={elig_ok}")
    if frozen:
        status += "  <<< STRONG HIT (min-level slice frozen)"
        if verbose:
            for i in sorted(frozen):
                status += f"\n  frozen slice {i}: {sorted(w.slices[i])}"
    if not elig_ok:
        status += "  <<< FATAL HIT (no bottom witness)"
    return status


def build_fortress(hole, plugs, window_x, snake_len, width=2, own_drain=True,
                   verbose=False):
    """Ring at y=2 (cols with Chebyshev norm in 1..width) with fringe plugs,
    hole on the fringe (norm width+1), snake M along z=0, C2 slabs with leave
    window, canopies over the norm-(width+3) ring and the drain, seals to
    fixpoint. own_drain=False omits U and its cover (for mutual builds where
    the partner's snake is the drain)."""
    W = width
    ring = {(x, 2, z) for x in range(-W, W + 1) for z in range(-W, W + 1)
            if 1 <= max(abs(x), abs(z)) <= W}
    ring |= {(x, 2, z) for (x, z) in plugs}
    snake = {(x, 0, 0) for x in range(0, snake_len + 1)}
    U = {(snake_len + 3, 0, 0)} if own_drain else set()
    ring_cols = {(x, z) for (x, y, z) in ring}
    F = set(ring_cols)
    for c in ring_cols:
        F |= set(nbrs(c))
    snake_cols = {(x, 0) for x in range(0, snake_len + 1)}
    forbid = set()          # no built y=1 in the plus of any snake col
    for c in snake_cols:
        forbid.add(c)
        forbid |= set(nbrs(c))
    # C2: pending y=1 over the snake outside F, z in [-1,1], window channel.
    # window_x=None: no window; the tail's last column is left bare (leave
    # rank 0, a tie drain) with a sacrificial canopy plug one column west so
    # C2 is not touched at round 0.
    tail_cap = snake_len + 1 if window_x is not None else snake_len - 1
    c2_cols = {(x, z) for x in range(W + 2, tail_cap)
               for z in (-1, 0, 1) if x != window_x}
    c2 = {(x, 1, z) for (x, z) in c2_cols}
    # canopies at y=2 (pending): norm-(W+2) ring minus the hole sector and
    # minus corners, C2's z-flank exposure, the window channel, the east
    # cap, and the drain cover
    K2 = W + 2
    canopy_cols = {(x, z) for x in range(-K2, K2 + 1)
                   for z in range(-K2, K2 + 1)
                   if max(abs(x), abs(z)) == K2
                   and not (abs(x) == K2 and abs(z) == K2)}
    outward = (0 if hole[0] == 0 else (1 if hole[0] > 0 else -1),
               0 if hole[1] == 0 else (1 if hole[1] > 0 else -1))
    gap = (hole[0] + outward[0], hole[1] + outward[1])
    canopy_cols -= {c for c in canopy_cols
                    if max(abs(c[0] - gap[0]), abs(c[1] - gap[1])) <= 1}
    canopy_cols |= {(x, z) for x in range(K2 + 1, snake_len + 2)
                    for z in (-2, 2)}
    if window_x is not None:
        canopy_cols |= {(snake_len + 1, z) for z in (-1, 0, 1)}
        canopy_cols |= {(window_x, z) for z in (-1, 0, 1)}
    else:
        canopy_cols |= {(snake_len - 1, z) for z in (-1, 0, 1)}
    canopy_cols -= F
    canopy = {(x, 2, z) for (x, z) in canopy_cols}
    ucov = {(x, 2, z) for x in range(snake_len + 2, snake_len + 5)
            for z in (-1, 0, 1)} if own_drain else set()
    schematic = ring | snake | U | c2 | canopy | ucov
    # seals: y=1 built on F-columns, to fixpoint; never on moat/forbidden
    # columns, never adjacent to a C2/canopy... adjacency to PENDING y=1 would
    # merge slices, so keep one-col gaps from c2
    c2_and_adj = set(c2_cols)
    for c in set(c2_cols):
        c2_and_adj |= set(nbrs(c))
    seal_cand = {c for c in F if c not in forbid and c not in c2_and_adj
                 and c != hole}
    seals = set(seal_cand)
    lo, hi = -8, snake_len + 8
    while True:
        world = schematic | {(x, 1, z) for (x, z) in seals}
        reach = flood0(world, lo, hi)
        bad = {c for c in seals
               if any(n in reach for n in nbrs(c)) or c in reach}
        if not bad:
            break
        seals -= bad
        if verbose:
            print(f"  fixpoint: dropped {sorted(bad)}")
    seal_cells = {(x, 1, z) for (x, z) in seals}
    schematic |= seal_cells
    # every pending y=2 slice needs an unbuilt schematic gate (Reserved: all
    # of them are dangerously held by the bottom leave charges) - and being
    # seeded needs a gateBox contact. A pending y=1 anchor directly beneath
    # one cell serves both, placed where no y=1 neighbour would merge slices.
    for _ in range(6):
        w = World(schematic)
        added = False
        for i, S in enumerate(w.slices):
            if w.lvl[i] != 2:
                continue
            if any(g in schematic and g not in seal_cells
                   for b in S for g in gate_box(b)):
                continue
            for b in sorted(S, key=lambda q: -(abs(q[0]) + abs(q[2]))):
                a = (b[0], 1, b[2])
                cols = [(b[0], b[2])] + nbrs((b[0], b[2]))
                if any((c[0], 1, c[1]) in schematic for c in cols):
                    continue
                schematic.add(a)
                added = True
                break
        if not added:
            break
    return schematic, seal_cells, seals


def dissect(schematic, built_cells, label):
    """Print the intended freeze anatomy: the lvl-2 ring's head rank, bottom
    leave ranks, unbuilt gates, and the seed columns' fate."""
    w = World(schematic)
    sim = Sim(w)
    pending = {i for i, S in enumerate(w.slices)
               if not any(q in built_cells for q in S)}
    for iR in sorted(pending):
        if w.lvl[iR] != 2:
            continue
        y = 1
        r = w.has_peel(y, iR)
        ug = sim.unbuilt_gates(built_cells, iR)
        holders = {w.slice_of[q] for q in ug}
        drains = [(iU, w.leave_rank(y, iU)) for iU in sorted(pending)
                  if iU != iR and sim.drains(iR, iU)]
        print(f"  [{label}] ring {iR} (n={len(w.slices[iR])}): rank r={r}, "
              f"drains={drains}, unbuilt-gate holders={sorted(holders)}, "
              f"gap_seeded={sim.gap_seeded(iR)}")
        if r is None:
            continue
        reach = w.flood(y, w.erased_up_to(y, r + 1))
        seeds = []
        for x in w.slices[iR]:
            for c in [(x[0], x[2])] + nbrs((x[0], x[2])):
                if c not in reach:
                    continue
                if (c[0], 1, c[1]) in w.schematic:
                    continue
                dd = (c[0], 0, c[1])
                if dd in w.schematic or dd[1] < 0:
                    seeds.append(c)
        print(f"    er_{r + 1}-reached seed cols: {sorted(set(seeds))}")
        inf = sorted({c for c in reach if max(abs(c[0]), abs(c[1])) <= 5})
        print(f"    er_{r + 1}-flood inside |.|<=5: {inf}")


def build_mutual(width=3, snake_len=12, pivot=16):
    """Two mirrored fortresses whose snakes drain each other: no separate U.
    A: ring at origin, snake east 0..L. B: A mirrored about x=pivot."""
    sa, ba, _ = build_fortress((0, width + 1), [(-1, width + 1),
                                                (1, width + 1)],
                               8, snake_len, width=width, own_drain=False)
    mirror = lambda cells: {(2 * pivot - x, y, z) for (x, y, z) in cells}
    return sa | mirror(sa), ba | mirror(ba)


def main():
    cases = [
        # (hole, plugs, window_x, snake_len, ring width)
        ((0, 4), [(-1, 4), (1, 4)], 8, 12, 3),
        ((0, 5), [(-1, 5), (1, 5)], 9, 14, 4),
    ]
    for (hole, plugs, wx, sl, wd) in cases:
        label = f"fortress w={wd} hole={hole}"
        try:
            schematic, built, seals = build_fortress(hole, plugs, wx, sl,
                                                     width=wd)
            print(verify(schematic, built, label, verbose=True))
            dissect(schematic, built, label)
        except Exception as e:
            print(f"{label}: ERROR {e}")
        sys.stdout.flush()
    for (wd, sl, pv) in [(3, 12, 16), (3, 12, 17), (3, 13, 18)]:
        label = f"MUTUAL w={wd} L={sl} pivot={pv}"
        try:
            schematic, built = build_mutual(wd, sl, pv)
            print(verify(schematic, built, label, verbose=True))
            dissect(schematic, built, label)
        except Exception as e:
            print(f"{label}: ERROR {e}")
        sys.stdout.flush()


if __name__ == "__main__":
    main()
