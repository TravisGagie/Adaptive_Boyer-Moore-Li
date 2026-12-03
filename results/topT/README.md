# The KeBaB authors' `mem -T` as a row (2026-12-02/03)

This is the addendum to the skip-ahead request. It sets the pipeline that KeBaB 1.1.0 ships, KeBaB with BML and early
stopping, against ours, KeBaB with Adaptive BML. This folder holds the untimed part (builds, checks and counters) and
the times, from a session started after a restart (`scripts/topT_row.sh`). Nothing is pushed, and the
repository's README is unchanged.

## Their pipeline, as released

- **The scan:** unpatched KeBaB cd2fdf3 (`~/research/deps/kebab-cd2fdf3.bin`), FASTA output, default scan mode
  (`prefetch`):
  `kebab scan -i zymo.kbb -o fragL.fa -l L -s -t 1 all.fq`. KeBaB's README says to use `-s` and not `-r` for early
  stopping, and their ropebwt3 patch rejects pseudo-MEMs that are not longest first.
- **The search:** `ropebwt3 mem -T τ -l L zymo.fmd fragL.fa`, using ropebwt3 with KeBaB's `ropebwt3_kebab.patch`.

**Which ropebwt3:**
- **Their patch is not against the commit ours uses.** Ours is r285 (b408339); theirs fails there (2 of 13 hunks).
- **The patch's base** is `search.c` blob 50d9f78. That is the file in ropebwt3 from r246 (d675136, October 2024) to
  dd8d285 (July 2025), whose version string is 3.9-r260.
- **I built it unported**, on dd8d285, the newest commit it applies to cleanly
  (`~/research/deps/ropebwt3-r260-kebabT.bin`, worktree `~/research/deps/ropebwt3-kebab`). The compiler flags are the
  same as ours.
- So their row runs on ropebwt3 r260 and ours on r285. Between them, `search.c` gained the `sw` changes of
  r269–r285. The `mem` algorithm (`rb3_fmd_smem_TG`) is the same function in both.

## Checks: their output is exact (`checks.txt`, from `scripts/check_topT.py`)

**The two tools treat ties differently:**
- **Theirs** keeps every MEM at least as long as the τ-th longest, so a read can get more than τ MEMs.
- **Ours** keeps exactly τ MEMs (the heap stops taking MEMs that tie the τ-th length), and breaks ties at the τ-th
  length arbitrarily. `check_top.py` therefore compares only the sorted lengths.
- **This check is stricter than the one for ours.** For each read, let M be the reference's MEMs of length at least L
  (`c1.top30.zst`, which keeps ties, so M is complete when τ ≤ 20).
  - If |M| ≥ τ, their output must be exactly the MEMs of M at least as long as the τ-th longest of M. That is
    compared as a set of spans, not just lengths.
  - If |M| < τ, it must be M itself.

**Results:** all eight runs (L = 21 and 40, τ = 1, 5, 10, 20) are EXACT. The reads whose output has fewer than τ MEMs
are exactly 581,802 minus item 2's count:

| L | τ = 1 | τ = 5 | τ = 10 | τ = 20 |
|---:|---:|---:|---:|---:|
| 21 | 2 | 162 | 1,257 | 4,412 |
| 40 | 6,585 | 12,385 | 16,518 | 24,168 |

Their outputs have extra MEMs beyond τ from ties:
- 11,819 / 62,670 / 125,001 / 242,417 at L = 21;
- 10,736 / 53,496 / 104,721 / 205,404 at L = 40.

The check runs used 12 threads and no cgroup pinning (`check_runs.sh`, `check_runs.log`). The checksums of their
outputs and of the FASTA files are in `their_outputs.sha256` and `frag.sha256`.

## Counters (`counters21.txt`, `counters40.txt`, from `scripts/stop_counters.py`)

Neither tool's timed binary counts these, apart from their "pseudo-MEMs searched / skipped" line (`their_counters.txt`).
Both stopping rules are deterministic, so `stop_counters.py` recomputes them from the reference and the sorted
pseudo-MEMs:
- **Theirs:** stop when τ MEMs are kept and the τ-th longest is longer than the next pseudo-MEM.
- **Ours:** stop at the first pseudo-MEM shorter than the threshold, which is the τ-th longest + 1 once τ are held.

**The recomputation is exact for theirs:** at both L and all four τ, it gives their binary's own "searched" count to
the pseudo-MEM. Its "uncertain" column flags reads where MEMs missing from the 30-long reference list could in
principle have mattered. It is far too cautious, as that agreement shows, and can be ignored. Ours uses the same
mapping of MEMs to pseudo-MEMs, but nothing checks it independently.

