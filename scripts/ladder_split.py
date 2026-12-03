#!/usr/bin/env python3
"""ladder_split.py OUT NAMES t SHORT PASS: the split between levels of the ladder's rungs 6 and 7 (2026-12-03).
OUT is ropebwt3 mem --top=t --pm-only output; NAMES lists the reads searched, in file order (first column). Writes
SHORT, the names of the reads with fewer than t MEMs in OUT (in file order, for seqtk subseq), and PASS, OUT's lines
for the other reads, which are final. Prints the counts."""
import sys
out, names, t, short_f, pass_f = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4], sys.argv[5]
cnt = {}
with open(out) as f:
    for line in f:
        n = line.split('\t', 1)[0]; cnt[n] = cnt.get(n, 0) + 1
ok = {n for n, c in cnt.items() if c >= t}
ns = ss = 0
with open(names) as f, open(short_f, 'w') as g:
    for line in f:
        n = line.split('\t', 1)[0].rstrip('\n'); ns += 1
        if n not in ok: g.write(n + '\n'); ss += 1
with open(out) as f, open(pass_f, 'w') as g:
    for line in f:
        if line.split('\t', 1)[0] in ok: g.write(line)
print('reads %d, passed %d, short %d' % (ns, ns - ss, ss), file=sys.stderr)
