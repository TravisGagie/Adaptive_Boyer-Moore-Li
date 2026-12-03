# KeBaB's skip-ahead scan (2026-12-02/03): Part 1, untimed, and Part 2, timed

The request of 2 December asks whether KeBaB's skip-ahead scan stacks with Adaptive BML. This folder holds Part 1,
which needs no timed runs. Part 2 (scan times) and Part 3 (the two-by-two) come later. The README at the top of the
repository is unchanged.

## Item 1: which KeBaB has skip-ahead

**The re-timing's KeBaB (4bed76f) doesn't have it.** Upstream `main` has it since today: drnatebrown/KeBaB
**cd2fdf3** (2 December 2026, release 1.1.0, merged from branch `findere_alt` as pull request 22). The mode itself is
commit c5695e8 ("Final skipahead change", 28 November).

**The option.** `kebab scan --scan-mode {linear,prefetch,skip}` replaces `--no-prefetch`:
- `prefetch` is the default. It is the ordinary scan with prefetching, which every table uses.
- `linear` is the ordinary scan without prefetching (the old `--no-prefetch`).
- `skip` is skip-ahead.

**Other changes between 4bed76f and cd2fdf3:**
- **New hash seeds.** Filters now start with a magic number and use new seeds. Files without the magic number,
  such as our `zymo.kbb`, are read with the old seeds. Our filter has one hash function, whose seed (seed 0) didn't
  change anyway, and KeBaB prints no warning for it.
- **A memory fix** in the threaded read loop.
- **`ropebwt3_kebab.patch`**, the KeBaB authors' own patch to ropebwt3: `mem -T t` reads KeBaB's sorted
  pseudo-MEMs and stops once the t longest MEMs (with ties) are longer than the next pseudo-MEM. That is early
  stopping on KeBaB's output, as in our `--top` with `--pm`. It isn't used here.

**With the binary-endpoints patch.** `patches/kebab-binary-endpoints.patch` doesn't apply to cd2fdf3 as it stands.
Upstream changed two of its context lines (`bool prefetch` became `ScanMode scan_mode`). With fuzz it applies, and its
added lines are exactly the old patch's. The result is `patches/kebab-binary-endpoints-cd2fdf3.patch` (checksum in
the `.sha256` file).

**Builds** (`binaries.sha256`):
- `~/research/deps/kebab-cd2fdf3.bin`: unpatched, for cells a and c of Part 3;
- `~/research/deps/kebab-cd2fdf3-binep.bin`: with the ported patch.

Both are built from the worktree `~/research/deps/kebab-skip` with KeBaB's own Makefile.

**The new KeBaB gives the same pseudo-MEMs as the old one** (`identical.txt`). With the ordinary scan on the same
filter, cd2fdf3 with the ported patch writes files byte-identical to:
- the re-timing's `pm.bin` at L0 = 40;
- `results/retime_l0`'s `pm21.bin` at L0 = 21.

## Item 2: reads that need no fallback

These are the reads with at least τ MEMs of length at least L0, out of 581,802. They are counted from the `-l 1`
reference (`c1.top30.zst`) with `scripts/pm_stats.py --fallback` (`fallback.txt`, which gives the complement).

| L0 | τ = 1 | τ = 5 | τ = 10 | τ = 20 |
|---:|---:|---:|---:|---:|
| 21 | 581,800 (100.0%) | 581,640 (100.0%) | 580,545 (99.8%) | 577,390 (99.2%) |
| 40 | 575,217 (98.9%) | 569,417 (97.9%) | 565,284 (97.2%) | 557,634 (95.8%) |
| 60 | 567,987 (97.6%) | 555,257 (95.4%) | 541,705 (93.1%) | 507,053 (87.2%) |
| 80 | 557,767 (95.9%) | 526,081 (90.4%) | 486,100 (83.6%) | 387,670 (66.6%) |
| 100 | 540,566 (92.9%) | 470,253 (80.8%) | 385,363 (66.2%) | 239,927 (41.2%) |
| 150 | 444,975 (76.5%) | 224,984 (38.7%) | 101,614 (17.5%) | 24,879 (4.3%) |
| 200 | 280,958 (48.3%) | 45,555 (7.8%) | 7,521 (1.3%) | 288 (0.0%) |

The rows for 21 and 40 agree with `results/retime_l0/pm_stats.txt`.

## Item 3: what skip-ahead guarantees at the ends of a pseudo-MEM

**On these reads, skip-ahead's pseudo-MEMs are identical to the ordinary scan's** at L0 = 21, 40, 60, 80, 100 and
150. The binary files are byte-identical (`identical.txt`; untimed runs, `check_scans.sh` and `check_scans.log`).

**What the code guarantees** (`src/kebab/kebab_index.cpp` at cd2fdf3). Write w = L0 − k + 1 for the number of
k-mers in a window of L0 characters.

The ordinary scan (prefetch or linear) checks every k-mer once. It reports each maximal run of consecutive k-mers
that are in the filter, if the run covers at least L0 characters. So every pseudo-MEM is bounded on each side by a
k-mer that was checked and found absent, or by an end of the read.

Skip-ahead (`scan_read_skip`, used when L0 ≥ 2k, so from 40 with k = 20) keeps a left end `left` and works as follows:
- **It checks the window's k-mers from right to left,** from `left + w − 1` down to `left`.
- **If a k-mer p is absent,** it sets `left = p + 1`. No run of present k-mers that starts at or before p can
  cover the window.
