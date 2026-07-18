#!/usr/bin/env python3
"""Minimize and dissect a static hthaw hit: greedily remove schematic cells
while a frozen min-level pending slice persists in some invariant-satisfying
built subset, then print the full anatomy (ring, drain, ranks, seed check).
"""
import sys

from progress_fuzz import World, Sim, gate_box
from static_hthaw_search import (good_slices, slice_dep_masks, peel_sound_b,
                                 reserved_ok)


def find_hit(cells):
    """Return (w, built_ids, pending_ids, iM) for the first hit, or None."""
    if not cells:
        return None
    w = World(cells)
    if not good_slices(w):
        return None
    n = len(w.slices)
    if n > 18:
        return None
    sim = Sim(w)
    dep = slice_dep_masks(w)
    cs = [set(S) for S in w.slices]
    for mask in range(1, 1 << n):
        ok = True
        m = mask
        while m:
            i = (m & -m).bit_length() - 1
            if dep[i] & ~mask:
                ok = False
                break
            m &= m - 1
        if not ok:
            continue
        built_ids = [i for i in range(n) if mask >> i & 1]
        pending_ids = [i for i in range(n) if not mask >> i & 1]
        if not pending_ids:
            continue
        if not peel_sound_b(w, sim, built_ids, pending_ids):
            continue
        built = set().union(*(cs[i] for i in built_ids))
        if not reserved_ok(w, sim, built, pending_ids):
            continue
        min_lvl = min(w.lvl[i] for i in pending_ids)
        pending = set(pending_ids)
        for i in pending_ids:
            if w.lvl[i] == min_lvl and sim.frozen(built, i, pending):
                return (w, built_ids, pending_ids, i)
    return None


def minimize(cells):
    cells = set(cells)
    changed = True
    while changed:
        changed = False
        for c in sorted(cells):
            trial = cells - {c}
            if find_hit(trial) is not None:
                cells = trial
                changed = True
    return cells


def dissect(cells):
    hit = find_hit(cells)
    assert hit is not None
    (w, built_ids, pending_ids, iM) = hit
    sim = Sim(w)
    built = set().union(*(set(w.slices[i]) for i in built_ids)) \
        if built_ids else set()
    print("schematic:", sorted(w.schematic))
    print("slices:")
    for i, S in enumerate(w.slices):
        tag = "BUILT" if i in built_ids else "pending"
        print(f"  {i}: lvl={w.lvl[i]} {tag} {sorted(S)}")
    print(f"frozen min-level slice M = {iM} (lvl {w.lvl[iM]})")
    pending = set(pending_ids)
    T = w.slices[iM]
    for iR in pending_ids:
        if iR == iM:
            continue
        ug = sim.unbuilt_gates(built, iR)
        if not ug or not all(q in T for q in ug):
            continue
        if sim.gap_seeded(iR):
            continue
        drains = [iU for iU in pending_ids if iU not in (iM, iR)
                  and sim.drains(iR, iU)]
        if not drains:
            continue
        y = w.lvl[iR] - 1
        r = w.has_peel(y, iR)
        print(f"ring R = {iR} (lvl {w.lvl[iR]}), head-band feet y={y}, "
              f"rank r={r}")
        print(f"  unbuilt gates (all in M): {sorted(ug)}")
        for iU in drains:
            print(f"  drain U = {iU} (lvl {w.lvl[iU]}), leave rank "
                  f"d={w.leave_rank(y, iU)}")
        reach = w.flood(y, w.erased_up_to(y, r + 1))
        print(f"  flood(er_{r + 1}) columns: {sorted(reach)}")
        for x in sorted(w.slices[iR]):
            xd = (x[0], x[1] - 1, x[2])
            xdd = (x[0], x[1] - 2, x[2])
            stance = xd not in w.schematic
            supp = xdd in w.schematic or xdd[1] < 0
            plus_cols = [(x[0], x[2])] + [(x[0] + dx, x[2] + dz)
                                          for (dx, dz) in
                                          [(1, 0), (-1, 0), (0, 1), (0, -1)]]
            print(f"  ring cell {x}: own-col stance-free={stance} "
                  f"supported={supp} plus-cols-reached="
                  f"{[c for c in plus_cols if c in reach]}")
        print("  band ranks at feet y:")
        for i in range(len(w.slices)):
            if w.lvl[i] in (y, y + 1):
                print(f"    slice {i} lvl={w.lvl[i]} "
                      f"{'BUILT' if i in built_ids else 'pending'} "
                      f"peel={w.has_peel(y, i)}")
            if w.lvl[i] == y - 1:
                print(f"    slice {i} lvl={w.lvl[i]} "
                      f"{'BUILT' if i in built_ids else 'pending'} "
                      f"leave={w.leave_rank(y, i)}")


if __name__ == "__main__":
    cells = eval(sys.stdin.read())
    small = minimize(cells)
    print("minimized to", len(small), "cells")
    dissect(small)
