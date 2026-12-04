#!/usr/bin/env python3
"""ladder_whole.py B SHORT t: of the reads in SHORT (rerun at 21), the number that went on to the whole-read search
from L = 1: those whose output in B (--top=t -l 21 with the fall-back) has fewer than t MEMs of length >= 21."""
import sys
b, short, t = sys.argv[1], sys.argv[2], int(sys.argv[3])
c = {}
for line in open(b):
    x = line.split('\t')
    if int(x[2]) - int(x[1]) >= 21: c[x[0]] = c.get(x[0], 0) + 1
print(sum(1 for l in open(short) if c.get(l.rstrip('\n'), 0) < t))
