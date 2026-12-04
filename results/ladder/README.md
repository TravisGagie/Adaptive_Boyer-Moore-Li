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

## Rung 8 (request of 2026-12-04): rung 7 without the extra passes over the reads, untimed preparation

Rung 8 is rung 7 with two changes. The levels, L0 = 111 / 80 / 67 / 55, and the seed stay the same, and KeBaB is
unchanged.
- **Short reads are written as the search goes.** `patches/ropebwt3-short-out-on-top.patch` applies on top of the two
  patches above. It touches `search.c` only and adds `--short-out=FILE`, which needs `--pm-only`. A read that gets
  fewer than τ MEMs from its pseudo-MEMs is written to FILE, as FASTA in read order, instead of its MEM lines. Its
  sequence is turned back from ropebwt3's codes, as `--gap-seq` already does. Standard output then holds only the
  final lines, so `ladder_split.py` and `seqtk subseq` are gone.
  - The level at 21 runs KeBaB and ropebwt3 on that small file. Its whole-read fall-back from L = 1 stays inside
    ropebwt3, as in rungs 5 to 7, so it needs no file and no pass.
  - Rung 8 does not skip reads by name.
  - The binary is `~/research/deps/ropebwt3-top5/ropebwt3`, a worktree of b408339 with the three patches
    (`rung8_binaries.sha256`). The binary that rungs 5 to 7 were timed with is unchanged.
- **The sample is read without a pass.** `ladder_fqidx.py` writes a record index once per reads file: the byte offset
  of each FASTQ record, 4.7 MB for the 581,802 reads. It takes one pass, 20.1 s, and is not counted, like `whole.tsv`,
  the read list that rung 7's sampling also relied on.
  - `ladder_sample_idx.py` draws the record numbers uniformly without replacement, with the same numpy draw and seed as
    `ladder_sample.py`. It then reads only those records, by seeking. The sample is uniform over reads whatever their
    lengths, and it is byte-identical to rung 7's `seqtk` sample.
  - Untimed, it took 1.1 s, against 19.4 s for rung 7's `seqtk subseq`.
  - KeBaB's and ropebwt3's passes come after the sample, which sets L0, so they can't write the index within the same
    run.

**The driver:** `RUNGS=8 scripts/ladder.sh`, with `scripts/ladder_env8_2026-12-04.sh`. Every round, it compares rung 8's
outputs with rung 7's checksums from the check run: the sample's names and FASTA, L0, the final lines at L0, and the
output at 21.

**Checks** (`check8.log`, ropebwt3 on 12 threads): every step matched rung 7 byte for byte, and `check_ladder.py` is
EXACT at every τ. The reads reaching 21 are 55,443 / 55,721 / 54,988 / 56,627, and the reads searched whole from L = 1
are 2 / 162 / 1,257 / 4,412, the same as rung 7's.

### Rung 8, timed (2026-12-04 08:39 to 10:33)

The run was `RUNGS=8 MODE=time`, started 7 minutes after a restart with nothing else running. It used the ladder's
setup, with three rounds and the order of the τ reversed in round 2. Every output matched rung 7's checksums.
`rung8_time.log` is the log and `rung8_times.tsv` the times. `table8.md` is the output of `python3
scripts/ladder_table.py results/ladder/ladder_times.tsv results/ladder/rung8_times.tsv`. Seconds, medians of 3, shown as
total (scan + search + other):

| rung | τ = 1 | 5 | 10 | 20 | peak (GB) |
|---|---:|---:|---:|---:|---:|
| 7 (timed 2026-12-03/04) | 227 (103 + 83 + 41) | 438 (137 + 258 + 43) | 659 (159 + 455 + 45) | 1,074 (186 + 840 + 47) | 1.018-1.019 |
| 8 | 189 (104 + 84 + 1) | 398 (138 + 259 + 1) | 619 (162 + 456 + 1) | 1,029 (189 + 839 + 1) | 1.018-1.019 |

**Built once per reads file, not counted in the rungs** (timed once per round in the same run, each checked against
the file used):
- rung 8's record index, `ladder_fqidx.py`: 20.4 s (20.2 / 20.5 / 20.4), peak 0.033 GB;
- rung 7's read list `whole.tsv`, the driver's `awk`: 22.7 s (20.6 / 23.2 / 22.7), peak 0.004 GB. Rung 7's timed
  "sample" step only drew names from that list.

**What is left of "other":** about 1.0 s, the sample read by seeking (0.9-1.1 s) and choosing L0 (under 0.1 s).

## Rung 8 with a rejection sampler (request of 2026-12-04): no pass and no record index

