#!/usr/bin/env python3
"""check_sample_lengths.py WHOLE.tsv NAMES: compares a sample's read lengths with all the reads' (2026-12-04):
deciles, means, and the two-sample Kolmogorov-Smirnov test (scipy). WHOLE.tsv is the read list (name, 0, length)."""
import sys
import numpy as np
from scipy import stats
allL = {}
for l in open(sys.argv[1]):
    x = l.split('\t'); allL[x[0]] = int(x[2])
pop = np.array(list(allL.values()))
smp = np.array([allL[l.strip()] for l in open(sys.argv[2])])
q = np.arange(0.1, 1.0, 0.1)
print('reads: all %d, sample %d (distinct %d)' % (len(pop), len(smp), len(set(open(sys.argv[2])))))
print('deciles (bp), all reads:', ' '.join('%d' % v for v in np.quantile(pop, q)))
print('deciles (bp), sample:   ', ' '.join('%d' % v for v in np.quantile(smp, q)))
print('mean (bp): all %.0f, sample %.0f; a length-biased sample would have mean %.0f' % (pop.mean(), smp.mean(), (pop.astype(float) ** 2).sum() / pop.sum()))
k = stats.ks_2samp(smp, pop)
print('Kolmogorov-Smirnov: D = %.4f, p = %.3f' % (k.statistic, k.pvalue))
