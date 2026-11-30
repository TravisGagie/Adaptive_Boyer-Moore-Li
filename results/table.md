| method | tau = 1 (s) | 5 | 10 | 20 | peak memory (GB, 10^9 bytes) |
|---|---:|---:|---:|---:|---:|
| forward-backward (mem --old-mem -l 40) | 28,909 | 28,909 | 28,909 | 28,909 | 1.0711 |
| BML (mem -l 40), 3 runs | 6,963 | 6,963 | 6,963 | 6,963 | 1.0711 |
| KeBaB + BML (scan + mem -l 40), 3 runs | 3,340 | 3,340 | 3,340 | 3,340 | 1.7094 |
| adaptive BML from L = 1, 3 runs | 1,685 | 3,014 | 4,011 | 5,493 | 0.9853 |
| adaptive BML from L = 40, 3 runs | 1,645 | 2,759 | 3,499 | 4,469 | 0.9914 |
| KeBaB + adaptive BML from L = 40 (binary scan + mem --pm-bin), 10 runs | 383 | 684 | 957 | 1,419 | 0.9914 |

The binary scan: 219.65 s (median of 10), peak 0.2744 GB.
Disk: ropebwt3 index 769,505,608 bytes = 0.7695 GB; KeBaB filter 268,435,496 bytes = 0.2684 GB; together 1.0379 GB.
