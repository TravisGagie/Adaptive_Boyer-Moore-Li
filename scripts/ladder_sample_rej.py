#!/usr/bin/env python3
"""ladder_sample_rej.py READS.fq n seed LMIN NAMES: rung 8's sample without a pass and without an index (request of
2026-12-04). Repeats: pick a byte offset uniformly in READS.fq (numpy, fixed seed); find the 4-line FASTQ record that
contains it; accept the record with probability LMIN / l, where l is the record's length in bytes (all four lines);
until n distinct records are accepted (a record accepted twice counts once). Landing in a record has probability
l / (file size), so each try accepts a given record with probability LMIN / (file size), the same for every record:
the sample is uniform over reads. A record longer than LMIN / u (u the try's
uniform draw) would be rejected, so the search stops reading once it is sure the record is that long. LMIN must be at most the shortest record's length in bytes.
Writes the records in file order to stdout and their names to NAMES; prints the tries and acceptances to stderr.

Finding the record: from the start of the line containing the offset, go back line by line (at most 3 lines); the
record starts at the first line H such that H starts with '@', the line after next starts with '+', and the line after
that has the same length as the line after H. A quality line that starts with '@' can't pass, because two lines
below it is a sequence line, not a '+' line. The record's four lines are checked as above whichever line was hit."""
import sys, os
import numpy as np
fq, n, seed, lmin, names = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]), sys.argv[5]
size = os.path.getsize(fq)
rng = np.random.default_rng(seed)
f = open(fq, 'rb', buffering=0)

def window(a, b):
    a, b = max(0, a), min(size, b)
    f.seek(a); return a, f.read(b - a)

class More(Exception): pass

def record(o, cap):
    """(start, bytes) of the FASTQ record containing byte o, or None if that record is not within cap bytes of o on
    both sides, in which case it is at least cap bytes long."""
    back = fwd = min(1 << 13, cap)
    while True:
        a, buf = window(o - back, o + fwd); i = o - a
        try:
            j = i                    # try the start of the line containing o, then of up to 3 lines before it
            for _ in range(4):
                k = buf.rfind(b'\n', 0, j)
                if k < 0 and a > 0: raise More
                st = k + 1; j = k
                if buf[st:st + 1] == b'@':      # a header must start with '@', and its line after next with '+'
                    ends, p = [], st
                    for n_l in range(4):
                        if n_l == 2 and p < len(buf) and buf[p:p + 1] != b'+': break
                        e = buf.find(b'\n', p)
                        if e < 0:
                            if a + len(buf) < size: raise More
                            break
                        ends.append(e); p = e + 1
                    if len(ends) == 4:
                        sq, pl, ql = buf[ends[0] + 1:ends[1]], buf[ends[1] + 1:ends[2]], buf[ends[2] + 1:ends[3]]
                        if pl[:1] == b'+' and len(ql) == len(sq) and ends[3] >= i:
                            return a + st, buf[st:ends[3] + 1]
                if k < 0: break
            sys.exit('no FASTQ record contains byte %d' % o)
        except More:
            if back >= cap: return None
            back = fwd = min(2 * back, cap)

got, tries, acc = {}, 0, 0
while len(got) < n:
    o = int(rng.integers(size)); u = rng.random(); tries += 1
    # accept iff u * l < LMIN, i.e. l < LMIN / u: a longer record is rejected without reading all of it
    x = record(o, int(lmin / u) + 1 if u > 0 else size)
    if x is None: continue
    st, r = x
    if len(r) < lmin: sys.exit('record at %d has %d bytes, fewer than LMIN = %d' % (st, len(r), lmin))
    if u * len(r) < lmin: got[st] = r; acc += 1
out = sys.stdout.buffer
with open(names, 'wb') as g:
    for st in sorted(got):
        r = got[st]; out.write(r); g.write(r[1:r.index(b'\n')].split(None, 1)[0] + b'\n')
print('tries %d, acceptances %d, distinct records %d (LMIN %d, file %d bytes, seed %d)' % (tries, acc, len(got), lmin, size, seed), file=sys.stderr)
