#!/usr/bin/env python3
"""Engineered hard cases + targeted fuzzing + witness-hypothesis checks."""
import random
import sys
import progress_fuzz as pf


def parse_levels(levels):
    """levels: list of row-strings per y; '.'=air, else schematic."""
    cells = set()
    for y, grid in enumerate(levels):
        for z, row in enumerate(grid):
            for x, ch in enumerate(row):
                if ch != '.':
                    cells.add((x, y, z))
    return cells


def skylight():
    """The heldSkylightSlabIsSuspendedAboveItsInteriorChain geometry."""
    y0 = ["#######"] * 7
    y1 = ["......."]
    for z in range(1, 6):
        y1.append(".XXXXX." if z in (1, 5) else
                  (".X.X.X." if z == 3 else ".X...X."))
    y1.append(".......")
    y2 = ["......."] * 7
    y2[3] = "...V..."
    y3 = ["......."]
    for z, row in enumerate([".RRRRR.", ".RR.RR.", ".R...R.",
                             ".RR.RR.", ".RRRRR."], start=1):
        y3.append(row)
    y3.append(".......")
    return parse_levels([y0, y1, y2, y3])


def doubled_slabs():
    """Two skylight-style gap-supported slabs sharing ground — each slab's
    chain sits under a slab, so each leave in the shared head band is deep:
    the mutual-tie configuration."""
    W = 13
    y0 = ["#" * W] * 7
    y1 = ["." * W]
    for z in range(1, 6):
        if z in (1, 5):
            y1.append(".XXXXX.YYYYY.")
        elif z == 3:
            y1.append(".X.X.X.Y.Y.Y.")
        else:
            y1.append(".X...X.Y...Y.")
    y1.append("." * W)
    y2 = ["." * W] * 7
    y3 = ["." * W]
    for z, (a, b) in enumerate(zip(
            [".RRRRR.", ".RR.RR.", ".R...R.", ".RR.RR.", ".RRRRR."],
            ["SSSSS.", "SS.SS.", "S...S.", "SS.SS.", "SSSSS."]), start=1):
        y3.append(a + b)
    y3.append("." * W)
    return parse_levels([y0, y1, y2, y3])


def frozen_bottom():
    """Slab R with a rim wall (direct-supported rim: no rim seed), interior
    chain M holding R's last gap gates, and a separate drain pillar U inside
    a tall collar: shallow reach at the bottom band, deep leave in the
    slab's head band."""
    W = 13
    y0 = ["#" * W] * 9
    # bottom y1: interior chain M under the slab centre + drain U at right
    # + collar feet C
    y1 = ["." * W] * 9
    y1[4] = "...M.....U..."[:W]
    y1[3] = ".........c..."[:W]
    y1[5] = ".........c..."[:W]
    # y2: rim wall ring under the slab rim (5x5 ring at x1..5,z2..6),
    # collar ring around U at (9,4)
    y2 = ["." * W]
    ring = [".WWWWW.", ".W...W.", ".W...W.", ".W...W.", ".WWWWW."]
    rows = ["." * W for _ in range(9)]
    for i, r in enumerate(ring, start=2):
        rows[i] = r + "." * (W - len(r))
    # collar at y2 around U column (9,4)
    for (x, z) in [(8, 3), (9, 3), (10, 3), (8, 4), (10, 4),
                   (8, 5), (9, 5), (10, 5)]:
        row = list(rows[z])
        row[x] = "C"
        rows[z] = "".join(row)
    y2 = rows
    # y3: slab R on the rim (5x5 full at x1..5,z2..6), collar top ring
    rows3 = ["." * W for _ in range(9)]
    for i in range(2, 7):
        rows3[i] = ".RRRRR." + "." * (W - 7)
    for (x, z) in [(8, 3), (9, 3), (10, 3), (8, 4), (10, 4),
                   (8, 5), (9, 5), (10, 5)]:
        row = list(rows3[z])
        row[x] = "D"
        rows3[z] = "".join(row)
    return parse_levels([y0, y1, y2, rows3])