| L | τ | theirs: pseudo-MEMs searched | bp | ours: pseudo-MEMs searched | bp | ours: whole-read fallbacks (bp) | ours: final threshold, mean / median |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 40 | 1 | 625,331 | 126,459,857 | 610,864 | 124,236,779 | 6,585 (118,511,341) | 201.08 / 198 |
| 40 | 5 | 3,028,889 | 494,957,808 | 2,957,282 | 486,256,390 | 12,385 (213,893,659) | 138.03 / 138 |
| 40 | 10 | 5,965,100 | 860,148,107 | 5,825,767 | 845,460,110 | 16,518 (275,236,891) | 115.85 / 116 |
| 40 | 20 | 11,714,892 | 1,459,206,540 | 11,445,735 | 1,435,364,637 | 24,168 (376,688,260) | 94.70 / 93 |
| 21 | 1 | 637,384 | 126,803,199 | 619,176 | 124,485,801 | 2 (14,597) | 201.08 / 198 |
| 21 | 5 | 3,263,810 | 500,462,350 | 3,074,828 | 489,217,984 | 162 (1,258,868) | 138.03 / 138 |
| 21 | 10 | 6,778,147 | 878,498,810 | 6,294,817 | 856,431,921 | 1,257 (11,661,744) | 115.85 / 116 |
| 21 | 20 | 13,605,498 | 1,501,931,926 | 12,848,744 | 1,467,555,999 | 4,412 (53,455,911) | 94.70 / 93 |

What the table shows:
- **Both stop after almost the same pseudo-MEMs.** Ours searches 2–7% fewer, because it needs no ties and so stops
  one pseudo-MEM sooner when the next one equals the τ-th length.
- **Their threshold stays at L for every pseudo-MEM.** Ours ends at the τ-th longest length + 1, a mean of 95–201.
  That value is the same at both L, because it doesn't depend on where the search started.
- **So the difference in time comes from inside each pseudo-MEM.** Ours skips with a raised threshold where theirs
  searches at L. There are also our whole-read fallbacks, which theirs doesn't have (up to 377 Mbp at L = 40,
  τ = 20), and the file format: FASTA with the sequence against binary endpoints.

## Times (2026-12-03, `topT_times.tsv`, `topT_row.log`)

The run went from 10:49 to 17:53, after Part 2, on a machine restarted at 08:44 with no browser and no other work.
Each run used one thread pinned to CPU 2 in the 11 GB cgroup, over three rounds, with the order of theirs and ours
alternating by round. Every timed output matched its check: their FASTA files and search outputs byte for byte (no
recheck was needed), and ours byte for byte. A total is one round's scan plus its search. The table gives the median
of the three totals in seconds, then the medians of the scan and the search, and the search's peak in GB (10^9
bytes). "Short" is the number of reads left with fewer than τ MEMs: theirs leaves them short, while ours searches
them whole from L = 1.

| L | τ | theirs: total | scan | search | peak | ours: total | scan | search | peak | theirs / ours | short |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 21 | 1 | 411 | 271.7 | 139.8 | 1.981 | 307 | 229.5 | 77.8 | 1.014 | 1.34 | 2 |
| 21 | 5 | 585 | 271.7 | 313.6 | 1.981 | 479 | 229.5 | 249.8 | 1.014 | 1.22 | 162 |
| 21 | 10 | 763 | 271.7 | 492.6 | 1.981 | 671 | 229.5 | 440.8 | 1.015 | 1.14 | 1,257 |
| 21 | 20 | 1,069 | 271.7 | 794.2 | 1.995 | 1,044 | 229.5 | 814.0 | 1.015 | 1.02 | 4,412 |
| 40 | 1 | 330 | 241.4 | 88.6 | 1.673 | 381 | 218.7 | 162.9 | 0.988 | 0.87 | 6,585 |
| 40 | 5 | 501 | 241.4 | 258.8 | 1.669 | 684 | 218.7 | 463.8 | 0.988 | 0.73 | 12,385 |
| 40 | 10 | 674 | 241.4 | 432.2 | 1.688 | 957 | 218.7 | 738.6 | 0.988 | 0.70 | 16,518 |
| 40 | 20 | 957 | 241.4 | 715.8 | 1.690 | 1,413 | 218.7 | 1,194.5 | 0.991 | 0.68 | 24,168 |

The three runs of each step agree within 2.2% (the widest: theirs, L = 21, τ = 20). Ours agrees with the earlier timings in the repository's README (305 /
476 / 668 / 1,040 s from L = 21 and 383 / 684 / 957 / 1,419 s from L = 40).

**What the times show:**
- **At L = 21, ours is faster at every τ,** by 1.34 times at τ = 1, falling to 1.02 at τ = 20. Our scan is 42 s
  faster, because it writes binary endpoints and not FASTA. Our search is faster up to τ = 10, and 20 s slower at
  τ = 20.
- **At L = 40, theirs is faster,** by 1.15 to 1.48 times. This is because the rows are not doing the same work. Theirs
  leaves 6,585 to 24,168 reads short. Ours searches those reads whole from L = 1, which is 118 to 377 Mbp (the
  counters above), and the extra search time (74 to 479 s) has about the same size.
- **The fastest exact setting remains ours from L = 21** (307 / 479 / 671 / 1,044 s). Theirs from L = 40 is faster at
  τ = 5, 10 and 20 (501 / 674 / 957 s), but it leaves 2–4% of the reads with fewer than τ MEMs.
- **Peak memory:** theirs takes 1.67–2.00 GB, ours 0.99–1.02 GB. Their ropebwt3 reads the pseudo-MEMs as FASTA queries
  in batches (see the repository's README on KeBaB + BML's peak).
