# The ladder (revised request of 2026-12-03): untimed preparation

Each rung keeps the earlier ideas and adds one. KeBaB is used exactly as released: cd2fdf3 (1.1.0), FASTA output
sorted with `-s`, no patch of ours. Our ideas live only in ropebwt3. From rung 6 on, the problem is the τ longest MEMs
of length at least 21, and a read with fewer is flagged; no rung searches a read whole. The driver is
`scripts/ladder.sh` (`MODE=check`, then `MODE=time` after a restart). Nothing is pushed, and the repository's README
is unchanged.

## Our ropebwt3 reads the released KeBaB's output

`patches/ropebwt3-ladder-on-top.patch` applies on top of `ropebwt3-top.patch`. It touches `search.c` only, with 30
lines added and 8 changed, comments and help text included. It does two things:
- **It reads KeBaB's FASTA output as the `--pm` file.** If the file starts with `>`, each header `>NAME:START-END` is
  one pseudo-MEM, and the sequence lines are skipped. The sequence is taken from the reads file, as with the other
  `--pm` formats.
  - KeBaB's FASTA headers are **1-based with both ends included**, unlike its binary endpoints (0-based, end
    exclusive). For example, `>SRR11071395.2:22521-22793` holds 273 bases, which are the binary record (22520, 22793).
- **It adds `--no-raise`** (rung 4′). The threshold stays at `-l` during the search, but the search still stops
  before a pseudo-MEM shorter than 1 + the τ-th longest MEM found. That is the same stop as with raising, so only
  the idea changes between rungs 4′ and 5.

The binary is `~/research/deps/ropebwt3-top4/ropebwt3`. Its source tree is a worktree of ropebwt3 b408339 (r285)
with both patches. The build flags are unchanged. With `--pm` and `--pm-bin`, its output is byte-identical to the old
binary's on the first 2,000 reads.

## How the two patches treat ties at the τ-th length

- **The authors' `mem -T`** keeps every MEM at least as long as the τ-th longest, so a read can get more than τ.
  `check_topT.py` compares their output with the exact set of spans.
- **Ours** keeps exactly τ. Among MEMs tying the τ-th length, it keeps the first found. `check_ladder.py` compares
  sorted lengths, checks that each MEM is a MEM of the reference and that none appears twice, and counts the reads
  with fewer than τ.

## The check run on the positive reads (`check_positive.log`, `check_positive.sha256`)

Each step ran once, untimed, with ropebwt3 on 12 threads and KeBaB on one. Every check passed:

- **Rungs 2 and 3:** the released KeBaB's ordinary and skip-ahead FASTA at L = 40 are byte-identical to each other
  and to rung 2's earlier FASTA (KeBaB 4bed76f). Unmodified BML on it gives exactly rung 2's earlier output
  (`results/retime/chk.KB`). So the MEMs equal BML's with L = 40, and rungs 2 and 3 search the same bytes.
- **Rung 4** (their `-T`) is EXACT at τ = 1, 5, 10, 20.
- **Rungs 4′ and 5** are byte-identical to each other at every τ, and EXACT: τ longest among the MEMs of length ≥ 40.
- **Rungs 6 and 7** are EXACT: τ longest among the MEMs of length ≥ 21. A read is flagged exactly when the reference
  has fewer than τ such MEMs.
- **The side note** (rung 7, then the flagged reads searched whole from L = 1) is EXACT at τ = 1 and 20 for every
  read.

| τ | short at 40 (rungs 4, 5) | rung 7's L0 | short at L0 (rung 7) | flagged at 21 (rungs 6, 7) |
|---:|---:|---:|---:|---:|
| 1 | 6,585 | 111 | 55,443 | 2 |
| 5 | 12,385 | 80 | 55,721 | 162 |
| 10 | 16,518 | 67 | 54,988 | 1,257 |
| 20 | 24,168 | 55 | 56,627 | 4,412 |

Rung 7's L0 from 5,000 sampled reads (seed 20261203) is within 1 of the full distribution's 90% level (112 / 81 / 68
/ 55). Part 2 shows that the skip-ahead scan is faster at those levels than at 40 (88 s at 100, 150 s at 60, against
206 s at 40), so rung 7 is worth timing.

## Settings that differ from the request

- **Rungs 2 and 3 share one search.** Their FASTA files are byte-identical, so each round runs BML once on the
  skip-ahead file, and its time counts for both. Each rung has its own scan.
- **Rung 7 runs every read through the main pipeline,** the 5,000 sampled reads included. That is less than 1% more
  work, and it avoids writing a 23 GB copy of the reads without the sample.
- **The tier at 21** uses the ordinary scan, which Part 2 found faster at 21 (231 s against 485 s).
