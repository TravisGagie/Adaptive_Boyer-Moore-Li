#!/usr/bin/env python3
"""Checks the ladder's --top outputs (2026-12-03) read by read against the whole-read -l 1 reference.

  check_ladder.py RUNS REF.top30.zst WHOLE.tsv t L
      RUNS     one output file, or several joined by commas (e.g. a first level and its fall-backs); each is
               ropebwt3 mem --top output (name, start, end, ...; read coordinates). A read may appear in at most
               one of them, and the files need not be in read order.
      WHOLE    the reads in file order (name, 0, length), as written by the timing scripts.
      L        0 for an exact run (rungs 5b, 6, 7): every read's sorted lengths must equal the reference's t
               longest. Otherwise the run's minimum length with no fall-back (rungs 4', 5a): a read must get
               the t longest of the reference's MEMs of length >= L, or all of them if there are fewer than t.

Also: at most t MEMs per read, no MEM twice, each a MEM of the reference. Prints the number of reads with fewer
than t MEMs in the output. t <= 20, so the reference (30 longest with ties) holds every MEM that matters.
"""
import sys, subprocess
runs, ref, whole, t, L = sys.argv[1].split(','), sys.argv[2], sys.argv[3], int(sys.argv[4]), int(sys.argv[5])
assert t <= 20
got, owner = {}, {}
for f in runs:
    seen = set()
    for line in open(f):
        x = line.split('\t')
        if len(x) < 3: continue
        n = x[0]
        if n not in seen:
            if n in owner: sys.exit('read %s is in both %s and %s' % (n, owner[n], f))
            seen.add(n); owner[n] = f; got[n] = []
        got[n].append((int(x[1]), int(x[2])))
p = subprocess.Popen(['zstdcat', ref], stdout=subprocess.PIPE, text=True)
refm, cur, sp = {}, None, []
def flush():
    if cur is not None: refm[cur] = sp
for line in p.stdout:
    x = line.split('\t')
    if x[0] != cur: flush(); cur, sp = x[0], []
    sp.append((int(x[1]), int(x[2])))
flush()
if p.wait() != 0: sys.exit('zstdcat failed')
n = short = too_many = dup = not_mem = wrong = 0; nmem = 0; first = []; nrun = 0
for line in open(whole):
    name = line.split('\t', 1)[0]; n += 1
    g = got.pop(name, []); e = refm.get(name, [])
    nmem += len(g)
    lens = sorted((b - a for a, b in e if L == 0 or b - a >= L), reverse=True)[:t]
    bad = []
    if len(g) < t: short += 1
    if len(g) > t: too_many += 1; bad.append('more than t')
    if len(set(g)) != len(g): dup += 1; bad.append('duplicate')
    if not set(g) <= set(e): not_mem += 1; bad.append('not a reference MEM')
    if sorted((b - a for a, b in g), reverse=True) != lens: wrong += 1; bad.append('lengths')
    if bad and len(first) < 5:
        first.append('%s: %s; got %s; want lengths %s' % (name, ', '.join(bad), sorted(g), lens))
if got: sys.exit('%d reads in the output are not in WHOLE, e.g. %s' % (len(got), next(iter(got))))
for x in first: print('  ' + x)
print('%s t = %d L = %d: reads %d, MEMs %d, reads with fewer than t MEMs %d; more than t %d, duplicates %d, '
      'not reference MEMs %d, wrong lengths %d -> %s' % (','.join(runs), t, L, n, nmem, short, too_many, dup,
      not_mem, wrong, 'EXACT' if too_many + dup + not_mem + wrong == 0 else 'FAILED'))
