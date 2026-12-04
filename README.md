# Adaptive Boyer–Moore–Li

The patch, its tests and the scripts behind the experiment of the note "Adaptive BML":
- **Adaptive BML** finds each read's t longest maximal exact matches (MEMs) in ropebwt3. As soon as t MEMs are found,
  it raises the minimum length to one more than the t-th longest.
- **KeBaB combination:** it can search KeBaB's pseudo-MEMs first, longest first.

Nothing here is ropebwt3's or KeBaB's own source: only patches against named commits.

## Contents

| path | what |
|---|---|
| `patches/ropebwt3-top.patch` | the patch to ropebwt3 3.10-r285 (commit `b408339`), with the options below |
| `patches/ropebwt3-top-v1.patch` | its first version: `--top` and `--pm` only (the adaptive BML rows' first timings used it) |
| `patches/ropebwt3-top-v1-count.patch` | the first version with counters of extensions and cases on stderr (exactness runs only) |
| `patches/kebab-binary-endpoints.patch` | the patch to KeBaB (commit `4bed76f`): `scan --endpoints` and `scan --binary-endpoints` |
| `patches/kebab-binary-endpoints-cd2fdf3.patch` | the same patch ported to KeBaB 1.1.0 (commit `cd2fdf3`), for `results/skip_ahead/` |
| `patches/ropebwt3-ladder-on-top.patch` | on top of `ropebwt3-top.patch`: `--pm` also reads KeBaB's FASTA output, and `--no-raise` (the ladder) |
| `patches/ropebwt3-short-out-on-top.patch` | on top of both: `--short-out` (the ladder's rung 8) |
| `tests/test_gen.py`, `tests/test_check.py` | the brute-force test of `ropebwt3-top.patch` |
| `tests/test_check_v1.py` | the same test for `ropebwt3-top-v1.patch` |
| `scripts/` | the scripts that built the indexes, made the references, checked and timed every row |
| `results/` | their logs, `results/table.md`, the note's first table (`scripts/table.py`), and `results/ladder/`, its second (see "The ladder" below) |

SHA-256 of the patches:

```
f6c2edcb5163de78cc97bb0792e40c9b3c87d729efb5506cd7b3ef990f71d602  patches/ropebwt3-top.patch
f3fad48f43229cc228bfe536b30fe0da8d4d2500190c53efcb75e29977ce5354  patches/ropebwt3-top-v1.patch
c214b0898fb8ed46b7d9d1f54426e3b6b24f32d737feedb4559f1bac9e8e9121  patches/ropebwt3-top-v1-count.patch
a78274deac4c4b826ed32e66fcae801846b964c7bdfe67935f2c19b1c5f5ae07  patches/kebab-binary-endpoints.patch
ab92c2823064c4ce04d2b9390bc8070d823e5dd5ebe18e83836c4ba79870c23a  patches/kebab-binary-endpoints-cd2fdf3.patch
eb27d8b7a47bf2944f4b449f6f75c5f1e88592075398533ba330a9469b963461  patches/ropebwt3-ladder-on-top.patch
16012b640b230c730027086a72798165f7b2026f995fbecd0d98962f1880e77a  patches/ropebwt3-short-out-on-top.patch
```

## What the ropebwt3 patch adds (`ropebwt3 mem`)

- **`--top=INT`:** find only the INT longest MEMs of length ≥ `-l` per read, by adaptive BML.
  - The MEMs are found by BML (`mem`'s default algorithm), with the floor starting at `-l`.
  - Once INT MEMs are found, the floor rises to the INT-th longest length found plus 1.
  - With `-l 1`, these are the INT longest MEMs of any length.
  - The output is `mem`'s own, at most INT lines per read: name, start, end (0-based, end exclusive), and the size of
    the BWT interval.
- **`--pm=FILE`:** with `--top`, search each read's pseudo-MEMs first, longest first.
  - FILE has lines `NAME<tab>START<tab>END` (0-based, end exclusive), each read's lines together and in read order,
    as `scripts/kebab_to_pm.sh` makes from `kebab scan -s`, or as `kebab scan --endpoints` writes directly.
  - The search stops as soon as the next pseudo-MEM is shorter than the floor.
  - If the pseudo-MEMs hold fewer than INT MEMs, the whole read is searched from length 1. That is exact when `-l` is
    at least KeBaB's k, since every MEM of length ≥ k lies inside a pseudo-MEM.
- **`--pm-only`:** with `--pm`, never search the whole read.
- **`--pm-bin`:** the `--pm` file is binary, as `kebab scan --binary-endpoints` writes it. It is little-endian:
  - the 4 bytes `KBPM` and uint32 1;
  - then, for every read in read order, including reads with no pseudo-MEM, uint32 n followed by n pairs of uint32
    (START, END), longest first.
- **`--interval`:** after the interval size, also output the first row of each MEM's BWT interval.

**The KeBaB patch** adds two options, and changes nothing without them:
- **`scan --endpoints`:** write each pseudo-MEM as `NAME<tab>START<tab>END` (0-based, end exclusive), not as FASTA.
- **`scan --binary-endpoints`:** write the binary format above. It requires `-s` and `-t 1`: with more threads, KeBaB
  handles the reads out of order.

## Building and testing

```
git clone https://github.com/lh3/ropebwt3 && cd ropebwt3 && git checkout b408339
git apply ../Adaptive_Boyer-Moore-Li/patches/ropebwt3-top.patch && make
mkdir /some/scratch && cd /some/scratch
RB3=/path/to/ropebwt3/ropebwt3 python3 /path/to/Adaptive_Boyer-Moore-Li/tests/test_check.py
```

The test:
- **What it does:** it generates small random collections and reads, five seeds. On each, it compares `--top=t` for
  many t and floors, with and without `--pm`, `--pm-only` and `--pm-bin`, against a brute-force computation of every
  read's MEMs.
- **What it prints:** `checks 220005 failures 0`.
- **The first version:** `test_check_v1.py`, run in the same way against `ropebwt3-top-v1.patch`, prints
  `checks 147010 failures 0`.

**KeBaB:**

```
git clone https://github.com/drnatebrown/kebab && cd kebab && git checkout 4bed76f
git apply ../Adaptive_Boyer-Moore-Li/patches/kebab-binary-endpoints.patch
```

Then build it as its README says.

## Reproducing the table

**The machine:** an Intel Core i7-8700 (6 cores, 12 threads) with 16 GB of RAM, running Linux, with the data on the
internal NVMe disk. Every timed run used one thread, pinned to one CPU, in an 11 GB cgroup without swap
(`systemd-run --user --scope`). Times are wall-clock and peak resident memory from `/usr/bin/time`.

**The scripts** read their settings from environment variables (`scripts/common.sh`), in this order:

1. `scripts/build_indexes.sh` builds two things:
   - the ropebwt3 index of both strands, `ropebwt3 build -t 12 -m 1g -do`, 0.77 GB;
   - KeBaB's filter, `kebab build -k 20 -e 0.1 -f 1 -t 1`, 0.27 GB.
2. `scripts/references.sh` makes the references from unmodified ropebwt3 on the whole reads:
   - every MEM of length ≥ 40;
   - each read's 30 longest MEMs of any length (`-l 1`, kept by `topk_filter.cpp`).
3. `scripts/run_abml.sh` covers four rows:
   - adaptive BML from L = 1 (`--top=t -l 1`) and from L = 40 (`--top=t -l 40`, with each whole read as its one
     pseudo-MEM);
   - KeBaB + adaptive BML with text pseudo-MEMs;
   - KeBaB + BML (all pseudo-MEMs written to disk, then unmodified `mem -l 40` on them).

   Every adaptive run is first checked read by read against the `-l 1` reference (`check_top.py`). The output must
   have at most t MEMs, none twice, each a MEM of the read, and the lengths of the read's t longest. KeBaB + BML's
   MEMs, mapped back to the reads, must be exactly the whole reads' (`check_allmems.py`). `scripts/recheck.sh` runs
   every check again.
4. `scripts/run_fb_bml.sh` times unmodified forward–backward (`mem --old-mem -l 40`) and BML (`mem -l 40`). Both
   outputs are checked against the reference.
5. `scripts/run_binary.sh` covers KeBaB + adaptive BML with binary pseudo-MEMs, the table's row:
   - it first checks that KeBaB's default output is unchanged, and that `--binary-endpoints` equals `pm_to_bin.py`'s
     conversion of the text endpoints;
   - it checks that ropebwt3's output with `--pm-bin` is byte-identical to the text version's checked output;
   - then it times both.
6. `scripts/retime.sh` re-times every row but forward–backward with the final patches, the rows interleaved:
   - ropebwt3 with `ropebwt3-top.patch` for every row (BML and KeBaB + BML without `--top`, which is the unmodified
     `mem`), KeBaB with `kebab-binary-endpoints.patch`;
   - first, every output is checked: KeBaB + adaptive BML's and BML's and KeBaB + BML's are byte-identical to the
     earlier timed runs', and adaptive BML's from L = 1 and L = 40 pass `check_top.py` again;
   - then ten runs of KeBaB + adaptive BML and three of each other row, each output byte-identical to its check's
     (`results/retime/`, times in `times.tsv`).

   The table takes the three adaptive rows from these runs.
7. `scripts/retime_base.sh` re-times the two baselines that need no patch, as the unmodified tools run them:
   - unmodified ropebwt3 (`b408339`) and unpatched KeBaB (`4bed76f`);
   - BML and KeBaB + BML interleaved, three runs each;
   - each output byte-identical to the earlier timed runs' (`results/retime_base/`).
8. `scripts/retime_l0.sh` times the adaptive rows from shorter lengths, three interleaved runs each, with the final
   patches:
   - KeBaB + adaptive BML from L = 21 (`scan -l 21`, then `--top=t -l 21 --pm --pm-bin`). KeBaB needs a minimum MEM
     length above its k = 20, so 21 is the shortest it takes;
   - adaptive BML from L = 21 (`--top=t -l 21 --pm`, whole reads);
   - every output first passes `check_top.py` against the `-l 1` reference (`results/retime_l0/`).

   `scripts/pm_stats.py` counts the pseudo-MEMs and the reads searched whole (`results/retime_l0/pm_stats.txt`).
9. `python3 scripts/table.py` prints the table from the logs in `results/` (`results/table.md`).

**The table** (seconds, one thread; τ is the number of longest MEMs wanted, t in the scripts):

| method | τ = 1 | 5 | 10 | 20 | peak memory (GB) | ropebwt3 | KeBaB |
|---|---:|---:|---:|---:|---:|---|---|
| forward–backward | 28,909 | | | | 1.071 | unmodified, `mem --old-mem -l 40` | — |
| BML | 6,943 | | | | 1.071 | unmodified, `mem -l 40` | — |
| KeBaB + BML | 3,330 | | | | 1.672 | unmodified, `mem -l 40` on the pseudo-MEMs | unmodified, `scan -l 40 -s` (FASTA to disk) |
| adaptive BML from L = 1 | 1,685 | 3,014 | 4,011 | 5,493 | 0.985 | `ropebwt3-top.patch`, `--top=τ -l 1` | — |
| adaptive BML from L = 40 | 1,645 | 2,759 | 3,499 | 4,469 | 0.991 | `ropebwt3-top.patch`, `--top=τ -l 40 --pm` (whole reads) | — |
| KeBaB + adaptive BML from L = 40 | 383 | 684 | 957 | 1,419 | 0.991 | `ropebwt3-top.patch`, `--top=τ -l 40 --pm --pm-bin` | `kebab-binary-endpoints.patch`, `scan -l 40 -s -t 1 --binary-endpoints` |
| adaptive BML from L = 21 | 1,652 | 2,849 | 3,704 | 4,944 | 0.991 | `ropebwt3-top.patch`, `--top=τ -l 21 --pm` (whole reads) | — |
| KeBaB + adaptive BML from L = 21 | 305 | 476 | 668 | 1,040 | 1.015 | `ropebwt3-top.patch`, `--top=τ -l 21 --pm --pm-bin` | `kebab-binary-endpoints.patch`, `scan -l 21 -s -t 1 --binary-endpoints` |

**Units:** GB are 10^9 bytes. `/usr/bin/time` reports peaks in KiB, so a peak in GB is KiB × 1,024 / 10^9.
`scripts/table.py` prints the peaks to four places: 1.0711, 1.0712, 1.6715, 0.9853, 0.9914, 0.9914, 0.9914, 1.0150.

How the numbers are made up:
- **One time for all τ:** forward–backward, BML and KeBaB + BML find all MEMs of length ≥ 40, whatever τ is.
- **Medians:** every time is a median, of ten runs for KeBaB + adaptive BML from L = 40 and of three for the other rows;
  forward–backward is a single run.
- **KeBaB + BML** is the scan to disk plus ropebwt3, per run (medians 236 s and 3,095 s).
- **KeBaB + adaptive BML** is the binary scan plus ropebwt3 with `--pm-bin`, per run (the scan's median 219.65 s,
  of ten; peak 0.274 GB). From L = 21, the scan's median is 227.32 s, of three, and ropebwt3's 78 / 249 / 441 / 814 s.
- **The peak** is the largest over a row's runs at τ = 1 to 20; for the KeBaB rows, it is that of the ropebwt3 step.
- **Disk:** the ropebwt3 index is 769,505,608 bytes (0.770 GB) and KeBaB's filter 268,435,496 bytes (0.268 GB),
  1.038 GB together (`results/indexes/`).

**Why KeBaB + BML peaks higher:** ropebwt3 reads its queries in batches of 100 million bases (`-K`), and holds one
batch while it reads the next.
- **Whole reads:** a batch is about 5,000 reads.
- **Pseudo-MEMs:** at 71 bases each, a batch is about 1.4 million queries, each with its own copies of name and
  sequence and its own result record.
- **Measured** on the 3.0 million pseudo-MEMs of the first 20,000 reads (unmodified `mem -l 40`): the peak is 1.495
  GB with the default batch and 0.857 GB with `-K 10m`, in the same time (222 and 220 s). On those 20,000 whole reads,
  the peak is 1.057 GB.
- With `--pm`, the reads are searched whole, and the pseudo-MEMs are only pairs of integers.
- **The patched ropebwt3 with `--top` off** gives the same output and time as the unmodified one (BML 6,963 s,
  KeBaB + BML 3,340 s, `results/retime/`), but 2.3% more peak memory behind KeBaB (1.709 GB); on whole reads, the
  peak is the same (1.071 GB). The baselines are therefore the unmodified tools' runs.

**Reads with fewer than τ MEMs of length ≥ 40** are the reads where `--pm` searches the whole read: 6,585 / 12,385 /
16,518 / 24,168 at τ = 1 / 5 / 10 / 20. Of them, 6,410 have no pseudo-MEM at all. These are the `case3` counts of
`results/run_abml/run_abml.log`.

**From L = 21,** KeBaB gives 260,790,429 pseudo-MEMs (mean length 40.3; 2,088,650,648 bytes in binary) instead of
86,626,626 (mean 71.0; 695,340,224 bytes), and only 2 / 162 / 1,257 / 4,412 reads have fewer than τ MEMs of length ≥ 21
(`results/retime_l0/pm_stats.txt`, counted on the `-l 1` reference). The search after the scan is 1.5 to 2.1 times
faster; the larger pseudo-MEM file raises the peak by 0.024 GB.

**The MEM lengths** (`scripts/mem_profile.py` on the `-l 1` reference, `results/mem_profile.txt`):
- the median length of each read's longest MEM is 197;
- the median length of its 10th longest is 115.

## The ladder (`results/ladder/`): the note's second table

The ladder adds one idea per rung, from forward–backward to levels chosen from a sample, on the same reads and
reference and in the same setup as the first table. It uses the released KeBaB 1.1.0 (`cd2fdf3`) unchanged, writing
FASTA sorted with `-s`, and ropebwt3 `b408339` with `ropebwt3-top.patch`, `ropebwt3-ladder-on-top.patch` and
`ropebwt3-short-out-on-top.patch` applied in that order. The options it uses:
- **`--top=τ`:** adaptive BML, as above.
- **`--pm=FILE`:** FILE may now be KeBaB's FASTA output. Each header `>NAME:START-END` (1-based, both ends included) is
  one pseudo-MEM; the sequences are taken from the reads.
- **`--pm-only`:** search only the pseudo-MEMs, for every level but the last.
- **`--short-out=FILE`** (needs `--pm-only`): write each read that gets fewer than τ MEMs to FILE, as FASTA in read
  order, instead of its MEMs. That file is the next level's input.

| rung | what | where |
|---|---|---|
| 0-2 | forward–backward, BML, KeBaB + BML, all MEMs ≥ 40 | the first table above |
| 3 | KeBaB's skip-ahead scan + BML | `results/ladder/` |
| 4 | the KeBaB authors' `mem -T τ -l 40` (not exact) | `results/ladder/`; the row itself in `results/topT/` |
| 5 | adaptive BML from 40, whole read from 1 | `results/ladder/` |
| 6 | levels 40, then 21, then the whole read | `results/ladder/` |
| 7 | the first level L0 from 5,000 sampled reads, then 21, then the whole read | `results/ladder/`; how to choose L0 in `results/l0_sample/` |
| 8 | rung 7 without extra passes over the reads: `--short-out`, and the sample drawn by rejection from random byte offsets (`scripts/ladder_sample_rej.py`) | `results/ladder/` (last section) |

- **The driver:** `scripts/ladder.sh` (`MODE=check`, then `MODE=time` after a restart), with its settings in
  `scripts/ladder_env_*.sh`. `scripts/check_ladder.py` checks every read's MEM lengths against the `-l 1` reference.
- **The times:** `results/ladder/table.md` (rungs 3-7) and `table8r.md` (rung 8), from `scripts/ladder_table.py`;
  the raw times are in `ladder_times.tsv` and `rung8r_times.tsv`, the logs in `time.log` and `rung8r_time.log`.
- **Also there:** an earlier rung 8 that read the sample through a record index (`rung8_times.tsv`, `table8.md`), and
  the skip-ahead scan's times at each level (`results/skip_ahead/`).

## Data

None of the data is included.
- **The reads:**
  - The run is SRA SRR11071395: experiment SRX7711546, "MinION sequencing: Full Flowcell 1 Control", sample "Zymo
    High Molecular Weight Mock Microbial Community". It belongs to BioProject PRJNA604456, "Targeted nanopore
    sequencing by real-time mapping of raw electrical signal with UNCALLED" (Kovaka et al., Nature Biotechnology
    2021). It has 802,603 reads.
  - SPUMONI 2 (Ahmed et al., Genome Biology 2023) uses it as its mock community dataset.
  - The experiment uses the 581,802 reads of that run labelled as coming from the seven bacterial species:
    11,456,712,680 bases, without homopolymer compression or low-complexity filtering.
  - Links: https://www.ncbi.nlm.nih.gov/sra/SRX7711546 and https://www.ebi.ac.uk/ena/browser/view/SRR11071395.
- **The reference:**
  - These are the RefSeq sequences of every strain of the seven bacterial species of the Zymo community: *Bacillus
    subtilis*, *Enterococcus faecalis*, *Escherichia coli*, *Listeria monocytogenes*, *Pseudomonas aeruginosa*,
    *Salmonella enterica* and *Staphylococcus aureus*.
  - This is the 7-species pangenome of SPUMONI 2. Brown et al. (KeBaB, arXiv:2502.20338) report it as 5,867 genomes.
  - The files hold 14,280 sequences (NC_ and NZ_ accessions): 8,409 named plasmids and 5,871 others.
  - The 5,871 are not all whole genomes. By their FASTA headers:
    - 10 are second pieces or extra elements: 5 further chromosome contigs of multi-contig assemblies, 4
      "extrachromosomal" records and one "chromosome: 2";
    - that leaves at most 5,861 genomes.
  - The headers don't name the assemblies, so the files alone don't give 5,867. That count is Brown et al.'s.
  - They were concatenated in the order above, one gzipped FASTA per species.
  - SPUMONI 2's genome download script, which selects the latest RefSeq complete genomes, is in
    https://github.com/oma219/spumoni-experiments (`src/download_genomes.py`).

## Licence

- **The scripts and tests, and the ropebwt3 patches:** MIT (`LICENSE`). ropebwt3 is itself MIT, © Dana-Farber Cancer
  Institute (`patches/LICENSE.ropebwt3`).
- **`patches/kebab-binary-endpoints.patch`:** it modifies KeBaB, which is under the GNU GPL version 3, so it is
  distributed under the GPL version 3 (`patches/LICENSE.GPL-3.0`).
