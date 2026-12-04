#!/usr/bin/env python3
"""ladder_fqidx.py READS.fq IDX: rung 8's record index (2026-12-04), made once per reads file, like the read list
whole.tsv that rung 7's sampling uses. Writes IDX: the byte offset of each FASTQ record's first line, then the file's
size, as little-endian uint64 (n + 1 values). The reads must be 4-line FASTQ (checked: '@' and '+' lines)."""
import sys, os, array
fq, out = sys.argv[1], sys.argv[2]
a = array.array('Q'); off = 0
with open(fq, 'rb', buffering=1 << 24) as f:
    while True:
        h = f.readline()
        if not h: break
        s = f.readline(); p = f.readline(); q = f.readline()
        if h[:1] != b'@' or p[:1] != b'+' or not q: sys.exit('record %d at byte %d is not 4-line FASTQ' % (len(a) + 1, off))
        a.append(off); off += len(h) + len(s) + len(p) + len(q)
assert off == os.path.getsize(fq)
a.append(off)
with open(out, 'wb') as g: a.tofile(g)
print('%d records, %d bytes' % (len(a) - 1, off), file=sys.stderr)
