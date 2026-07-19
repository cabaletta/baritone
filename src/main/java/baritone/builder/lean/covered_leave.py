#!/usr/bin/env python3
"""The head-row-cover countermodel: disproves the covered-column leave delegation.

SliceManager's leave stamp skips columns that carry band blocks at EITHER band row
and drops the stamp when nothing uncovered remains ("its ordering against the wall
above it is that wall's own peel plus the gates"). The delegation is sound only
through FEET-row covers, which charge the leave band reach-form; a HEAD-row cover
(a canopy two above the slice) suppresses the stamp while charging nothing - the
level-parity hole this schematic exploits.

The countermodel (lifted onto a single bottom slab so the v0 one-bottom intake rule
accepts it): slab B at y0; U, a 1-block slice at y1; a Chebyshev-2 ring at y2 with
one hole H (the hole keeps U reach-tied, so the ring passes the weak head-band
floor - a closed ring is always held by U's reach charge); a canopy at y3 directly
two above U (covers U's only column, charges nothing in U's leave band); a lip at
y3 over H, gated on the ring. Under the Java-form ledger the adversarial conforming
order B, ring, lip, U passes gates + eligibility + reservation at every step and
entombs the player atop U (the live leave-band flood cannot reach the exterior).
Under the proven touch-form ledger (Strategy.lean: leave rank = first round the
band flood comes cardinally adjacent to the slice, strict positive reach-band
floor) the ring is held at its first attempt: U's leave rank is 1 - the ring and
the lip both block the flood from lapping U's side at round 0 - and the ring's
rank is 0.

Same epistemic status as fortress.py: the greedy planner would serve U first and
never trip this - the deadlock is adversarial-order, at the level of the RULE SET,
which is the standard the conforming-class proof holds everything to. Resolution
LANDED: SliceManager.stampBandPeels' atBaseline stamp is the touch form (min
firstWalk over the plus-dilated footprint, depth-zero drop), and this schematic is
pinned as PlannerTest.aHeadRowCanopyNeverHidesTheBuriedBlocksEscapeCharge with the
start parked beside the ring; see PLAN.md section 13.

Hypothesis-selection only - NEVER part of the trust chain.
"""
import sys
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import progress_fuzz as pf


class JavaSim(pf.Sim):
    """Leave charges/drains the Java way: max firstWalk over UNCOVERED columns
    (covered = band blocks at either row above), dropped when 0/none."""

    def java_leave(self, y, i):
        w = self.w
        _, eras = w.band(y)
        best = 0
        for q in w.slices[i]:
            col = (q[0], q[2])
            if any((col[0], yy, col[1]) in w.schematic for yy in (y, y + 1)):
                continue
            for d in range(len(eras) + 1):
                if col in w.flood(y, w.erased_up_to(y, d)):
                    best = max(best, d)
                    break
        return best if best > 0 else None

    def charges(self, y, i):
        if self.w.lvl[i] == y:
            return self.w.has_peel(y, i)
        if self.w.lvl[i] == y - 1:
            return self.java_leave(y, i)
        return None

    def drains(self, iR, iU):
        if self.w.lvl[iU] != self.w.lvl[iR] - 2:
            return False
        r = self.w.has_peel(self.w.lvl[iR] - 1, iR)
        d = self.java_leave(self.w.lvl[iR] - 1, iU)
        return r is not None and d is not None and r < d


def build():
    slab = {(x, 0, z) for x in range(-3, 4) for z in range(-3, 4)}
    u = {(0, 1, 0)}
    ring = {(x, 2, z) for x in range(-2, 3) for z in range(-2, 3)
            if max(abs(x), abs(z)) == 2} - {(2, 2, 0)}
    canopy = {(0, 3, 0)}
    lip = {(2, 3, 0)}
    return slab | u | ring | canopy | lip


def main():
    cells = build()
    w = pf.World(cells)
    for b in cells:
        assert any(q[1] < 0 or q in cells for q in pf.gate_box(b)), b
    order = [w.slice_of[(0, 0, 0)], w.slice_of[(-2, 2, 0)],
             w.slice_of[(2, 3, 0)], w.slice_of[(0, 1, 0)]]
    names = ['slab', 'ring', 'lip', 'U']
    iU = order[-1]
    print('U leave rank: touch-form =', w.leave_rank(2, iU),
          ' java-form =', JavaSim(w).java_leave(2, iU))
    for label, sim in [('java-form', JavaSim(w, strict_feet=True)),
                       ('touch-form', pf.Sim(w, strict_feet=True))]:
        built, pending = set(), set(range(len(w.slices)))
        log = []
        entombed = None
        for i, name in zip(order, names):
            ok = (sim.gates_ok(built, i) and sim.eligible(i, pending)
                  and sim.reserve_ok(built, i, pending))
            log.append(name + (':ok' if ok else ':HELD'))
            if not ok:
                break
            built |= set(w.slices[i])
            pending.discard(i)
            if name == 'U':
                entombed = (0, 0) not in sim.live_band_reach(built, 2)
        tail = f'  ENTOMBED={entombed}' if entombed is not None else ''
        print(f'{label}: {" ".join(log)}{tail}')
    print('expected: java-form serves all four and entombs; touch-form holds the ring')


if __name__ == '__main__':
    main()
