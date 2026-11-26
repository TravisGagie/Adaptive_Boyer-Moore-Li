#!/usr/bin/env python3
# mem_profile.py MEMS reads.fq: from each read's 10 longest MEMs (ropebwt3 mem --top=10 -l 1 output, or a longer
# per-read list such as c1.top30.zst), the share of reads with no MEM >= 40, with fewer than 10 MEMs >= 40, and the
# medians of the longest and of the 10th longest MEM length (a read with fewer than 10 MEMs counts as 0).
import sys, subprocess, statistics
f = sys.argv[1]
src = subprocess.Popen(['zstdcat', f], stdout=subprocess.PIPE, text=True).stdout if f.endswith('.zst') else open(f)
L = {}
for l in src:
    x = l.split('\t'); L.setdefault(x[0], []).append(int(x[2]) - int(x[1]))
names = [l[1:].split()[0] for i, l in enumerate(open(sys.argv[2])) if i % 4 == 0]
top = [sorted(L.get(n, []), reverse=True)[:10] for n in names]
n = len(names); no40 = sum(1 for t in top if not t or t[0] < 40); few = sum(1 for t in top if len(t) < 10 or t[9] < 40)
print('reads %d; no MEM >= 40: %d (%.2f%%); fewer than 10 MEMs >= 40: %d (%.2f%%); median longest %g; median 10th longest %g; reads with no MEM at all %d' % (
    n, no40, 100 * no40 / n, few, 100 * few / n, statistics.median(t[0] if t else 0 for t in top),
    statistics.median(t[9] if len(t) >= 10 else 0 for t in top), sum(1 for t in top if not t)))
