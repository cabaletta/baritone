#!/usr/bin/env python3
"""Progress fuzzer for the Lean conforming menu (lean/Strategy.lean).

Mirrors the Lean semantics (Strategy.lean): same-level connected slices, static band
floods with whole-slice erasure (HasPeel / HasLeaveRank), body-band
eligibility, Waiting/Held/Frozen suspensions, the direct-support reservation
(a dangerously held ring keeps an unbuilt support directly beneath its
plus-dilated footprint) with the GapSeeded (r+1) exemption, and the WalkReach
preemption guard.

Explores reachable states via conforming choices and reports any state with
pending work but an empty menu (deadlock), or a menu whose entries are all
unenterable (stranding).
"""
import random
import sys
from collections import deque
from functools import lru_cache

DIRS = [(1, 0), (-1, 0), (0, 1), (0, -1)]


class World:
    def __init__(self, cells):
        self.schematic = frozenset(cells)  # set of (x, y, z), all y >= 0
        self.cols = {(x, z) for (x, y, z) in cells}
        xs = [x for (x, _, _) in cells]
        zs = [z for (_, _, z) in cells]
        self.x0, self.x1 = min(xs) - 2, max(xs) + 2
        self.z0, self.z1 = min(zs) - 2, max(zs) + 2
        self.slices = self._slices()
        self.slice_of = {}
        for i, S in enumerate(self.slices):
            for q in S:
                self.slice_of[q] = i
        self.lvl = [next(iter(S))[1] for S in self.slices]
        self._peel = {}
        self._leave = {}
        self._eras = {}

    def _slices(self):
        seen, out = set(), []
        for c in self.schematic:
            if c in seen:
                continue
            comp, dq = {c}, deque([c])
            seen.add(c)
            while dq:
                (x, y, z) = dq.popleft()
                for (dx, dz) in DIRS:
                    n = (x + dx, y, z + dz)
                    if n in self.schematic and n not in seen:
                        seen.add(n)
                        comp.add(n)
                        dq.append(n)
            out.append(frozenset(comp))
        return out

    def in_box(self, col):
        return self.x0 <= col[0] <= self.x1 and self.z0 <= col[1] <= self.z1

    def flood(self, y, erased):
        """Static band flood at feet height y with erased cells. Returns
        reached column set (bounded box; the exterior - extOf, every column
        beyond the schematic's xz-bounds - enters via the boundary ring)."""
        reached, dq = set(), deque()
        for x in range(self.x0, self.x1 + 1):
            for z in (self.z0, self.z1):
                reached.add((x, z))
                dq.append((x, z))
        for z in range(self.z0, self.z1 + 1):
            for x in (self.x0, self.x1):
                if (x, z) not in reached:
                    reached.add((x, z))
                    dq.append((x, z))
        while dq:
            c = dq.popleft()
            for (dx, dz) in DIRS:
                n = (c[0] + dx, c[1] + dz)
                if n in reached or not self.in_box(n):
                    continue
                blocked = False
                for yy in (y, y + 1):
                    q = (n[0], yy, n[1])
                    if q in self.schematic and q not in erased:
                        blocked = True
                        break
                if not blocked:
                    reached.add(n)
                    dq.append(n)
        return reached

    def band(self, y):
        """Compute peel ranks + erasure prefix for band y (whole-slice
        erasure, first-touch rounds). Returns (peel: dict slice->p,
        eras: list of erased-cell frozensets by round)."""
        if y in self._peel:
            return self._peel[y], self._eras[y]
        peel, eras, E = {}, [frozenset()], set()
        cand = [i for i in range(len(self.slices))
                if self.lvl[i] in (y, y + 1)]
        p = 0
        while True:
            reach = self.flood(y, E)
            newly = []
            for i in cand:
                if i in peel:
                    continue
                hit = False
                for q in self.slices[i]:
                    if q[1] in (y, y + 1):
                        for (dx, dz) in DIRS:
                            if (q[0] + dx, q[2] + dz) in reach:
                                hit = True
                                break
                    if hit:
                        break
                if hit:
                    newly.append(i)
            if not newly:
                break
            for i in newly:
                peel[i] = p
                E |= set(self.slices[i])
            eras.append(frozenset(E))
            p += 1
        self._peel[y] = peel
        self._eras[y] = eras
        return peel, eras

    def erased_up_to(self, y, k):
        _, eras = self.band(y)
        return eras[min(k, len(eras) - 1)]

    def has_peel(self, y, i):
        peel, _ = self.band(y)
        return peel.get(i)

    def leave_rank(self, y, i):
        """First round whose flood TOUCHES slice i's footprint: reaches a column
        cardinally adjacent to one of its columns (HasLeaveRank, touch-form).
        Do NOT weaken this with gating/porch arguments (sky-transparent flood,
        distance-2 contact): both zero the fortress snake's charge - the plugs
        pinning its rank are themselves cells gated on the snake - and a zeroed
        charge erases the DANGER wholesale: no drain, no reservation, nothing
        keeps the seal shells off the buried snake's entry corridor (the bands
        share a row, so the leave charge in the band above is what shields the
        walls of the entry below). Machine-rejected on the fortress battery."""
        key = (y, i)
        if key in self._leave:
            return self._leave[key]
        _, eras = self.band(y)
        adj = {(q[0] + dx, q[2] + dz) for q in self.slices[i] for (dx, dz) in DIRS}
        out = None
        for d in range(len(eras) + 1):
            reach = self.flood(y, self.erased_up_to(y, d))
            if adj & reach:
                out = d
                break
        self._leave[key] = out
        return out


