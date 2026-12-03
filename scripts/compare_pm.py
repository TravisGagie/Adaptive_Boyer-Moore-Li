#!/usr/bin/env python3
"""Compare two KBPM v1 pseudo-MEM files read by read (e.g. KeBaB's ordinary scan and its skip-ahead scan).
   python3 compare_pm.py A.bin B.bin
Prints the number of reads, pseudo-MEMs and total length in each, and how many reads have different sets of
pseudo-MEMs, with the differences classified: a pseudo-MEM only in A or only in B, contained in one of the
other's, or overlapping one of the other's. Streams both files."""
import sys, struct
def reads(fn):
    with open(fn, 'rb') as f:
        assert f.read(4) == b'KBPM' and struct.unpack('<I', f.read(4))[0] == 1, fn
        while True:
            h = f.read(4)
            if not h: return
            k = struct.unpack('<I', h)[0]
            v = struct.unpack(f'<{2 * k}I', f.read(8 * k)) if k else ()
            yield [(v[i], v[i + 1]) for i in range(0, 2 * k, 2)]
def main():
    a_fn, b_fn = sys.argv[1:3]
    n = na = nb = la = lb = diff = 0; cls = dict(only_a=0, only_b=0, a_inside_b=0, b_inside_a=0, overlap=0)
    ex = []
    for A, B in zip(reads(a_fn), reads(b_fn)):
        n += 1; na += len(A); nb += len(B); la += sum(e - s for s, e in A); lb += sum(e - s for s, e in B)
        if sorted(A) == sorted(B): continue
        diff += 1
        sa, sb = set(A), set(B)
        for x, mine, other, key_in in ((sa - sb, 'a', sb, 'a_inside_b'), (sb - sa, 'b', sa, 'b_inside_a')):
            for s, e in x:
                if any(s2 <= s and e <= e2 for s2, e2 in other): cls[key_in] += 1
                elif any(s < e2 and s2 < e for s2, e2 in other): cls['overlap'] += 1
                else: cls['only_' + mine] += 1
        if len(ex) < 5: ex.append((n - 1, sorted(sa - sb)[:5], sorted(sb - sa)[:5]))
    print(f'reads {n}; A {na} pseudo-MEMs, {la} bp; B {nb} pseudo-MEMs, {lb} bp; reads whose sets differ {diff}; {cls}')
    for e in ex: print('  read', *e)
main()