def gen_towers(rng):
    """Targeted generator: ground plate, slabs on rims or gap-chains,
    interior chains, occasional collars/seals around bottom pillars."""
    W = rng.choice([9, 11])
    cells = set()
    for x in range(W):
        for z in range(W):
            cells.add((x, 0, z))
    n_tower = rng.choice([1, 2])
    spots = [(1, 1), (W - 6, W - 6), (1, W - 6), (W - 6, 1)]
    rng.shuffle(spots)
    for t in range(n_tower):
        (ox, oz) = spots[t]
        style = rng.choice(["rim", "gap", "mixed"])
        for dx in range(5):
            for dz in range(5):
                edge = dx in (0, 4) or dz in (0, 4)
                if edge:
                    if style == "rim":
                        cells.add((ox + dx, 2, oz + dz))  # rim wall
                    else:
                        cells.add((ox + dx, 1, oz + dz))  # gap wall low
                cells.add((ox + dx, 3, oz + dz))          # slab
        # interior chain(s)
        for _ in range(rng.choice([1, 2])):
            ix, iz = ox + rng.randint(1, 3), oz + rng.randint(1, 3)
            cells.add((ix, 1, iz))
            if rng.random() < 0.5:
                cells.discard((ix + 0, 3, iz))  # skylight hole above chain
        # occasionally punch slab holes
        for _ in range(rng.randint(0, 3)):
            cells.discard((ox + rng.randint(1, 3), 3, oz + rng.randint(1, 3)))
    # far drain pillar with collar
    if rng.random() < 0.8:
        px, pz = W - 2, rng.randint(1, W - 2)
        cells.add((px, 1, pz))
        for (dx, dz) in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
            if rng.random() < 0.9:
                x2, z2 = px + dx, pz + dz
                if 0 <= x2 < W and 0 <= z2 < W:
                    cells.add((x2, 2, z2))
                    if rng.random() < 0.8:
                        cells.add((x2, 3, z2))
    return cells


def audit_run(w, seed, stats, strict_feet=False):
    """Rollout recording mechanism firings + witness-hypothesis checks."""
    sim = pf.Sim(w, strict_feet=strict_feet)
    rng = random.Random(seed)
    built = set()
    pending = set(range(len(w.slices)))
    last = None
    feet_y = 10 ** 9
    while pending:
        m = sim.menu(built, pending, last, feet_y)
        # mechanism instrumentation
        frozen_now = [i for i in pending if sim.frozen(built, i, pending)]
        if frozen_now:
            stats["frozen_states"] += 1
        for i in pending:
            if not sim.gates_ok(built, i):
                continue
            for j in pending:
                if j != i and any(sim.drains(i, u) for u in pending
                                  if u not in (i, j)):
                    pass
        seeded = [i for i in pending if sim.gap_seeded(i)
                  and any(sim.drains(i, u) for u in pending if u != i)]
        if seeded:
            stats["seeded_danger_states"] += 1
        if not m:
            return {"built": frozenset(built), "pending": frozenset(pending),
                    "feet": feet_y}
        # witness hypothesis H: max-level unsuspended slice is in the menu
        cand = [i for i in pending
                if sim.gates_ok(built, i) and not sim.waiting(built, i)
                and sim.eligible(i, pending)
                and not sim.frozen(built, i, pending)]
        if not cand:
            stats["H_no_cand"] += 1
        else:
            top = max(w.lvl[i] for i in cand)
            tops = [i for i in cand if w.lvl[i] == top]
            in_menu = {i for (i, _, _) in m}
            if not any(i in in_menu for i in tops):
                stats["H_top_not_in_menu"] += 1
        (i, b, sh) = rng.choice(m)
        built |= set(w.slices[i])
        pending.discard(i)
        last = i
        feet_y = b[1] + 1
    return None


def main():
    strict = "--strict-feet" in sys.argv
    stats = {"frozen_states": 0, "seeded_danger_states": 0,
             "H_no_cand": 0, "H_top_not_in_menu": 0}
    fails = 0
    named = [("skylight", skylight()), ("doubled", doubled_slabs()),
             ("frozen_bottom", frozen_bottom())]
    for (name, cells) in named:
        w = pf.World(cells)
        print(f"[{name}] slices={len(w.slices)}")
        for rollout in range(8):
            res = audit_run(w, 100 + rollout, stats, strict)
            if res is not None:
                fails += 1
                print(f"  DEADLOCK rollout={rollout} "
                      f"pending={sorted(res['pending'])} feet={res['feet']}")
                sim = pf.Sim(w)
                for i in sorted(res["pending"]):
                    print(f"    slice {i} lvl={w.lvl[i]} "
                          f"cells={sorted(w.slices[i])[:4]} "
                          f"gates={sim.gates_ok(res['built'], i)} "
                          f"wait={sim.waiting(res['built'], i)} "
                          f"elig={sim.eligible(i, res['pending'])} "
                          f"frozen={sim.frozen(res['built'], i, res['pending'])} "
                          f"resv={sim.reserve_ok(res['built'], i, res['pending'])}")
                break
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    n = int(args[0]) if args else 300
    for it in range(n):
        rng = random.Random(50000 + it)
        cells = gen_towers(rng)
        w = pf.World(cells)
        for rollout in range(2):
            res = audit_run(w, 60000 + it * 10 + rollout, stats, strict)
            if res is not None:
                fails += 1
                print(f"=== DEADLOCK towers it={it}")
                print("schematic =", sorted(cells))
                break
        if fails >= 5:
            break
        if (it + 1) % 100 == 0:
            print(f"... towers {it + 1}, stats={stats}", flush=True)
    print(f"done, fails={fails}, stats={stats}")


if __name__ == "__main__":
    main()
