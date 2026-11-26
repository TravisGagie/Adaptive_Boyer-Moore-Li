#!/bin/bash
# The ropebwt3 index of the reference, both strands, and KeBaB's filter (k = 20, epsilon = 0.1, one hash function).
#   REF_LIST: a file of the 7 gzipped FASTA files, one per species, in the order of README.md (Data)
#   REF_FA:   where to write the uncompressed reference for kebab build, which reads only plain FASTA (about 27 GB)
# kebab build runs with one thread: at 4bed76f, with more threads it keeps a copy of every sequence it reads.
source "$(dirname "$0")/common.sh"; : "${REF_LIST:?}" "${REF_FA:?}" "${RB3:?}" "${KEBAB:?}"
cd "$DATA" || exit 1
cap /usr/bin/time -f "ropebwt3 build: %e s wall, %U s user, peak %M KB" $RB3 build -t 12 -m 1g -do zymo.fmd $(cat "$REF_LIST") || die "ropebwt3 build"
for f in $(cat "$REF_LIST"); do zcat $f; done > "$REF_FA"
cap /usr/bin/time -f "kebab build: %e s wall, %U s user, peak %M KB" $KEBAB build -k 20 -e 0.1 -f 1 -t 1 -o zymo "$REF_FA" || die "kebab build"
ls -l zymo.fmd zymo.kbb
