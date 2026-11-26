#!/bin/bash
# Adaptive BML in ropebwt3 (patches/ropebwt3-top-v1.patch: mem --top=t and --pm=FILE), with and without KeBaB:
#   D1  --top=t -l 1, whole reads: adaptive BML from L = 1
#   D2  --top=t -l 40 --pm=whole.tsv (each read once, 0 to its length): adaptive BML from L = 40, then the whole read
#       from 1 if it has fewer than t MEMs of length >= 40
#   E   kebab scan -l 40 -s | kebab_to_pm.sh, then --top=t -l 40 --pm=pm.tsv: KeBaB + adaptive BML (text pseudo-MEMs;
#       run_binary.sh times the same with binary pseudo-MEMs)
#   B   kebab scan -l 40 -s, all pseudo-MEMs to disk, then unmodified ropebwt3 mem -l 40 on them: KeBaB + BML
# 1. Exactness first, on 12 threads, with RB3_COUNT (the same output, plus counts of extensions and cases): every run
#    is checked read by read against the whole-read -l 1 reference (check_top.py). It stops at the first failure.
# 2. Timings: one thread pinned to CPU $CPU, 11 GB cgroup without swap, wall time and peak memory; t = 10 three times,
#    the other t once. Each timed output must be byte-identical to step 1's.
source "$(dirname "$0")/common.sh"; : "${REFS:?}" "${RB3:?}" "${RB3_TOP:?}" "${RB3_COUNT:?}" "${KEBAB:?}"
REF=$REFS/c1.top30.zst; A40=$REFS/c.mem.zst; TS="1 5 10 20 30"
cd "$WORK" || exit 1
echo "== start $(date '+%F %T')"
# 0. inputs: whole.tsv; pm.tsv (kebab scan piped into the conversion, untimed here)
[ -s whole.tsv ] || awk 'NR % 4 == 1 {n = substr($1, 2)} NR % 4 == 2 {printf "%s\t0\t%d\n", n, length($0)}' $R > whole.tsv
if [ ! -s pm.tsv ]; then
  $KEBAB scan -i $KBB -o /dev/stdout -l 40 -s -t 1 $R 2> pm.scan.err | sh $S/kebab_to_pm.sh /dev/stdin > pm.tsv || die "pm.tsv"
fi
echo "pm.tsv: $(wc -l < pm.tsv) pseudo-MEMs; whole.tsv: $(wc -l < whole.tsv) reads"
# 1. exactness, 12 threads
for t in $TS; do
  for x in D1 D2 E; do o=$x.$t
    [ -s $o.check ] && grep -q EXACT $o.check && continue
    case $x in D1) a="-l 1";; D2) a="-l 40 --pm=whole.tsv";; E) a="-l 40 --pm=pm.tsv";; esac
    echo "== exact $o $(date +%T)"
    cap /usr/bin/time -f "$o exact (12 threads): %e s wall, %U s user, peak %M KB" $RB3_COUNT mem -t 12 $a --top=$t $IDX $R 2> $o.cnt.err > $o.mem || die "$o"
    grep -E 'COUNT|wall' $o.cnt.err
    python3 -I $S/check_top.py $o.mem $REF $R $t | tee $o.check | tail -1
    grep -q EXACT $o.check || die "$o not exact"
  done
done
# 2. timings
run_top() { local x=$1 t=$2 r=$3 a; o=$x.$t
  case $x in D1) a="-l 1";; D2) a="-l 40 --pm=whole.tsv";; E) a="-l 40 --pm=pm.tsv";; esac
  echo "== $o run $r $(date +%T)"
  cap taskset -c $CPU /usr/bin/time -f "$o run $r: %e s wall, %U s user, peak %M KB" $RB3_TOP mem -t 1 $a --top=$t $IDX $R 2> $o.r$r.err > $o.r$r.mem || die "$o run $r"
  tail -1 $o.r$r.err
  cmp -s $o.r$r.mem $o.mem && echo "$o run $r: output identical to the checked run" || die "$o run $r output differs"
  rm $o.r$r.mem; }
scan_pm() { local r=$1
  echo "== E scan + conversion, run $r $(date +%T)"
  cap bash -c "taskset -c $CPU /usr/bin/time -f 'E scan run $r: %e s wall, %U s user, peak %M KB' $KEBAB scan -i $KBB -o /dev/stdout -l 40 -s -t 1 $R 2> scan.r$r.err | taskset -c $((CPU + 1)) /usr/bin/time -f 'E conversion run $r: %e s wall, %U s user, peak %M KB' sh $S/kebab_to_pm.sh /dev/stdin > pm.r$r.tsv 2> conv.r$r.err" || die "scan run $r"
  tail -1 scan.r$r.err; tail -1 conv.r$r.err
  cmp -s pm.r$r.tsv pm.tsv && echo "pm.tsv run $r identical" || die "pm.tsv run $r differs"; rm pm.r$r.tsv; }
for r in 1 2 3; do
  [ -e done.r$r ] && continue
  scan_pm $r
  for t in $TS; do
    [ $r = 1 ] || [ $t = 10 ] || continue
    for x in E D2 D1; do [ -e done.$x.$t.r$r ] || { run_top $x $t $r; touch done.$x.$t.r$r; }; done
  done
  touch done.r$r
done
# B: all pseudo-MEMs to disk, unmodified ropebwt3 on them; the MEMs, in read coordinates, must be the whole reads'
if [ ! -e done.B ]; then
  echo "== B $(date +%T)"
  cap taskset -c $CPU /usr/bin/time -f "B scan: %e s wall, %U s user, peak %M KB" $KEBAB scan -i $KBB -o B.fa -l 40 -s -t 1 $R 2> B.scan.err || die "B scan"
  tail -1 B.scan.err; ls -l B.fa
  cap taskset -c $CPU /usr/bin/time -f "B mem -l 40: %e s wall, %U s user, peak %M KB" $RB3 mem -t 1 -l 40 $IDX B.fa 2> B.mem.err | zstd -q -T1 > B.mem.zst || die "B mem"
  tail -1 B.mem.err; rm B.fa
  python3 -I $S/check_allmems.py B.mem.zst $A40 || die "B differs from the whole reads"
  touch done.B
fi
zstd -q -T4 --rm -f D1.*.mem D2.*.mem E.*.mem 2>/dev/null
echo "== done $(date '+%F %T')"
