#!/usr/bin/env python3
"""The note's table from the logs in results/ (one thread; wall seconds; peak resident memory).
   python3 scripts/table.py [results]   -> prints results/table.md's contents
Rows: forward-backward and BML (run_fb_bml), KeBaB + BML (run_abml, B: scan + mem -l 40), adaptive BML from L = 1 and
from L = 40 (run_abml, D1 and D2), KeBaB + adaptive BML from L = 40 (run_binary: the binary scan's median plus ropebwt3
--pm-bin, the median of 3 rounds at t = 1 and 10, one run at t = 5 and 20).  Peak memory is the largest of a row's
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
fb, bml = timeline(f'{D}/run_fb_bml/fb.err'), timeline(f'{D}/run_fb_bml/bml.err')
rows.append(('forward-backward (mem --old-mem -l 40)', [fb[1]] * 4, fb[2]))
rows.append(('BML (mem -l 40)', [bml[1]] * 4, bml[2]))
bs, bm = timeline(f'{D}/run_abml/B.scan.err'), timeline(f'{D}/run_abml/B.mem.err')
rows.append(('KeBaB + BML (scan + mem -l 40)', [bs[1] + bm[1]] * 4, bm[2]))
for x, name in (('D1', 'adaptive BML from L = 1'), ('D2', 'adaptive BML from L = 40')):
    w, p = [], []
    for t in TS:
        runs = [timeline(f) for f in sorted(glob.glob(f'{D}/run_abml/{x}.{t}.r*.err'))]
        w.append(med(r[1] for r in runs)); p += [r[2] for r in runs]
    rows.append((name, w, max(p)))
scan = [timeline(f) for f in sorted(glob.glob(f'{D}/run_binary/scan.r*.err'))]
sm = med(r[1] for r in scan)
w, p = [], []
for t in TS:
    runs = [timeline(f) for f in sorted(glob.glob(f'{D}/run_binary/bin.{t}.r*.err'))]
    w.append(sm + med(r[1] for r in runs)); p += [r[2] for r in runs]
rows.append(('KeBaB + adaptive BML from L = 40 (binary scan + mem --pm-bin)', w, max(p)))
print('| method | tau = 1 (s) | 5 | 10 | 20 | peak memory (GB, 10^9 bytes) |')
print('|---|---:|---:|---:|---:|---:|')
for name, w, p in rows:
    print(f'| {name} | ' + ' | '.join(f'{x:,.0f}' for x in w) + f' | {p:.4f} |')
print(f'\nThe binary scan: {sm:.2f} s (median of {len(scan)}), peak {max(r[2] for r in scan):.4f} GB.')
sz = dict(l.split() for l in open(f'{D}/indexes/sizes.tsv'))
f, k = int(sz['zymo.fmd']), int(sz['zymo.kbb'])
print(f'Disk: ropebwt3 index {f:,} bytes = {f / 1e9:.4f} GB; KeBaB filter {k:,} bytes = {k / 1e9:.4f} GB; together {(f + k) / 1e9:.4f} GB.')
