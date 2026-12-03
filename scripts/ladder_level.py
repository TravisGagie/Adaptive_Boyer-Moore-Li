#!/usr/bin/env python3
"""ladder_level.py RUNS NAMES t q: rung 7's first level (2026-12-03). RUNS (comma-separated) are exact --top=t
outputs for the sampled reads NAMES. For each read, v is the length of its t-th longest MEM (0 if it has fewer than
t). Prints the largest L0 such that at least a fraction q of the sampled reads have v >= L0 (the ceil(q n)-th
largest v), and at least 21, KeBaB's minimum for k = 20."""
import sys, math
runs, names, t, q = sys.argv[1].split(','), sys.argv[2], int(sys.argv[3]), float(sys.argv[4])
lens = {}
for f in runs:
    for line in open(f):
        x = line.split('\t'); lens.setdefault(x[0], []).append(int(x[2]) - int(x[1]))
v = []
for line in open(names):
    l = sorted(lens.get(line.split('\t', 1)[0].rstrip('\n'), []), reverse=True)
    v.append(l[t - 1] if len(l) >= t else 0)
v.sort(reverse=True)
print(max(21, v[math.ceil(q * len(v)) - 1]))
