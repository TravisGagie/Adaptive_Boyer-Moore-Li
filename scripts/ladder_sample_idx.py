#!/usr/bin/env python3
"""ladder_sample_idx.py READS.fq IDX n seed NAMES: rung 8's sample (2026-12-04), without a pass over the reads. Draws n
record numbers uniformly without replacement (numpy, fixed seed; the same draw as ladder_sample.py, so the same
reads as rung 7's sample), and copies those records, in file order, to stdout by seeking to their offsets in IDX
(from ladder_fqidx.py), and their names to NAMES. Only the sampled records are read."""
import sys, os, array
import numpy as np
fq, idx, n, seed, names = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), sys.argv[5]
a = array.array('Q')
with open(idx, 'rb') as f: a.frombytes(f.read())
if a[-1] != os.path.getsize(fq): sys.exit('%s does not index %s (size differs)' % (idx, fq))
pick = np.sort(np.random.default_rng(seed).choice(len(a) - 1, n, replace=False))
out = sys.stdout.buffer
with open(fq, 'rb', buffering=0) as f, open(names, 'wb') as g:
    for i in pick:
        f.seek(a[i]); r = f.read(a[i + 1] - a[i]); out.write(r)
        g.write(r[1:r.index(b'\n')].split(None, 1)[0] + b'\n')
