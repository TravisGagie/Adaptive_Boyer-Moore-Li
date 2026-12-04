#!/usr/bin/env python3
"""Prints the timed ladder's table (2026-12-04) from results/ladder/ladder_times.tsv, and rung 8's with
results/ladder/rung8_times.tsv as a second argument; the one-off builds (record index, read list) are printed apart.

Per run, a rung's total is the sum of its steps; the table gives the median of the three runs' totals, and the
medians of the three runs' scan, search and other (sampling, splitting, seqtk, choosing L0) parts. Rungs 4 to 6 use
the round's skip-ahead scan at 40 (rung 3's scan); rung 7 counts its sample steps, which run once per round, at
every tau. The peak is the largest over the rung's steps and runs, in GB (KiB x 1,024 / 10^9).
"""
import sys, statistics
from collections import defaultdict
fs = sys.argv[1:] or ['results/ladder/ladder_times.tsv']
T = {}
for line in (l for f in fs for l in open(f)):
    x = line.rstrip('\n').split('\t')
    if x[0] == 'rung': continue
    T[(x[0], x[1], int(x[2]), x[3])] = (float(x[4]), int(x[5]))
BUILDS = {k: T.pop(k) for k in list(T) if k[3] in ('fqidx', 'readlist')}  # one-off builds, reported apart
SCAN = {'scan', 'scan40', 'sscan21', 'scanL0', '6scan21', '7scan21', '8scan21'}
SEARCH = {'mem', 'mem40', '6mem21', 'smem40', 'smem21', 'memL0', '7mem21', '8mem21'}
def steps(rung, tau, r):
    s = [k for k in T if k[2] == r and ((k[0] == rung and k[1] == tau) or (rung in '78' and k[0] == rung and k[1] == '-'))]
    if rung in '456': s.append(('3', '-', r, 'scan'))
    return s
def kind(step): return 'scan' if step in SCAN else 'search' if step in SEARCH else 'other'
med = statistics.median
print('| rung | tau | total | scan | search | other | peak GB | runs (totals) |')
print('|---|---:|---:|---:|---:|---:|---:|---|')
for rung, taus in (('3', ['-']), ('4', '1 5 10 20'.split()), ('5', '1 5 10 20'.split()), ('6', '1 5 10 20'.split()),
                   ('7', '1 5 10 20'.split()), ('8', '1 5 10 20'.split())):
    if not any(k[0] == rung for k in T): continue
    for tau in taus:
        tot, parts, peak = [], defaultdict(list), 0
        for r in (1, 2, 3):
            s = steps(rung, tau, r)
            assert s, (rung, tau, r)
            p = defaultdict(float)
            for k in s: p[kind(k[3])] += T[k][0]; peak = max(peak, T[k][1])
            tot.append(sum(p.values()))
            for c in ('scan', 'search', 'other'): parts[c].append(p[c])
        print('| %s | %s | %.1f | %.1f | %.1f | %.1f | %.3f | %s |' % (rung, tau, med(tot), med(parts['scan']),
              med(parts['search']), med(parts['other']), peak * 1024 / 1e9, ' / '.join('%.1f' % t for t in tot)))
for step, what in (('fqidx', "rung 8's record index"), ('readlist', "rung 7's read list")):
    v = [BUILDS[k] for k in sorted(BUILDS) if k[3] == step]
    if v: print('\n%s (%s, built once per reads file, not in the rungs): median %.1f s (%s), peak %.3f GB' % (what, step,
          med([w for w, _ in v]), ' / '.join('%.1f' % w for w, _ in v), max(m for _, m in v) * 1024 / 1e9))