`scripts/ladder_sample_rej.py` draws rung 8's sample without reading the whole file and without an index. Each try
picks a byte offset uniformly in the reads file, finds the 4-line FASTQ record that contains it, and accepts that
record with probability ℓ_min/ℓ, where ℓ is the record's length in bytes. It stops at 5,000 distinct records, with
the fixed seed 20261203. **The sample is uniform over reads:** a try lands in a record of ℓ bytes with probability
ℓ/N, for a file of N bytes, and then accepts it with probability ℓ_min/ℓ, so each try accepts any given record with
the same probability ℓ_min/N, whatever its length. ℓ_min must be at most the shortest record's length; we use
10,007 bytes (2 × 5,000 bp, 4 newlines, the `+` and a header of at least 2 bytes, `@` included), and the shortest record is
10,023 bytes.
- A try's record is read only as far as needed: once it is known to be longer than ℓ_min/u, for the try's uniform
  draw u, it would be rejected, so reading stops there. The sample is byte-identical to that of a version that
  reads every record whole.
- The record is found from the start of the line holding the offset, going back at most 3 lines, by its `@` header,
  its `+` line and quality line as long as its sequence line. Tested on every byte offset of a synthetic file whose
  quality lines start with `@`, and on 3,026 offsets in the real file.

**The sample** (`sample_rej.txt`, `scripts/check_sample_lengths.py`): 20,086 tries and 5,024 acceptances gave 5,000
distinct records.

| read length (bp) | 10% | 20% | 30% | 40% | 50% | 60% | 70% | 80% | 90% | mean |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| all 581,802 reads | 6,952 | 8,900 | 10,939 | 13,225 | 15,921 | 19,220 | 23,330 | 28,970 | 37,863 | 19,692 |
| the sample | 7,052 | 8,877 | 10,930 | 13,262 | 15,925 | 19,274 | 23,760 | 29,281 | 37,398 | 19,674 |

A length-biased sample would have mean 28,333 bp. The two-sample Kolmogorov–Smirnov test against all reads gives
D = 0.0112, p = 0.556 (rung 7's sample: D = 0.0144, p = 0.251).

**L0 changes at every τ:** 115 / 82 / 69 / 56, against rung 7's 111 / 80 / 67 / 55.

**Checks** (`check8r.log`, 2026-12-04 14:42 to 14:58, `RUNGS=8 SAMPLER=rej` with
`scripts/ladder_env8r_2026-12-04.sh`): `check_ladder.py` is EXACT at every τ. The reads reaching 21 are 61,387 /
59,991 / 60,136 / 59,866 and the reads searched whole from L = 1 are 2 / 162 / 1,257 / 4,412. The timed run compared
every round's outputs (the sample, L0, the final lines at L0 and the output at 21) with this run's checksums.

### Timed (2026-12-04 16:14 to 18:06)

`RUNGS=8 SAMPLER=rej MODE=time`, started 32 s after a restart with nothing else running, in the ladder's setup (one
thread pinned in the 11 GB cgroup, three rounds, τ order reversed in round 2). Every output matched the check.
`rung8r_time.log` is the log and `rung8r_times.tsv` the times; `table8r.md` is the output of `python3
scripts/ladder_table.py results/ladder/ladder_times.tsv results/ladder/rung8r_times.tsv`. Seconds, medians of 3,
shown as total (scan + search + other):

| rung | τ = 1 | 5 | 10 | 20 | peak (GB) |
|---|---:|---:|---:|---:|---:|
| 7 | 227 (103 + 83 + 41) | 438 (137 + 258 + 43) | 659 (159 + 455 + 45) | 1,074 (186 + 840 + 47) | 1.018-1.019 |
| 8, record index (not counted) | 189 (104 + 84 + 1) | 398 (138 + 259 + 1) | 619 (162 + 456 + 1) | 1,029 (189 + 839 + 1) | 1.018-1.019 |
| 8, rejection sampler | 197 (104 + 84 + 8.5) | 405 (135 + 260 + 8.5) | 622 (157 + 457 + 8.5) | 1,034 (186 + 841 + 8.5) | 1.019 |

- **"Other" is the sample, 8.5 s (8.5 / 5.8 / 9.5),** against 0.6 s untimed with the reads in the page cache. Right
  after a restart, each of the 20,086 tries is a cold random read, against 5,000 for the record index. Choosing L0 takes
  under 0.1 s.
- **The higher L0 changes the rest by little:** the scan at L0 is 2-6 s faster and the search at L0 about the same,
  while the 60,000 reads reaching 21, against 55,000, cost 1-3 s more at 21.
- **The three runs of each cell agree within 2.4% at τ = 1, 1.0% at τ = 5 and 0.5% at τ = 10 and 20.** Most of the
  spread is the sample's.
