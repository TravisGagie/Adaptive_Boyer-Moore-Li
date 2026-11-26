#!/bin/bash
# The two references every run is checked against, from unmodified ropebwt3 on the whole reads:
#   c.mem.zst      mem -l 40: every MEM of length >= 40 (one thread)
#   c1.top30.zst   mem -l 1: every MEM, kept as each read's 30 longest with ties (topk_filter 30; 9 threads)
source "$(dirname "$0")/common.sh"; : "${REFS:?}" "${RB3:?}"
mkdir -p "$REFS" && cd "$REFS" || exit 1
g++ -O2 -o topk_filter "$S/topk_filter.cpp" || die "topk_filter"
cap /usr/bin/time -f "mem -l 40: %e s wall, %U s user, peak %M KB" $RB3 mem -l 40 -t 1 $IDX $R 2> c.err | zstd -q -1 > c.mem.zst || die "c"
cap /usr/bin/time -f "mem -l 1 (9 threads): %e s wall, %U s user, peak %M KB" $RB3 mem -l 1 -t 9 $IDX $R 2> c1.err | ./topk_filter 30 | zstd -q -T2 > c1.top30.zst || die "c1"
tail -1 c.err; tail -1 c1.err
