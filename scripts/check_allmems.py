#!/usr/bin/env python3
# check_allmems.py frag.mem whole.mem: row B against row A. frag.mem is ropebwt3 mem output on pseudo-MEMs named
# READ:START-END (1-based inclusive); its MEMs, mapped back to read coordinates, must be exactly whole.mem's (name,
# start, end, count; 0-based, end exclusive), read by read. Both in read order; .zst read through zstdcat.
# check_allmems.py --whole run.mem whole.mem: the same for a whole-read run (no mapping back).
import sys, subprocess
# Every input is read to the end and counted, and zstdcat must exit 0 (2026-11-18: a failed decompressor or a
# truncated input stops the check instead of passing silently).
PROCS, LINES = [], {}
def open_any(f):
    LINES[f] = 0
    if f.endswith('.zst'):
        p = subprocess.Popen(['zstdcat', f], stdout=subprocess.PIPE, text=True); PROCS.append((f, p)); src = p.stdout
    else: src = open(f)
    for line in src: LINES[f] += 1; yield line
def inputs_ok():
    for f, p in PROCS:
        if p.wait() != 0: sys.exit('== %s: zstdcat exited %d' % (f, p.returncode))
    return 'lines read: ' + ', '.join('%s %d' % (f, n) for f, n in LINES.items())
def groups(f, frag):
    cur, sp = None, []
    for line in open_any(f):
        x = line.rstrip('\n').split('\t')
        if len(x) < 4: continue
        name, s, e = x[0], int(x[1]), int(x[2])
        if frag:
            name, rng = name.rsplit(':', 1); off = int(rng.split('-')[0]) - 1; s += off; e += off
        if name != cur:
            if cur is not None: yield cur, sp
            cur, sp = name, []
        sp.append((s, e, x[3]))
    if cur is not None: yield cur, sp
FRAG = sys.argv[1] != '--whole'; args = sys.argv[1:] if FRAG else sys.argv[2:]
B, A = groups(args[0], FRAG), groups(args[1], False)
nb = na = reads = bad = 0; b = next(B, None); a = next(A, None)
while b is not None or a is not None:
    if b is not None and a is not None and b[0] == a[0]:
        reads += 1; nb += len(b[1]); na += len(a[1])
        if sorted(b[1]) != sorted(a[1]):
            bad += 1
            if bad <= 5: print('  differs:', a[0], len(b[1]), len(a[1]))
        b = next(B, None); a = next(A, None)
    else:
        bad += 1
        if bad <= 5: print('  read only in one:', b and b[0], a and a[0])
        sys.exit('== B and A: reads out of step (%d differing so far)' % bad)
print(inputs_ok())
print(('B' if FRAG else args[0]) + ' against A: reads with MEMs %d, MEMs %d / %d, reads differing %d -> %s' % (reads, nb, na, bad, 'SAME' if bad == 0 and nb == na else 'DIFFERENT'))
sys.exit(0 if bad == 0 and nb == na else 1)
