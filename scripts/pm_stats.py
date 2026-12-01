#!/usr/bin/env python3
"""Pseudo-MEM statistics and fallback counts.
   python3 pm_stats.py pm.bin [pm.bin ...]          number of reads, of pseudo-MEMs, their total length, file size
   python3 pm_stats.py --fallback REF.top30[.zst] L [L ...]
       for each L and tau = 1, 5, 10, 20: the reads with fewer than tau MEMs of length >= L, from the whole-read -l 1
       reference (each read's 30 longest MEMs with ties; tau <= 20 < 30, so a read with tau such MEMs has them listed).
       The reference lists reads in read order, one MEM per line (name, start, end, ...); every read has a MEM."""
import sys, os, struct, subprocess
TS = (1, 5, 10, 20)
def pm(fn):
    with open(fn, 'rb') as f: b = f.read()
    assert b[:4] == b'KBPM' and struct.unpack_from('<I', b, 4)[0] == 1, fn
    o, reads, n, tot = 8, 0, 0, 0
    while o < len(b):
        k = struct.unpack_from('<I', b, o)[0]; o += 4; reads += 1; n += k
        if k:
            v = struct.unpack_from(f'<{2 * k}I', b, o); o += 8 * k
            tot += sum(v[i + 1] - v[i] for i in range(0, 2 * k, 2))
    print(f'{fn}\treads={reads}\tpseudo-MEMs={n}\ttotal length={tot}\tmean={tot / n:.2f}\tbytes={os.path.getsize(fn)}')
def fallback(ref, Ls):
    p = subprocess.Popen(['zstdcat', ref], stdout=subprocess.PIPE, text=True) if ref.endswith('.zst') else None
    f = p.stdout if p else open(ref)
    cnt = {L: {t: 0 for t in TS} for L in Ls}; reads = 0
    def close(lens):
        for L in Ls:
            m = sum(1 for x in lens if x >= L)
            for t in TS: cnt[L][t] += m < t
    name, lens = None, []
    for l in f:
        a = l.split('\t')
        if a[0] != name:
            if name is not None: close(lens); reads += 1
            name, lens = a[0], []
        lens.append(int(a[2]) - int(a[1]))
    if name is not None: close(lens); reads += 1
    if p: assert p.wait() == 0, 'zstdcat failed'
    print(f'reads={reads}')
    for L in Ls: print(f'L0={L}\t' + '\t'.join(f'tau={t}: {cnt[L][t]}' for t in TS))
if sys.argv[1] == '--fallback': fallback(sys.argv[2], [int(x) for x in sys.argv[3:]])
else:
    for fn in sys.argv[1:]: pm(fn)