def plus(b):
    (x, y, z) = b
    yield b
    for (dx, dz) in DIRS:
        yield (x + dx, y, z + dz)


def gate_box(b):
    for c in plus(b):
        yield (c[0], c[1] - 1, c[2])
        yield (c[0], c[1] - 2, c[2])


def down(p, k=1):
    return (p[0], p[1] - k, p[2])


def side(p, d):
    return (p[0] + d[0], p[1], p[2] + d[1])


# shape = (support, cells, approachY) for block b
def shapes(b):
    out = [("direct", down(b), [], b[1]), ("gap", down(b, 2), [down(b)], b[1])]
    for d in DIRS:
        out.append(("lateral", side(b, d), [], b[1] + 1))
        out.append(("diag1", down(side(b, d)), [side(b, d)], b[1]))
        out.append(("diag2", down(side(b, d), 2),
                    [down(side(b, d)), side(b, d)], b[1]))
    return out


class Sim:
    def __init__(self, w, any_gate_reserve=False):
        self.w = w
        # any_gate_reserve: the REJECTED reservation form (any unbuilt gate
        # cell, either depth, may carry a dangerous ring's reserve), kept so
        # the countermodel batteries can demonstrate why the shipped form is
        # the DIRECT-support reservation: a depth-2 reserve can itself be a
        # drain (drains live exactly two below their ring), so mutual
        # fortresses freeze each other's reserves and the whole conforming
        # class deadlocks (mutual_dynamic.py, 30/30 under this flag).
        self.any_gate_reserve = any_gate_reserve

    def solid(self, built, p):
        return p[1] < 0 or p in built

    def fits(self, built, b, sh):
        (_, supp, cells, _) = sh
        if not self.solid(built, supp):
            return False
        for c in cells:
            if self.solid(built, c) or c in self.w.schematic:
                return False
        return True

    def clean(self, built, sh):
        (_, _, cells, _) = sh
        for c in cells:
            for q in gate_box(c):
                if q in self.w.schematic and q not in built:
                    return False
        return True

    def gates_ok(self, built, i):
        for b in self.w.slices[i]:
            for q in gate_box(b):
                if q in self.w.schematic and q not in built:
                    return False
        return True

    def charges(self, y, i):
        """Charge of pending slice i in band y (reach or leave form)."""
        if self.w.lvl[i] == y:
            return self.w.has_peel(y, i)
        if self.w.lvl[i] == y - 1:
            return self.w.leave_rank(y, i)
        return None

    def charge_blocks(self, y, j, r):
        """Does pending slice j's charge in band y forbid rank r? Any charge
        strictly deeper than r blocks; ties never do. Rank-tied feet-row work
        beside a pending escape is legal - the round-d flood already routes
        around every tied column - and what a tie could once smuggle in (the
        fortress seal shells completing a held ring's gates) is the
        reservation's business, not the floor's."""
        d = self.charges(y, j)
        return d is not None and d > r

    def eligible(self, i, pending):
        for y in (self.w.lvl[i], self.w.lvl[i] - 1):
            r = self.w.has_peel(y, i)
            if r is None:
                continue
            for j in pending:
                if j == i:
                    continue
                if self.charge_blocks(y, j, r):
                    return False
        return True

    def waiting(self, built, i):
        for b in self.w.slices[i]:
            if b in built:
                continue
            for sh in shapes(b):
                if self.fits(built, b, sh) and not self.clean(built, sh):
                    return True
        return False

    def walk_reach(self, built, i, h):
        for b in self.w.slices[i]:
            if b in built:
                continue
            for sh in shapes(b):
                if (self.fits(built, b, sh) and self.clean(built, sh)
                        and sh[3] <= h):
                    return True
        return False

    def drains(self, iR, iU):
        if self.w.lvl[iU] != self.w.lvl[iR] - 2:
            return False
        r = self.w.has_peel(self.w.lvl[iR] - 1, iR)
        d = self.w.leave_rank(self.w.lvl[iR] - 1, iU)
        if r is None or d is None:
            return False
        return r < d

    def gap_seeded(self, iR):
        """The unified plus-column seed: some column of a ring block's plus,
        flood-walked at erasure r+1, free at stance height, schematic-or-
        ground-supported two below."""
        y = self.w.lvl[iR] - 1
        r = self.w.has_peel(y, iR)
        if r is None:
            return False
        reach = self.w.flood(y, self.w.erased_up_to(y, r + 1))
        for x in self.w.slices[iR]:
            for c in plus(x):
                if (c[0], c[2]) not in reach:
                    continue
                if down(c) in self.w.schematic:
                    continue
                cdd = down(c, 2)
                if cdd in self.w.schematic or cdd[1] < 0:
                    return True
        return False

    def unbuilt_gates(self, built, iR):
        out = set()
        for b in self.w.slices[iR]:
            for q in gate_box(b):
                if q in self.w.schematic and q not in built:
                    out.add(q)
        return out

    def unbuilt_direct_gates(self, built, iR):
        """The ring's unbuilt DIRECT supports: schematic cells one below its
        plus-dilated footprint - the cells a player serves the ring FROM. Only
        these may carry a reservation: a direct reserve sits at lvl R - 1,
        strictly above every drain (lvl R - 2), so reserve freezes bottom out
        by level and can never cycle (Progress.lean's bottom_thaw)."""
        out = set()
        for b in self.w.slices[iR]:
            for c in plus(b):
                q = down(c)
                if q in self.w.schematic and q not in built:
                    out.add(q)
        return out

    def reserve_cells(self, built, iR):
        if self.any_gate_reserve:
            return self.unbuilt_gates(built, iR)
        return self.unbuilt_direct_gates(built, iR)

    def frozen(self, built, i, pending):
        T = self.w.slices[i]
        for iR in pending:
            if iR == i:
                continue
            ug = self.reserve_cells(built, iR)
            if not ug or not all(q in T for q in ug):
                continue
            if self.gap_seeded(iR):
                continue
            for iU in pending:
                if iU in (i, iR):
                    continue
                if self.drains(iR, iU):
                    return True
        return False

    def reserve_ok(self, built, i, pending):
        T = self.w.slices[i]
        for iR in pending:
            if iR == i:
                continue
            danger = any(self.drains(iR, iU) for iU in pending
                         if iU not in (i, iR))
            if not danger:
                continue
            ug = self.reserve_cells(built, iR)
            if any(q not in T for q in ug):
                continue
            if not self.gap_seeded(iR):
                return False
        return True

    def preempt_ok(self, built, i, pending, land_y):
        for j in pending:
            if j == i:
                continue
            if not self.gates_ok(built, j):
                continue
            if self.waiting(built, j):
                continue
            if not self.eligible(j, pending):
                continue
            if self.frozen(built, j, pending):
                continue
            if not self.walk_reach(built, j, land_y + 1):
                return False
        return True

    def live_band_reach(self, built, y):
        """Live walk at feet height y over the built set, from exterior."""
        w = self.w
        reached, dq = set(), deque()
        for x in range(w.x0, w.x1 + 1):
            for z in (w.z0, w.z1):
                reached.add((x, z))
                dq.append((x, z))
        for z in range(w.z0, w.z1 + 1):
            for x in (w.x0, w.x1):
                if (x, z) not in reached:
                    reached.add((x, z))
                    dq.append((x, z))
        while dq:
            c = dq.popleft()
            for (dx, dz) in DIRS:
                n = (c[0] + dx, c[1] + dz)
                if n in reached or not w.in_box(n):
                    continue
                if (n[0], y, n[1]) in built or (n[0], y + 1, n[1]) in built:
                    continue
                reached.add(n)
                dq.append(n)
        return reached

    def enterable(self, built, i, b, sh, last, feet_y):
        """Approximate hentry: exterior return at the approach band (walk in
        live state), continuation off the just-placed slice, or the gap wake
        one below the block."""
        (name, supp, cells, app) = sh
        if last is not None:
            X = self.w.slices[last]
            if supp in X:
                return True
            if any(side(x, d) == supp for x in X for d in DIRS):
                return True
        if app <= feet_y:
            reach = self.live_band_reach(built, app)
            for (dx, dz) in DIRS:
                if (b[0] + dx, b[2] + dz) in reach:
                    return True
        if name == "gap" and feet_y == b[1] - 1:
            reach = self.live_band_reach(built, b[1] - 1)
            for (dx, dz) in DIRS:
                if (b[0] + dx, b[2] + dz) in reach:
                    return True
        return False

    def menu(self, built, pending, last, feet_y, need_entry=True):
        out = []
        for i in pending:
            if not self.gates_ok(built, i):
                continue
            if not self.eligible(i, pending):
                continue
            if not self.reserve_ok(built, i, pending):
                continue
            for b in self.w.slices[i]:
                got = False
                for sh in shapes(b):
                    if not self.fits(built, b, sh):
                        continue
                    if not self.clean(built, sh):
                        continue
                    if sh[1][1] >= feet_y:
                        continue
                    if not self.preempt_ok(built, i, pending, b[1]):
                        continue
                    if need_entry and not self.enterable(
                            built, i, b, sh, last, feet_y):
                        continue
                    out.append((i, b, sh))
                    got = True
                    break
                if got:
                    break
        return out


