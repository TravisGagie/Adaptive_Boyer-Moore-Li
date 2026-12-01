#!/usr/bin/env python3
"""The note's table from the logs in results/ (one thread; wall seconds; peak resident memory).
   python3 scripts/table.py [results]   -> prints results/table.md's contents
Rows: forward-backward (run_fb_bml, a single run); BML and KeBaB + BML (scan + mem -l 40) from retime_base.sh, with
unmodified ropebwt3 and KeBaB (results/retime_base/times.tsv); adaptive BML from L = 1 and from L = 40, and KeBaB +
adaptive BML from L = 40 (binary scan + mem --pm-bin), from retime.sh, with the final patches (results/retime/times.tsv);
adaptive BML from L = 21 and KeBaB + adaptive BML from L = 21, from retime_l0.sh (results/retime_l0/times.tsv).  Each cell is the median over the row's runs (10 for KeBaB + adaptive BML,
3 for the others); for the KeBaB rows, a run's time is its scan plus its ropebwt3 step.  Peak memory is the largest of a row's
runs (of its ropebwt3 step for the KeBaB rows: the scan's is smaller).  Units: decimal, GB = 10^9 bytes; /usr/bin/time's
%M is in KiB (1,024 bytes).  Disk: the sizes in results/indexes/sizes.tsv, in bytes."""
import re, sys, os, glob, statistics
D = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'results')
TL = re.compile(r'^(.*?): ([\d.]+) s wall, [\d.]+ s user,(?: [\d.]+ s system,)? peak (\d+) KB')
def timeline(f):
    for l in open(f):
        m = TL.match(l)
        if m: last = (m[1], float(m[2]), int(m[3]) * 1024 / 1e9)   # peak in GB
    return last
med = statistics.median
TS = [1, 5, 10, 20]
rows = []
fb = timeline(f'{D}/run_fb_bml/fb.err')
rows.append(('forward-backward (mem --old-mem -l 40)', [fb[1]] * 4, fb[2]))
# Every other row: results/retime/times.tsv (retime.sh): row, tau, run, wall_s, peak_KB, step
W, P = {}, {}
for f, keep in (('retime_base', ('BML', 'KB')), ('retime', ('D1', 'D2', 'KA')), ('retime_l0', ('AL', 'KL'))):
    for l in list(open(f'{D}/{f}/times.tsv'))[1:]:
        row, t, r, w, p, st = l.split()
        if row in keep:
            W.setdefault((row, t, st), {})[int(r)] = float(w); P.setdefault((row, st), []).append(int(p) * 1024 / 1e9)
def cells(row, scan):   # per tau: median over runs of (scan + ropebwt3) for the KeBaB rows
    w = []
    for t in TS:
        m = W.get((row, str(t), 'mem')) or W[(row, '-', 'mem')]
        s = W[(row, '-', 'scan')] if scan else {}
        w.append(med(m[r] + s.get(r, 0) for r in m))
    return w, max(P[(row, 'mem')]), len(m)
for row, name, scan in (('BML', 'BML (mem -l 40)', 0), ('KB', 'KeBaB + BML (scan + mem -l 40)', 1),
                        ('D1', 'adaptive BML from L = 1', 0), ('D2', 'adaptive BML from L = 40', 0),
                        ('KA', 'KeBaB + adaptive BML from L = 40 (binary scan + mem --pm-bin)', 1),
                        ('AL', 'adaptive BML from L = 21', 0),
                        ('KL', 'KeBaB + adaptive BML from L = 21 (binary scan + mem --pm-bin)', 1)):
    w, p, n = cells(row, scan); rows.append((f'{name}, {n} runs', w, p))
sc = W[('KA', '-', 'scan')]; sm = med(sc.values())
scan = [(None, None, p) for p in P[('KA', 'scan')]]
print('| method | tau = 1 (s) | 5 | 10 | 20 | peak memory (GB, 10^9 bytes) |')
print('|---|---:|---:|---:|---:|---:|')
for name, w, p in rows:
    print(f'| {name} | ' + ' | '.join(f'{x:,.0f}' for x in w) + f' | {p:.4f} |')
print(f'\nThe binary scan: {sm:.2f} s (median of {len(sc)}), peak {max(r[2] for r in scan):.4f} GB.')
sc = W[('KL', '-', 'scan')]
print(f'The binary scan from L = 21: {med(sc.values()):.2f} s (median of {len(sc)}), peak {max(P[("KL", "scan")]):.4f} GB.')
sz = dict(l.split() for l in open(f'{D}/indexes/sizes.tsv'))
f, k = int(sz['zymo.fmd']), int(sz['zymo.kbb'])
print(f'Disk: ropebwt3 index {f:,} bytes = {f / 1e9:.4f} GB; KeBaB filter {k:,} bytes = {k / 1e9:.4f} GB; together {(f + k) / 1e9:.4f} GB.')
