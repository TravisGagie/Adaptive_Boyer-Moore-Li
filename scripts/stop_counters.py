#!/usr/bin/env python3
"""Pseudo-MEMs searched before the stop, recomputed from the -l 1 reference and the sorted pseudo-MEMs, for
KeBaB 1.1.0's `ropebwt3 mem -T t` (ropebwt3_kebab.patch) and for our `mem --top=t --pm` (patches/ropebwt3-top.patch).
Both stopping rules are deterministic given each pseudo-MEM's MEMs of length >= L:

  theirs: search pseudo-MEMs longest first; before each, stop if t MEMs are kept and the t-th longest kept
          length kth > the pseudo-MEM's length. Every pseudo-MEM is searched with the fixed -l L. No fallback.
  ours:   the same order; the threshold starts at L and, once t MEMs are held, is the t-th longest + 1; stop at
          the first pseudo-MEM shorter than the threshold. A read with fewer than t MEMs of length >= L in its
          pseudo-MEMs is searched whole from 1 (the fallback); its final threshold is then the read's t-th longest
          MEM length + 1, or 1 if it has fewer than t MEMs.

  python3 stop_counters.py PM.bin REF.top30.zst WHOLE.tsv L [t ...]

PM.bin is the KBPM file of the same scan (the same pseudo-MEMs, in the same order, as KeBaB's sorted FASTA output).
REF lists each read's 30 longest MEMs (ties included), in read order; WHOLE.tsv gives the read names in order.
Each reference MEM of length >= L lies in exactly one pseudo-MEM (they overlap by at most k - 2 < L characters).
A read whose reference list is cut at 30 with the 30th of length >= L may have unlisted MEMs of length >= L; they
are shorter than every listed one, and the script counts the reads where they could change the result
("uncertain").
"""
import sys, struct, subprocess, statistics
import numpy as np


def refs(fn):
    p = subprocess.Popen(['zstdcat', fn], stdout=subprocess.PIPE, text=True)
    name, sp = None, []
    for l in p.stdout:
        a = l.split('\t', 3)
        if a[0] != name:
            if name is not None: yield name, sp
            name, sp = a[0], []
        sp.append((int(a[1]), int(a[2])))
    if name is not None: yield name, sp
    assert p.wait() == 0


def main():
    pm_fn, ref_fn, whole_fn, L = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
    TS = [int(x) for x in sys.argv[5:]] or [1, 5, 10, 20]
    a = np.fromfile(pm_fn, dtype='<u4')
    assert a[:1].tobytes() == b'KBPM' and a[1] == 1
    names = [l.split('\t', 1)[0] for l in open(whole_fn)]
    R = refs(ref_fn); nxt = next(R, None)
    st = {t: dict(th_n=0, th_len=0, th_short=0, ou_n=0, ou_len=0, ou_fb=0, ou_fb_len=0, final=[], uncertain=0) for t in TS}
    o = 2
    for name in names:
        k = int(a[o]); o += 1
        fr = a[o:o + 2 * k].reshape(-1, 2).astype(np.int64); o += 2 * k
        sp = []
        if nxt is not None and nxt[0] == name: sp = nxt[1]; nxt = next(R, None)
        lens_all = sorted((e - s for s, e in sp), reverse=True)
        cut = len(sp) >= 30 and lens_all[-1] >= L       # unlisted MEMs of length >= L may exist
        flen = (fr[:, 1] - fr[:, 0]) if k else np.zeros(0, np.int64)
        # MEMs of length >= L per pseudo-MEM
        per = [[] for _ in range(k)]
        if k:
            for s, e in sp:
                if e - s < L: continue
                j = np.nonzero((fr[:, 0] <= s) & (e <= fr[:, 1]))[0]
                assert len(j) == 1, (name, s, e, len(j))
                per[j[0]].append(e - s)
        for t in TS:
            S = st[t]
            # theirs
            kept = []; n = 0; ln = 0; unsure = False
            for j in range(k):
                if cut and j and len(kept) < t: unsure = True   # unlisted MEMs found so far could already make t
                if len(kept) >= t and sorted(kept, reverse=True)[t - 1] > flen[j]: break
                n += 1; ln += int(flen[j]); kept += per[j]
            S['th_n'] += n; S['th_len'] += ln; S['th_short'] += len(kept) < t
            # ours
            held = []; thr = L; n = 0; ln = 0
            for j in range(k):
                if cut and j and len(held) < t: unsure = True
                if flen[j] < thr: break
                n += 1; ln += int(flen[j]); held = sorted(held + per[j], reverse=True)[:t]
                if len(held) == t: thr = held[-1] + 1
            S['ou_n'] += n; S['ou_len'] += ln
            if len(held) < t:
                S['ou_fb'] += 1; S['ou_fb_len'] += int(whole_len[name])
                S['final'].append(lens_all[t - 1] + 1 if len(lens_all) >= t else 1)
            else: S['final'].append(thr)
            S['uncertain'] += unsure
    assert nxt is None and o == len(a), 'inputs out of step'
    for t in TS:
        S = st[t]; f = S['final']
        print(f'L={L}\tt={t}\ttheirs: searched {S["th_n"]} pseudo-MEMs, {S["th_len"]} bp; reads with fewer than t MEMs {S["th_short"]}'
              f'\tours: searched {S["ou_n"]} pseudo-MEMs, {S["ou_len"]} bp; fallbacks {S["ou_fb"]} ({S["ou_fb_len"]} bp); '
              f'final threshold mean {statistics.fmean(f):.2f}, median {statistics.median(f)}\tuncertain {S["uncertain"]}', flush=True)


whole_len = {}
for l in open(sys.argv[3]):
    x = l.rstrip('\n').split('\t'); whole_len[x[0]] = int(x[2])
main()