def run(w, seed=0, verbose=False, any_gate_reserve=False, avoid=None):
    """Random rollout; returns None on success or a diagnostic dict. `avoid`
    is an adversarial preference: slice indices chosen only when the menu
    offers nothing else."""
    sim = Sim(w, any_gate_reserve=any_gate_reserve)
    rng = random.Random(seed)
    built = set()
    pending = set(range(len(w.slices)))
    last = None
    feet_y = 10 ** 9  # exterior start: descend from anywhere
    steps = []
    while pending:
        m = sim.menu(built, pending, last, feet_y)
        if not m:
            m0 = sim.menu(built, pending, last, feet_y, need_entry=False)
            return {"built": frozenset(built), "pending": frozenset(pending),
                    "last": last, "feet": feet_y, "steps": steps,
                    "conforming_no_entry": [i for (i, _, _) in m0]}
        if avoid:
            pref = [e for e in m if e[0] not in avoid]
            m = pref or m
        (i, b, sh) = rng.choice(m)
        built |= set(w.slices[i])
        pending.discard(i)
        last = i
        feet_y = b[1] + 1
        steps.append((i, b, sh[0]))
    return None


def gen_schematic(rng, nx=5, ny=4, nz=5, fill=0.35):
    """Random supported-ish schematic: grow upward so each added cell has a
    potential support (schematic-or-ground) in its own gate box."""
    cells = set()
    for y in range(ny):
        for x in range(nx):
            for z in range(nz):
                if rng.random() < fill:
                    b = (x, y, z)
                    if y == 0 or y == 1 or any(
                            q in cells or q[1] < 0 for q in gate_box(b)):
                        cells.add(b)
    return cells


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    n_iter = int(args[0]) if args else 300
    seed0 = int(args[1]) if len(args) > 1 else 0
    fails = 0
    for it in range(n_iter):
        rng = random.Random(seed0 + it)
        cells = gen_schematic(rng)
        if not cells:
            continue
        w = World(cells)
        for rollout in range(3):
            res = run(w, seed=seed0 * 1000 + it * 10 + rollout)
            if res is not None:
                fails += 1
                print(f"=== FAIL it={it} rollout={rollout} "
                      f"nslices={len(w.slices)}")
                print("schematic =", sorted(cells))
                print("steps =", res["steps"])
                print("pending =", sorted(res["pending"]))
                print("feet =", res["feet"])
                print("conforming_no_entry =", res["conforming_no_entry"])
                for i in sorted(res["pending"]):
                    built = res["built"]
                    pend = res["pending"]
                    sim = Sim(w)
                    print(f"  slice {i} lvl={w.lvl[i]} "
                          f"gates={sim.gates_ok(built, i)} "
                          f"waiting={sim.waiting(built, i)} "
                          f"elig={sim.eligible(i, pend)} "
                          f"frozen={sim.frozen(built, i, pend)} "
                          f"reserve={sim.reserve_ok(built, i, pend)}")
                if fails >= 5:
                    return
                break
    print(f"done: {n_iter} schematics, {fails} failures")


if __name__ == "__main__":
    main()
