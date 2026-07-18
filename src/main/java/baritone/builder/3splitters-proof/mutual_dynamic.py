#!/usr/bin/env python3
"""Dynamic reachability of the mutual-fortress deadlock, and the strict
leave-discipline fix. Adversarial rollouts avoid placing the bottom snakes
for as long as the menu allows."""
import sys

from progress_fuzz import World, run
from fortress import build_mutual


def main():
    schematic, _ = build_mutual(3, 12, 16)
    w = World(schematic)
    bottom = [i for i in range(len(w.slices)) if w.lvl[i] == 0]
    print(f"mutual fortress: {len(w.slices)} slices, bottom snakes {bottom}")
    for strict in (False, True):
        fails = 0
        for seed in range(30):
            res = run(w, seed=seed, strict_leave=strict, avoid=set(bottom))
            if res is not None:
                fails += 1
                if fails == 1:
                    print(f"  strict={strict}: DEADLOCK seed={seed} after "
                          f"{len(res['steps'])} placements; pending="
                          f"{sorted(res['pending'])}; "
                          f"conforming_no_entry={res['conforming_no_entry']}")
                    print(f"    steps: {[s[0] for s in res['steps']]}")
        print(f"  strict={strict}: {fails}/30 adversarial rollouts deadlock")
        sys.stdout.flush()


if __name__ == "__main__":
    main()
