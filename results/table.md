| method | tau = 1 (s) | 5 | 10 | 20 | peak memory (GB, 10^9 bytes) |
|---|---:|---:|---:|---:|---:|
| forward-backward (mem --old-mem -l 40) | 28,909 | 28,909 | 28,909 | 28,909 | 1.0711 |
| BML (mem -l 40) | 6,953 | 6,953 | 6,953 | 6,953 | 1.0710 |
| KeBaB + BML (scan + mem -l 40) | 3,340 | 3,340 | 3,340 | 3,340 | 1.6713 |
| adaptive BML from L = 1 | 1,687 | 3,021 | 4,017 | 5,489 | 0.9852 |
| adaptive BML from L = 40 | 1,647 | 2,760 | 3,495 | 4,477 | 0.9913 |
| KeBaB + adaptive BML from L = 40 (binary scan + mem --pm-bin) | 382 | 684 | 956 | 1,416 | 0.9914 |

The binary scan: 218.45 s (median of 3), peak 0.2743 GB.
Disk: ropebwt3 index 769,505,608 bytes = 0.7695 GB; KeBaB filter 268,435,496 bytes = 0.2684 GB; together 1.0379 GB.
