#!/usr/bin/env python3
# check_top.py run.mem ref.top30 reads.fq t: checks ropebwt3 mem --top=t output (name, start, end, count; 0-based,
# end exclusive; read coordinates) read by read against the whole-read -l 1 reference (each read's 30 longest MEMs
# with ties, topk_filter): at most t MEMs per read, no MEM twice, each a MEM of the reference, and their sorted
# lengths equal the reference's t longest (all of them if it has fewer than t). Ties at the t-th place are
# arbitrary, so spans are not compared beyond that. t <= 30. Both files in read order; .zst read through zstdcat.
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
def groups(f):
    cur, sp = None, []
    for line in open_any(f):
        x = line.split('\t')
        if len(x) < 3: continue
        if x[0] != cur:
            if cur is not None: yield cur, sp
            cur, sp = x[0], []
        sp.append((int(x[1]), int(x[2])))
    if cur is not None: yield cur, sp
class cursor:
    def __init__(self, g): self.g = g; self.nxt = next(g, None)
    def take(self, name):
        if self.nxt is not None and self.nxt[0] == name:
            v = self.nxt[1]; self.nxt = next(self.g, None); return v
        return []
run, ref, fq, t = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
assert t <= 30
R, F = cursor(groups(run)), cursor(groups(ref))
n = too_many = dup = not_mem = wrong_len = 0; nmem = 0; first = []
with open(fq) as Q:
    for i, line in enumerate(Q):
        if i % 4: continue
        name = line[1:].split()[0]; n += 1
        got, exp = R.take(name), F.take(name)
        nmem += len(got)
        refset = set(exp)
        want = sorted((e - s for s, e in exp), reverse=True)[:t]
        bad = []
        if len(got) > t: too_many += 1; bad.append('more than t')
        if len(set(got)) != len(got): dup += 1; bad.append('duplicate')
        if not set(got) <= refset: not_mem += 1; bad.append('not a reference MEM')
        if sorted((e - s for s, e in got), reverse=True) != want: wrong_len += 1; bad.append('lengths')
        if bad and len(first) < 10: first.append('%s: %s' % (name, ', '.join(bad)))
if R.nxt is not None or F.nxt is not None: sys.exit('inputs not in read order (left: %s / %s)' % (
    R.nxt and R.nxt[0], F.nxt and F.nxt[0]))
for x in first: print('  ' + x)
print(inputs_ok())
print('%s t = %d: reads %d, MEMs %d; more than t %d, duplicates %d, not reference MEMs %d, wrong lengths %d -> %s' % (
    run, t, n, nmem, too_many, dup, not_mem, wrong_len,
    'EXACT' if too_many + dup + not_mem + wrong_len == 0 else 'FAILED'))
