#!/usr/bin/env python3
# table_abml.py results/run_abml/run_abml.log: run_abml.sh's table (2026-11-17/18) (one thread, wall seconds, peak MB).
# E = scan (with the conversion running beside it in the pipe) + ropebwt3 --top --pm; t = 10 is the median of
# three rounds (scan and each method separately), the other t one round. B = scan to disk + mem -l 40, once.
import re, sys, statistics
W, P = {}, {}
for l in open(sys.argv[1]):
    m = re.match(r'(\S+(?: \S+)*?) run (\d): ([\d.]+) s wall, [\d.]+ s user, peak (\d+) KB', l)
    if m: W.setdefault(m[1], []).append(float(m[3])); P.setdefault(m[1], []).append(int(m[4]) / 1024)
    m = re.match(r'(B scan|B mem -l 40): ([\d.]+) s wall, [\d.]+ s user, peak (\d+) KB', l)
    if m: W[m[1]] = [float(m[2])]; P[m[1]] = [int(m[3]) / 1024]
med = lambda k: statistics.median(W[k])
print('t\tB_wall\tB_peak_MB\tD1_wall\tD1_peak_MB\tD2_wall\tD2_peak_MB\tE_scan\tE_conv_wall\tE_rb3\tE_total\tE_peak_MB\tD2/E\tD1/E\trounds')
B = W['B scan'][0] + W['B mem -l 40'][0]; BP = max(P['B scan'][0], P['B mem -l 40'][0])
for t in (1, 5, 10, 20, 30):
    r = 3 if t == 10 else 1
    scan = med('E scan') if t == 10 else W['E scan'][0]
    conv = med('E conversion') if t == 10 else W['E conversion'][0]
    e = med('E.%d' % t); E = scan + e; d1 = med('D1.%d' % t); d2 = med('D2.%d' % t)
    print('%d\t%.0f\t%.0f\t%.0f\t%.0f\t%.0f\t%.0f\t%.0f\t%.0f\t%.0f\t%.0f\t%.0f\t%.2f\t%.2f\t%d' % (t, B, BP, d1, max(P['D1.%d' % t]),
        d2, max(P['D2.%d' % t]), scan, conv, e, E, max(P['E.%d' % t] + P['E scan']), d2 / E, d1 / E, r))
