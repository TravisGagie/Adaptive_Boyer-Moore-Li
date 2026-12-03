# Choosing L0 from a sample of the reads (2026-12-03), untimed

This answers the request of 3 December. Everything comes from the whole-read `-l 1` reference (`c1.top30.zst`, each
read's 30 longest MEMs with ties) and the read lengths. `scripts/l0_sample.py` writes all the tables to
`l0_sample.md`; the random samples use the fixed seed 20261203. Nothing was timed or pushed.

**How a sample gives L0.** A read needs no fallback at L0 exactly when its τ-th longest MEM v has length at least L0.
For a level q, the L0 is the largest x such that at least a fraction q of the reads have v ≥ x. A sample gives
the same quantity computed on the sample. "Works for" is the share of all 581,802 reads with v ≥ that estimate.

**KeBaB's lower limit.** KeBaB needs L0 > k = 20, so any L0 below 21 means 21 in practice. Several 99.9% values
fall below it: 20 at τ = 10, and 19 at τ = 20.

## 1. The full distribution: the L0 that works for a fraction q of the reads

| τ | 50% | 75% | 90% | 95% | 99% | 99.9% |
|---:|---:|---:|---:|---:|---:|---:|
| 1 | 197 | 153 | 112 | 87 | 37 | 25 |
| 5 | 137 | 108 | 81 | 62 | 27 | 21 |
| 10 | 115 | 90 | 68 | 52 | 23 | 20 |
| 20 | 92 | 73 | 55 | 43 | 21 | 19 |

These agree with item 2 of the skip-ahead request. For example, at τ = 20, 87.2% of reads pass at L0 = 60 and 95.8% at
40.

## 2. Random samples and 3. the first reads of the file

Both are in full in `l0_sample.md`. The table below summarizes τ = 20 and τ = 1: the median of 1,000 estimates
[5th, 95th percentile], then the share of all reads that the estimate works for, also as a median [5th, 95th].

| τ | q | true | n = 100 | n = 1,000 | n = 5,000 | first 1,000 | first 20,000 |
|---:|---:|---:|---|---|---|---|---|
| 1 | 90% | 112 | 115 [95, 132]; 89.5% [84.1, 93.8] | 113 [106, 118]; 90.0% [88.6, 91.7] | 112 [110, 115]; 90.2% [89.5, 90.7] | 132; 84.1% | 119; 88.3% |
| 1 | 99% | 37 | 48 [30, 85]; 98.4% [95.3, 99.6] | 39 [32, 50]; 98.9% [98.3, 99.5] | 38 [35, 41]; 99.0% [98.8, 99.2] | 34; 99.3% | 41; 98.8% |
| 20 | 90% | 55 | 56 [47, 65]; 89.7% [83.2, 93.8] | 55 [52, 58]; 90.3% [88.5, 91.8] | 55 [54, 56]; 90.3% [89.7, 90.8] | 63; 84.9% | 58; 88.5% |
| 20 | 99% | 21 | 25 [20, 42]; 98.3% [95.4, 99.8] | 21 [20, 24]; 99.2% [98.5, 99.8] | 21 [21, 22]; 99.2% [98.9, 99.2] | 22; 98.9% | 22; 98.9% |

## 4. Read length as a predictor

| τ | Spearman (read length, τ-th longest MEM) |
|---:|---:|
| 1 | 0.290 |
| 5 | 0.443 |
| 10 | 0.518 |
| 20 | 0.604 |

**Base quality can't be used.** Every base in the FASTQ has quality `I` (Phred 40), so per-read mean quality is 40.00
for every read and its correlation is undefined. The file carries no quality information.

By read-length decile, the 10th / 50th / 90th percentile of the τ-th longest MEM:

| decile | read length | τ = 1 | τ = 5 | τ = 10 | τ = 20 |
|---:|---|---|---|---|---|
| 1 | 5,000–6,952 | 94 / 163 / 245 | 65 / 108 / 144 | 53 / 87 / 112 | 42 / 66 / 83 |
| 2 | 6,952–8,900 | 101 / 173 / 255 | 71 / 117 / 155 | 59 / 96 / 123 | 47 / 75 / 94 |
| 3 | 8,900–10,939 | 106 / 181 / 265 | 76 / 125 / 164 | 64 / 103 / 132 | 52 / 82 / 102 |
| 4 | 10,939–13,225 | 111 / 188 / 274 | 80 / 131 / 172 | 67 / 109 / 140 | 55 / 88 / 110 |
| 5 | 13,225–15,921 | 113 / 194 / 282 | 82 / 137 / 180 | 70 / 115 / 147 | 58 / 94 / 118 |
| 6 | 15,921–19,220 | 118 / 201 / 289 | 86 / 143 / 187 | 74 / 121 / 155 | 62 / 100 / 125 |
| 7 | 19,220–23,330 | 121 / 207 / 297 | 89 / 149 / 195 | 77 / 127 / 163 | 65 / 105 / 133 |
| 8 | 23,330–28,970 | 124 / 214 / 305 | 93 / 156 / 204 | 80 / 133 / 171 | 68 / 112 / 141 |
| 9 | 28,970–37,863 | 130 / 223 / 316 | 98 / 164 / 214 | 85 / 141 / 181 | 73 / 119 / 151 |
| 10 | 37,863–183,732 | 138 / 234 / 331 | 104 / 175 / 229 | 91 / 152 / 196 | 79 / 130 / 166 |

Each decile holds about 58,180 reads. The shortest read is 5,000 bases long.

## Summary

**How many sampled reads suffice.**
- **For the 90% level, about 1,000 random reads.** The estimate's 5th–95th percentile range then covers 88.5–91.8% of
  all reads at every τ. 100 reads is too few: the true share ranges from 83% to 94%.
- **For the 99% level, about 5,000 reads.** The share then stays within 98.8–99.3%. With 1,000 reads it can fall to
  98.3–98.5%.
- **At 99.9%**, the estimate quickly reaches KeBaB's floor of 21 for τ ≥ 5, so a sample adds little there.

**File order matters.** The first reads of the file are not a random sample. They have longer MEMs, so their 90%
estimate is too high:
- the first 1,000 or 5,000 reads give an L0 that works for only 84–85% of all reads, against 90% from a random
  sample of the same size;
- even the first 20,000 give 88.2–88.5%.

The 99% level is less affected (98.8–99.3%). A sample should therefore be drawn at random, or from spread-out
positions in the file, not from its head.

**Read length helps, but only modestly.** The correlation is 0.29 at τ = 1 and rises to 0.60 at τ = 20:
- **Between deciles, it would matter.** The 10th percentile of the 20th-longest MEM rises from 42 in the shortest
  decile to 79 in the longest. So a per-read L0 based on length would give long reads a higher start than one
  global L0 (55 for 90% at τ = 20).
- **Within a decile, the spread is larger than the trend.** The 10th-to-90th percentile range in each decile is
  about 40–90 at τ = 20 and about 150–190 at τ = 1, while the medians move by only 64 and 71 across all ten deciles.
- **So a length-based rule shifts L0 by a few tens per read**, without making the per-read outcome much more
  predictable. Whether that saves time depends on how ropebwt3's time varies with L0, which only a timed run would
  show.
