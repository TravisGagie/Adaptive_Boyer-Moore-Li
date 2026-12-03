#!/usr/bin/env python3
"""Checks KeBaB 1.1.0's `ropebwt3 mem -T t -l L` output (ropebwt3_kebab.patch: name, start, end, ...; 0-based, end
exclusive, read coordinates) read by read against the whole-read -l 1 reference (each read's 30 longest MEMs, ties
included, in read order).

Their rule keeps every tie at the t-th length and has no fallback. So for each read, let M be the reference MEMs of
length >= L:
  - if |M| >= t: the output must be exactly the MEMs of M at least as long as the t-th longest of M (all ties);
  - if |M| < t: the output must be M itself (no fallback); the read is counted as falling short.
Since t <= 20 < 30 and the reference keeps ties, the expected set is always within the reference's list.

  python3 check_topT.py RUN.mem REF.top30.zst WHOLE.tsv L t
"""
import sys, subprocess


def groups(lines):
    cur, sp = None, []
    for l in lines:
        x = l.split('\t', 3)
        if len(x) < 3: continue
        if x[0] != cur:
            if cur is not None: yield cur, sp
            cur, sp = x[0], []
        sp.append((int(x[1]), int(x[2])))
    if cur is not None: yield cur, sp


run, ref, whole, L, t = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4]), int(sys.argv[5])
p = subprocess.Popen(['zstdcat', ref], stdout=subprocess.PIPE, text=True)
Rg, Fg = groups(open(run)), groups(p.stdout)
rn, fn = next(Rg, None), next(Fg, None)
n = short = short_expected = wrong_pass = wrong_short = dup = mems = ties_extra = 0; first = []
for l in open(whole):
    name = l.split('\t', 1)[0]; n += 1
    got = []
    if rn is not None and rn[0] == name: got = rn[1]; rn = next(Rg, None)
    exp = []
    if fn is not None and fn[0] == name: exp = fn[1]; fn = next(Fg, None)
    mems += len(got)
    if len(set(got)) != len(got): dup += 1
    M = [x for x in exp if x[1] - x[0] >= L]
    if len(M) >= t:
        kth = sorted((e - s for s, e in M), reverse=True)[t - 1]
        want = {x for x in M if x[1] - x[0] >= kth}
        ties_extra += len(want) - t
        if set(got) != want:
            wrong_pass += 1
            if len(first) < 5: first.append(f'{name}: got {sorted(got)[:8]} want {sorted(want)[:8]}')
    else:
        short_expected += 1
        if set(got) != set(M): wrong_short += 1          # all of them: the kept set never reaches t
    if len(got) < t: short += 1
assert rn is None and fn is None, 'inputs not in read order'
assert p.wait() == 0
for x in first: print('  ' + x)
ok = wrong_pass + wrong_short + dup == 0 and short == short_expected
print(f'{run} L={L} t={t}: reads {n}, MEMs {mems} (of which beyond t by ties {ties_extra}); reads with >= t MEMs of length '
      f'>= L: {n - short_expected}, wrong {wrong_pass}; reads with fewer: {short_expected}, wrong {wrong_short}; '
      f'reads whose output has fewer than t MEMs {short}; duplicates {dup} -> {"EXACT" if ok else "FAILED"}')
