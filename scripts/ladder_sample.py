#!/usr/bin/env python3
"""ladder_sample.py NAMES n seed: prints n read names drawn at random without replacement (numpy, fixed seed), in
file order, for rung 7 of the ladder (2026-12-03)."""
import sys
import numpy as np
names = [l.split('\t', 1)[0].rstrip('\n') for l in open(sys.argv[1])]
idx = np.sort(np.random.default_rng(int(sys.argv[3])).choice(len(names), int(sys.argv[2]), replace=False))
sys.stdout.write(''.join(names[i] + '\n' for i in idx))
