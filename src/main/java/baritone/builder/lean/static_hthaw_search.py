#!/usr/bin/env python3
"""Static-state search for the bottom-thaw obligation (hthaw).

WalkSched.progress's open hypothesis concerns frozen slices at the minimum
pending level. The dynamic fuzzer only visits REACHABLE states; the Lean
obligation quantifies over every state satisfying the WalkSched fields. This
searcher enumerates exactly those: for each schematic, every union-of-slices
built set satisfying GateSound + PeelSoundB + Reserved (with scaf = emptyset,
built subset schematic, atomicity by construction), and reports two levels of
trouble at the bottom:

  STRONG hit ("hthaw as stated is false"): some min-level pending slice is
  Frozen.
  FATAL hit ("progress's bottom witness is gone"): every min-level pending
  slice that is body-eligible is Frozen - then the menu derivation collapses.

Hypothesis-selection only - NEVER part of the trust chain.
"""
import random
import sys

from progress_fuzz import World, Sim, gate_box, gen_schematic


def good_slices(w):
    """GoodSlice.seeded for every slice + hrkP (reach-band peel exists)."""
    for i, S in enumerate(w.slices):
        if not any(q[1] < 0 or q in w.schematic
                   for b in S for q in gate_box(b)):
            return False
        if w.has_peel(w.lvl[i], i) is None:
            return False
    return True


def slice_dep_masks(w):
    """dep[i] = bitmask of slices holding schematic gateBox cells of slice i
    (GateSound closure at slice granularity)."""
    dep = []
    for S in w.slices:
        m = 0
        for b in S:
            for q in gate_box(b):
                if q in w.schematic:
                    m |= 1 << w.slice_of[q]
        dep.append(m)
    return dep


def peel_sound_b(w, sim, built_ids, pending_ids):
    """Built slice W, band y in {lvl W, lvl W - 1} where W has a peel r:
    every pending charge d in that band satisfies d <= r."""
    for iw in built_ids:
        for y in (w.lvl[iw], w.lvl[iw] - 1):
            r = w.has_peel(y, iw)
            if r is None:
                continue
            for iu in pending_ids:
                d = sim.charges(y, iu)
                if d is None:
                    continue
                if d > r:
                    return False
    return True


def reserved_ok(w, sim, built, pending_ids):
    """The Reserved invariant: every dangerously held pending ring keeps an
    unbuilt direct support or carries its own wake."""
    pending = set(pending_ids)
    for iR in pending_ids:
        danger = any(sim.drains(iR, iU) for iU in pending_ids if iU != iR)
        if not danger:
            continue
        if sim.reserve_cells(built, iR):
            continue
        if not sim.gap_seeded(iR):
            return False
    return True


def search_world(w, report):
    if not good_slices(w):
        return 0
    n = len(w.slices)
    if n > 16:
        return 0
    sim = Sim(w)
    dep = slice_dep_masks(w)
    cells = [set(S) for S in w.slices]
    hits = 0
    for mask in range(1, 1 << n):
        # GateSound at slice granularity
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
        built = set().union(*(cells[i] for i in built_ids))
        if not reserved_ok(w, sim, built, pending_ids):
            continue
        min_lvl = min(w.lvl[i] for i in pending_ids)
        pending = set(pending_ids)
        bottom = [i for i in pending_ids if w.lvl[i] == min_lvl]
        frozen = {i for i in bottom if sim.frozen(built, i, pending)}
        for i in frozen:
            hits += 1
            report(w, built_ids, pending_ids, i, "STRONG")
        elig_ok = [i for i in bottom if i not in frozen
                   and sim.eligible(i, pending)]
        if not elig_ok:
            hits += 1
            report(w, built_ids, pending_ids, None, "FATAL")
    return hits


def report(w, built_ids, pending_ids, i, kind):
    print(f"=== {kind} HIT ===")
    print("schematic =", sorted(w.schematic))
    print("built slices =", built_ids, "pending =", pending_ids)
    if i is not None:
        print(f"frozen min-level slice {i} lvl={w.lvl[i]}:",
              sorted(w.slices[i]))
    else:
        print("no eligible unfrozen min-level slice")
    sys.stdout.flush()


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    n_iter = int(args[0]) if args else 200
    seed0 = int(args[1]) if len(args) > 1 else 0
    total_hits = 0
    n_worlds = 0
    n_states = 0
    for it in range(n_iter):
        rng = random.Random(seed0 + it)
        cells = gen_schematic(rng)
        if not cells:
            continue
        w = World(cells)
        n_worlds += 1
        total_hits += search_world(w, report)
        if it % 20 == 19:
            print(f"...{it + 1}/{n_iter} schematics, {total_hits} hits")
            sys.stdout.flush()
    print(f"done: {n_worlds} schematics searched, {total_hits} hits")


if __name__ == "__main__":
    main()
