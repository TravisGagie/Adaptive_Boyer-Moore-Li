#!/usr/bin/env python3
"""Choosing L0 from a sample of the reads (request of 2026-12-03), from the whole-read -l 1 reference.

  python3 l0_sample.py REF.top30.zst WHOLE.tsv [READS.fq] > out.txt

For a read, L0 needs no fallback exactly when its tau-th longest MEM has length >= L0. For tau = 1, 5, 10, 20, v is
each read's tau-th longest MEM length (0 if it has fewer than tau MEMs); the reference lists each read's 30 longest
MEMs with ties, so v is exact for tau <= 20.

The L0 for level q: the largest x such that at least a fraction q of the reads have v >= x, i.e. the
ceil(q n)-th largest v. From a sample, the same with the sample's n; the fraction of all reads it works for is
the share of all reads with v >= that x.

  1. the full distribution: L0 at q = 50, 75, 90, 95, 99, 99.9%
  2. random samples of 100, 1,000, 5,000, 20,000 reads without replacement, 1,000 repetitions (seed 20261203):
     for q = 90, 99, 99.9%, the median and 5th / 95th percentiles of the estimate and of the share it works for
  3. the first 100, 1,000, 5,000, 20,000 reads of the file
  4. read length (and, with READS.fq, mean base quality) as predictors: Spearman correlations with v, and v's
     10th / 50th / 90th percentiles by read-length decile
"""
import sys, math, subprocess
import numpy as np
from scipy.stats import spearmanr

TS = (1, 5, 10, 20)
ref, whole = sys.argv[1], sys.argv[2]
fq = sys.argv[3] if len(sys.argv) > 3 else None

names, rlen = [], []
for l in open(whole):
    a = l.rstrip('\n').split('\t'); names.append(a[0]); rlen.append(int(a[2]))
idx = {n: i for i, n in enumerate(names)}
N = len(names); rlen = np.array(rlen)
V = {t: np.zeros(N, np.int64) for t in TS}
p = subprocess.Popen(['zstdcat', ref], stdout=subprocess.PIPE, text=True)
cur, ls = None, []
def close(name, ls):
    ls.sort(reverse=True); i = idx[name]
    for t in TS:
        if len(ls) >= t: V[t][i] = ls[t - 1]
for l in p.stdout:
    a = l.split('\t', 3)
    if a[0] != cur:
        if cur is not None: close(cur, ls)
        cur, ls = a[0], []
    ls.append(int(a[2]) - int(a[1]))
if cur is not None: close(cur, ls)
assert p.wait() == 0


def l0_for(v_sorted_desc, q):
    return int(v_sorted_desc[math.ceil(q * len(v_sorted_desc)) - 1])


def share(v_all_sorted_asc, x):   # share of all reads with v >= x
    return 1 - np.searchsorted(v_all_sorted_asc, x, side='left') / len(v_all_sorted_asc)


print(f'reads {N}')
print('\n## 1. L0 that works for a fraction q of all reads (the tau-th longest MEM is at least L0)\n')
Q1 = (0.5, 0.75, 0.9, 0.95, 0.99, 0.999)
print('| tau | ' + ' | '.join(f'{q:.1%}' for q in Q1) + ' |')
print('|---:|' + '---:|' * len(Q1))
for t in TS:
    d = np.sort(V[t])[::-1]
    print(f'| {t} | ' + ' | '.join(str(l0_for(d, q)) for q in Q1) + ' |')

Q2 = (0.9, 0.99, 0.999); SIZES = (100, 1000, 5000, 20000)
rng = np.random.default_rng(20261203)
print('\n## 2. Random samples (1,000 repetitions): estimated L0, median [5th, 95th percentile]; share of all reads '
      'it works for, median [5th, 95th]\n')
print('| tau | q | true L0 | ' + ' | '.join(f'n = {n:,}' for n in SIZES) + ' |')
print('|---:|---:|---:|' + '---|' * len(SIZES))
for t in TS:
    asc = np.sort(V[t]); d = asc[::-1]
    est = {n: np.empty((1000, len(Q2)), np.int64) for n in SIZES}
    for n in SIZES:
        for r in range(1000):
            s = np.sort(V[t][rng.choice(N, n, replace=False)])[::-1]
            est[n][r] = [l0_for(s, q) for q in Q2]
    for j, q in enumerate(Q2):
        cells = []
        for n in SIZES:
            e = est[n][:, j]; sh = np.array([share(asc, x) for x in e])
            p5, p50, p95 = np.percentile(e, [5, 50, 95]); s5, s50, s95 = np.percentile(sh, [5, 50, 95])
            cells.append(f'{p50:.0f} [{p5:.0f}, {p95:.0f}]; {s50:.2%} [{s5:.2%}, {s95:.2%}]')
        print(f'| {t} | {q:.1%} | {l0_for(d, q)} | ' + ' | '.join(cells) + ' |')

print('\n## 3. The first n reads of the file: estimated L0; share of all reads it works for\n')
print('| tau | q | true L0 | ' + ' | '.join(f'first {n:,}' for n in SIZES) + ' |')
print('|---:|---:|---:|' + '---|' * len(SIZES))
for t in TS:
    asc = np.sort(V[t]); d = asc[::-1]
    for q in Q2:
        cells = []
        for n in SIZES:
            x = l0_for(np.sort(V[t][:n])[::-1], q); cells.append(f'{x}; {share(asc, x):.2%}')
        print(f'| {t} | {q:.1%} | {l0_for(d, q)} | ' + ' | '.join(cells) + ' |')

print('\n## 4. Read length as a predictor\n')
qual = None
if fq:
    qual = np.zeros(N); i = 0
    with open(fq, 'rb') as f:
        for k, line in enumerate(f):
            if k % 4 == 3:
                b = np.frombuffer(line.rstrip(b'\n'), np.uint8); qual[i] = b.mean() - 33; i += 1
    assert i == N
    print(f'mean base quality (Phred, per read): min {qual.min():.2f}, median {np.median(qual):.2f}, max {qual.max():.2f}; '
          f'distinct values {len(np.unique(qual))}\n')
print('| tau | Spearman (read length, tau-th longest) | ' + ('Spearman (mean quality, tau-th longest) |' if fq else ''))
print('|---:|---:|' + ('---:|' if fq else ''))
for t in TS:
    c = spearmanr(rlen, V[t]).correlation
    cq = (spearmanr(qual, V[t]).correlation if fq and len(np.unique(qual)) > 1 else float('nan'))
    print(f'| {t} | {c:.3f} | ' + (f'{cq:.3f} |' if fq else ''))
edges = np.percentile(rlen, np.arange(0, 101, 10))
b = np.clip(np.searchsorted(edges, rlen, side='right') - 1, 0, 9)
print('\nThe tau-th longest MEM by read-length decile: 10th / 50th / 90th percentile\n')
print('| decile | read length | ' + ' | '.join(f'tau = {t}' for t in TS) + ' |')
print('|---:|---|' + '---|' * len(TS))
for k in range(10):
    m = b == k
    cells = [' / '.join(f'{x:.0f}' for x in np.percentile(V[t][m], [10, 50, 90])) for t in TS]
    print(f'| {k + 1} | {edges[k]:,.0f}–{edges[k + 1]:,.0f} ({m.sum():,} reads) | ' + ' | '.join(cells) + ' |')
