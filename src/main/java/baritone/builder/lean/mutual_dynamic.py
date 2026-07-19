#!/usr/bin/env python3
"""Dynamic reachability of the mutual-fortress deadlock, and the
direct-support reservation that defuses it. Adversarial rollouts avoid
placing the bottom snakes for as long as the menu allows.

Under the rejected any-gate reservation (any unbuilt gate cell, either
depth, may carry a dangerous ring's reserve) the class deadlocks in two
placements: each seal shell is legal - rank-tied with the foreign snake's
leave charge, and each ring still keeps its own snake as a "reserve" - and
the two snakes then freeze each other, each the last-gate holder of a ring
the other drains. The direct-support reservation ends the game before it
starts: a seal shell IS its ring's direct-support row, so placing it whole
would strip the ring's last direct reserve while the foreign snake still
drains it - forbidden - and a snake, two levels below every ring, can never
carry a reserve at all, so the freeze cannot reach the bottom (Progress.lean's
bottom_thaw is a level comparison)."""
import sys

from progress_fuzz import World, run
from fortress import build_mutual


def main():
    schematic, _ = build_mutual(3, 12, 16)
    w = World(schematic)
    bottom = [i for i in range(len(w.slices)) if w.lvl[i] == 0]
    print(f"mutual fortress: {len(w.slices)} slices, bottom snakes {bottom}")
    for any_gate in (True, False):
        label = "any-gate reserve" if any_gate else "direct-support reserve"
        fails = 0
        for seed in range(30):
            res = run(w, seed=seed, any_gate_reserve=any_gate,
                      avoid=set(bottom))
            if res is not None:
                fails += 1
                if fails == 1:
                    print(f"  {label}: DEADLOCK seed={seed} after "
                          f"{len(res['steps'])} placements; pending="
                          f"{sorted(res['pending'])}; "
                          f"conforming_no_entry={res['conforming_no_entry']}")
                    print(f"    steps: {[s[0] for s in res['steps']]}")
        print(f"  {label}: {fails}/30 adversarial rollouts deadlock")
        sys.stdout.flush()


if __name__ == "__main__":
    main()
