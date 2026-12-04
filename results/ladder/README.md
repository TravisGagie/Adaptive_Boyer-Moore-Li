# The short ladder (final request of 2026-12-03): untimed preparation

Each rung keeps the earlier ideas and adds one: rungs 3 to 7 at L = 40, with τ = 1, 5, 10, 20 from rung 4 on.
**KeBaB** is the released cd2fdf3 (1.1.0), unchanged, writing FASTA sorted with `-s`. Our ideas live only in ropebwt3,
which now reads that FASTA, so the binary-endpoints KeBaB is not used. Rungs 5 to 7 give the exact τ longest MEMs of
every read, with the whole-read fall-back from L = 1.

**The driver** is `scripts/ladder.sh`: `MODE=check` first, then `MODE=time` after a restart. Its settings are in
`scripts/ladder_env_2026-12-03.sh`. Nothing is pushed, and the repository's README is unchanged.

## Our ropebwt3 reads the released KeBaB's output

`patches/ropebwt3-ladder-on-top.patch` applies on top of `ropebwt3-top.patch`. It touches `search.c` only, with 30
lines added and 8 changed, comments and help text included. It does two things:
- **It reads KeBaB's FASTA output as the `--pm` file.** If the file starts with `>`, each header `>NAME:START-END` is
  one pseudo-MEM, and the sequence lines are skipped. The sequence is taken from the reads file, as with the other
  `--pm` formats.
  - KeBaB's FASTA headers are **1-based with both ends included**, unlike its binary endpoints (0-based, end
    exclusive). For example, `>SRR11071395.2:22521-22793` holds 273 bases, which are the binary record (22520, 22793).
- **It adds `--no-raise`,** made for the second request's rung 4′ and unused in the final ladder. The threshold
  stays at `-l` during the search, but the search still stops before a pseudo-MEM shorter than 1 + the τ-th longest
  MEM found.

The binary is `~/research/deps/ropebwt3-top4/ropebwt3`. Its source tree is a worktree of ropebwt3 b408339 (r285)
with both patches. The build flags are unchanged. With `--pm` and `--pm-bin`, its output is byte-identical to the old
binary's on the first 2,000 reads.

## How the two patches treat ties at the τ-th length

- **The authors' `mem -T`** keeps every MEM at least as long as the τ-th longest, so a read can get more than τ.
  `check_topT.py` compares their output with the exact set of spans.
- **Ours** keeps exactly τ. Among MEMs tying the τ-th length, it keeps the first found. `check_ladder.py` compares
  sorted lengths, checks that each MEM is a MEM of the reference and that none appears twice, and counts the reads
  with fewer than τ.

## The check run (`check.log`, `check.sha256`)

Each step ran once, untimed, with ropebwt3 on 12 threads and KeBaB on one. Every check passed:
- **Rung 3:** the released KeBaB's skip-ahead FASTA at L = 40 is byte-identical to rung 2's FASTA. Unmodified BML on
  it gives exactly rung 2's output (`results/retime/chk.KB`), so the MEMs equal BML's with L = 40.
- **Rung 4** (their `-T`, skip-ahead scan) is EXACT at every τ, ties included: the exact set of MEMs at least as long
  as the τ-th longest of length ≥ 40.
- **Rung 5** (our patch on the released KeBaB's FASTA) is byte-identical to the checked output from the binary
  endpoints (`chk.KA.τ`, EXACT by `check_top.py`).
- **Rungs 6 and 7** are EXACT: every read's sorted lengths equal the `-l 1` reference's τ longest.

Reads reaching each level:

| τ | rung 6: at 40 | at 21 | whole from L = 1 | rung 7's L0 | rung 7: at L0 | at 21 | whole from L = 1 |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 581,802 | 6,585 | 2 | 111 | 581,802 | 55,443 | 2 |
| 5 | 581,802 | 12,385 | 162 | 80 | 581,802 | 55,721 | 162 |
| 10 | 581,802 | 16,518 | 1,257 | 67 | 581,802 | 54,988 | 1,257 |
| 20 | 581,802 | 24,168 | 4,412 | 55 | 581,802 | 56,627 | 4,412 |

**Rung 7's L0** comes from 5,000 sampled reads (seed 20261203) and is within 1 of the full distribution's 90% level
(112 / 81 / 68 / 55). Part 2 shows the skip-ahead scan is faster at those levels than at 40: 88 s at 100 and 150 s at
60, against 206 s at 40.

## Settings to note

- **Rung 7 runs every read through the main pipeline,** the 5,000 sampled reads included. That is less than 1% more
  work, and it avoids writing a 23 GB copy of the reads without the sample. The sample's own run through rung 6's
  pipeline is timed too.
- **The tier at 21** uses the ordinary scan, which Part 2 found faster at 21 (231 s against 485 s).
- **Rung 6's level at 40 and rung 7's level at L0** run our patch with `--pm-only`. The split between levels is
  `ladder_split.py` plus `seqtk subseq` on the 23 GB of reads, timed.

## The timed run (2026-12-03 21:35 to 2026-12-04 07:10)

`MODE=time` of `scripts/ladder.sh`, started 55 s after a restart with nothing else running: one thread pinned to one
CPU in the 11 GB cgroup, three rounds with the order of the rungs alternating, every output compared with the check
run's checksums before its time was kept (all matched). `time.log` is the driver's log, `ladder_times.tsv` the times
of every step, and `table.md` the output of `python3 scripts/ladder_table.py`.

Seconds, medians of 3. Each total is the median of the three runs' totals; the parts are medians too, so they need not
add up exactly. Scan is KeBaB, search is ropebwt3, and other is sampling, `ladder_split.py`, `seqtk subseq` (about
20 s a pass over the 23 GB of reads) and choosing L0. Rungs 4 to 6 count the round's skip-ahead scan at 40; rung 7
counts its sample's steps at every τ. Peaks are the largest over a rung's steps and runs, in GB (10^9 bytes).

| rung | τ = 1 | 5 | 10 | 20 | peak (GB) |
|---|---:|---:|---:|---:|---:|
| 3: skip-ahead scan, BML at 40 (all MEMs) | 3,305 (210 + 3,095) | | | | 1.671 |
| 4: their `mem -T τ -l 40` | 299 (210 + 89) | 470 (210 + 259) | 641 (210 + 430) | 926 (210 + 715) | 1.672-1.690 |
| 5: adaptive BML from 40, whole read from 1 | 380 (210 + 170) | 681 (210 + 471) | 952 (210 + 742) | 1,410 (210 + 1,200) | 0.992-0.999 |
| 6: 40, then 21, then whole | 319 (213 + 86 + 20) | 494 (215 + 257 + 21) | 691 (217 + 448 + 24) | 1,069 (219 + 820 + 28) | 0.992-1.011 |
| 7: sampled L0, then 21, then whole | 227 (103 + 83 + 41) | 438 (137 + 258 + 43) | 659 (159 + 455 + 45) | 1,074 (186 + 840 + 47) | 1.018-1.019 |

Rung 4 is not exact: 6,585 / 12,385 / 16,518 / 24,168 reads get fewer than τ MEMs. Rungs 5 to 7 are exact. The three
runs of every cell agree within 2.1% (`table.md`).
