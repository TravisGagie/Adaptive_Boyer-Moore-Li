| method | tau = 1 | 5 | 10 | 20 | peak (MB) |
|---|---:|---:|---:|---:|---:|
| forward-backward (mem --old-mem -l 40) | 28,909 | 28,909 | 28,909 | 28,909 | 1,021 |
| BML (mem -l 40) | 6,953 | 6,953 | 6,953 | 6,953 | 1,021 |
| KeBaB + BML (scan + mem -l 40) | 3,340 | 3,340 | 3,340 | 3,340 | 1,594 |
| adaptive BML from L = 1 | 1,687 | 3,021 | 4,017 | 5,489 | 940 |
| adaptive BML from L = 40 | 1,647 | 2,760 | 3,495 | 4,477 | 945 |
| KeBaB + adaptive BML from L = 40 (binary scan + mem --pm-bin) | 382 | 684 | 956 | 1,416 | 945 |

The binary scan: 218.45 s (median of 3), peak 262 MB.