- **If all w k-mers are present,** it extends to the right one k-mer at a time until a k-mer q is absent (or the
  read ends). It reports the k-mers `left` to q − 1, that is, characters [left, q + k − 1), and continues from
  `left = q + 1`.

Every time `left` changes, it moves to just after a k-mer that was checked and found absent, or to 0. So every
pseudo-MEM that skip-ahead reports:
- has the absent k-mer at `left − 1` (or the start of the read) on its left;
- has the absent k-mer q (or the end of the read) on its right.

It is therefore a maximal run of present k-mers covering at least L0 characters, the same as the ordinary scan's.

It also reports every such run. Take a run of present k-mers a..b with b − a + 1 ≥ w, and suppose `left` ≤ a. Then
the window ends at `left + w − 1` ≤ a + w − 1 ≤ b, inside the run.
- If `left` < a, the first absent k-mer found from the right is at most a − 1 (k-mer a − 1 is absent), so `left`
  becomes at most a.
- If `left` = a, all w k-mers are present and the run is reported in full.

So `left` never passes the start of a run long enough to report. The sets are the same, and KeBaB sorts both the
same way (by length, from the same left-to-right order), so the files are identical.

**Below 2k** (L0 = 21 to 39 with k = 20), `skip` uses another routine, `scan_read_skip_cached`. It buffers the
window's hashes and rechecks the buffered k-mers from right to left. I didn't prove it on paper. At L0 = 21 its
output on these reads is byte-identical to the ordinary scan's.

**For Adaptive BML:** a pseudo-MEM is the same in both modes, bounded on each side by an absent k-mer or an end of
the read. So the exactness argument for the τ longest MEMs holds for skip-ahead unchanged. Part 3's checks will
confirm it on the output.

## Pseudo-MEMs at each L0 (the same in both modes; for item 4)

From `pm_stats.txt` (`scripts/pm_stats.py`):

| L0 | pseudo-MEMs | total length (bp) | mean | file (bytes) |
|---:|---:|---:|---:|---:|
| 21 | 260,790,429 | 10,503,866,568 | 40.28 | 2,088,650,648 |
| 40 | 86,626,626 | 6,147,995,346 | 70.97 | 695,340,224 |
| 60 | 44,292,427 | 4,104,676,455 | 92.67 | 356,666,632 |
| 80 | 23,601,732 | 2,689,922,702 | 113.97 | 191,141,072 |
| 100 | 12,924,831 | 1,745,675,839 | 135.06 | 105,725,864 |
| 150 | 3,115,657 | 583,536,270 | 187.29 | 27,252,472 |

## Part 2 (item 4): the scan's time in each mode (timed 2026-12-03)

The run started 3 minutes after a restart, with no browser and no other work (`scan_modes.log`). The binary was KeBaB
cd2fdf3 with the binary-endpoints patch, `scan -l L0 -s -t 1 --binary-endpoints --scan-mode MODE`. Each run used one
thread pinned to CPU 2 in the 11 GB cgroup, over three rounds, and the order of the two modes alternated by round.
Every timed output was byte-identical to its untimed check. The times are in seconds (`scan_times.tsv`).

| L0 | ordinary (prefetch), median | range | skip-ahead, median | range | skip / ordinary | peak (GB) |
|---:|---:|---:|---:|---:|---:|---:|
| 21 | 230.52 | 230.02–233.42 | 484.74 | 482.99–487.42 | 2.10 | 0.275 |
| 40 | 220.92 | 220.89–221.08 | 205.53 | 205.13–207.47 | 0.93 | 0.274 |
| 60 | 217.57 | 217.53–217.90 | 150.13 | 150.04–153.15 | 0.69 | 0.274 |
| 80 | 215.96 | 215.22–216.32 | 114.30 | 112.92–114.88 | 0.53 | 0.275 |
| 100 | 213.40 | 213.12–214.09 | 87.85 | 87.73–89.12 | 0.41 | 0.275 |
| 150 | 211.89 | 211.62–211.95 | 55.52 | 54.61–55.60 | 0.26 | 0.275 |

- **The ordinary scan hardly depends on L0.** It is 8% faster at 150 than at 21, because it tests every k-mer
  whatever L0 is.
- **Skip-ahead gets faster as L0 grows.** Its time falls about in proportion to the total length of the pseudo-MEMs
  above (L0 = 40 to 150).
- **Below L0 = 2k = 40, KeBaB uses `scan_read_skip_cached`,** and at L0 = 21 that is 2.1 times slower than the
  ordinary scan. At 40 the two modes are about even.

## Files

| file | what |
|---|---|
| `check_scans.sh`, `check_scans.log` | the untimed scans, both modes, each L0, four at a time (`~/diamond/abml-skip/chk`) |
| `identical.txt` | skip = ordinary at every L0; the new ordinary scan = the old one at 21 and 40 |
| `fallback.txt` | reads with fewer than τ MEMs of length at least L0, from the `-l 1` reference |
| `pm_stats.txt` | the pseudo-MEMs at each L0 |
| `binaries.sha256` | the two KeBaB cd2fdf3 builds |
| `../../scripts/compare_pm.py` | a read-by-read comparison of two KBPM files (not needed: the files are identical) |
| `../../scripts/scan_modes.sh` | the driver for Part 2's timed scans |
| `scan_times.tsv`, `scan_modes.log` | Part 2's times and log |
| `../../scripts/run_timed_2026-12-03.sh` | the settings for both timed runs of 3 December (Part 2, then the addendum) |
