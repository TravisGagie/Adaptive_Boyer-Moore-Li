#!/bin/bash
# KeBaB + adaptive BML with binary pseudo-MEMs: kebab scan --binary-endpoints (KEBAB_BIN: KeBaB 4bed76f +
# patches/kebab-binary-endpoints.patch, which also adds --endpoints) and ropebwt3 mem --pm FILE --pm-bin (RB3_TOP: r285 +
# patches/ropebwt3-top.patch). Format, little-endian: "KBPM", uint32 1, then for every read in read order uint32 n and
# n pairs of uint32 (START, END), 0-based, END exclusive, longest first.
# Checks, all before any timing:
#  1. kebab scan without the new options: output byte-identical to unmodified KeBaB's (sha256); with --endpoints: the
#     pm.tsv of run_abml.sh (size, lines, sha256 below).
#  2. --binary-endpoints: byte-identical to pm_to_bin.py READS pm.tsv.
#  3. ropebwt3 mem --top=t -l 40 --pm=pm.bin --pm-bin (12 threads): byte-identical to run_abml.sh's E output (sha256
#     below), t = 1, 5, 10, 20, 30.
#  (With SIM set to a folder holding simulated reads.fq, pm.tsv and E.tsv, steps 1-3 also run on those.)
# Timings as run_abml.sh: one thread pinned to CPU $CPU, 11 GB cgroup without swap, wall time and peak memory.
#  - the binary scan, 3 runs, writing pm.bin;
#  - ropebwt3 --pm-bin at t = 1 and 10 in 3 rounds, each round also timing the text --pm with the same binary
#    (a same-day control), and at t = 5, 20, 30 once; every output checked against step 3's;
#  - the text --endpoints scan, 3 runs, as a same-day control for the binary scan.
source "$(dirname "$0")/common.sh"; : "${RB3_TOP:?}" "${KEBAB:?}" "${KEBAB_BIN:?}"
PM_BYTES=2580792818; PM_LINES=86626626; PM_SHA=1eb560bc54a954e3e009ad345281d69bb867711029f65786c96475ab1e8ff333
declare -A ESHA=([1]=a2ed6d9ab70113a73d15fcf4b3000f4dcebdb820cb32aa48356c411ac3b11381 [5]=01b5f888857eea16c513410fbd789f484b46230d98094f8d1de8911e63c30ed7
  [10]=fad6eaf4d85d353a7c8542c54c3594a3e691d7240a3668b806ab3c14b1d7f35f [20]=e058a6d4c09c340576a8e704f1b85b20ac74e31ad75a824b53bc433c5f7f4092
  [30]=ed9709eff7914f18d443bde99b981aff28eefbdc2062d1e3ba34b81bad63641d)
cd "$WORK" || exit 1
sha() { sha256sum | cut -d' ' -f1; }
XS="real"; [ -n "${SIM:-}" ] && XS="real sim"
echo "== start $(date '+%F %T')"
if [ ! -e checks.done ]; then
  echo "-- 1. kebab scan: default and --endpoints output unchanged"
  for x in $XS; do case $x in real) in=$R;; sim) in=$SIM/reads.fq;; esac
    a=$(cap $KEBAB scan -i $KBB -o /dev/stdout -l 40 -s -t 1 $in 2> /dev/null | sha) || die "old $x"
    b=$(cap $KEBAB_BIN scan -i $KBB -o /dev/stdout -l 40 -s -t 1 $in 2> /dev/null | sha) || die "new $x"
    [ "$a" = "$b" ] && echo "$x: default output identical, sha256 $a" || die "$x: default output differs ($a, $b)"
    cap $KEBAB_BIN scan -i $KBB -o pm.$x.tsv -l 40 -s -t 1 --endpoints $in 2> /dev/null || die "endpoints $x"
    cap $KEBAB_BIN scan -i $KBB -o pm.$x.bin -l 40 -s -t 1 --binary-endpoints $in 2> /dev/null || die "binary $x"
  done
  n=$(stat -c %s pm.real.tsv); l=$(wc -l < pm.real.tsv); h=$(sha < pm.real.tsv)
  [ $n = $PM_BYTES ] && [ $l = $PM_LINES ] && [ $h = $PM_SHA ] && echo "real: --endpoints output identical to run_abml.sh's pm.tsv ($n bytes, $l lines)" || die "real pm.tsv: $n $l $h"
  [ -n "${SIM:-}" ] && { cmp pm.sim.tsv $SIM/pm.tsv && echo "sim: --endpoints output identical to pm.tsv" || die "sim pm.tsv differs"; }
  echo "-- 2. --binary-endpoints against pm_to_bin.py"
  for x in $XS; do case $x in real) in=$R;; sim) in=$SIM/reads.fq;; esac
    python3 -I $S/pm_to_bin.py $in pm.$x.tsv ref.$x.bin || die "pm_to_bin $x"
    cmp pm.$x.bin ref.$x.bin && echo "$x: binary output identical to pm_to_bin.py's, $(stat -c %s pm.$x.bin) bytes" || die "$x binary differs"
    rm ref.$x.bin
  done
  rm -f pm.sim.tsv
  echo "-- 3. ropebwt3 --pm-bin against run_abml.sh's E outputs (12 threads)"
  for t in 1 5 10 20 30; do
    h=$(cap $RB3_TOP mem -t 12 --top=$t -l 40 --pm=pm.real.bin --pm-bin $IDX $R 2> chk.$t.err | sha) || die "check t=$t"
    [ $h = ${ESHA[$t]} ] && echo "t = $t: --pm-bin output identical to run_abml.sh's E.$t.mem (sha256 $h)" || die "t = $t: $h, expected ${ESHA[$t]}"
  done
  if [ -n "${SIM:-}" ]; then
    cap $RB3_TOP mem -t 12 --top=10 -l 40 --pm=pm.sim.bin --pm-bin --interval $IDX $SIM/reads.fq 2> chk.sim.err | cmp - $SIM/E.tsv && echo "sim: --pm-bin --interval output identical to E.tsv" || die "sim E differs"
    rm pm.sim.bin
  fi
  touch checks.done
fi
echo "-- timings"
for r in 1 2 3; do
  [ -e scan.done.$r ] && continue
  cap taskset -c $CPU /usr/bin/time -f "binary scan run $r: %e s wall, %U s user, %S s system, peak %M KB" $KEBAB_BIN scan -i $KBB -o pm.r.bin -l 40 -s -t 1 --binary-endpoints $R 2> scan.r$r.err || die "scan $r"
  tail -1 scan.r$r.err; cmp pm.r.bin pm.real.bin && echo "scan run $r: output identical to the checked pm.bin" || die "scan $r differs"; rm pm.r.bin; touch scan.done.$r
done
mem() { local t=$1 m=$2 tag=$3 a
  case $m in bin) a="--pm=pm.real.bin --pm-bin";; txt) a="--pm=pm.real.tsv";; esac
  cap taskset -c $CPU /usr/bin/time -f "$m t=$t $tag: %e s wall, %U s user, %S s system, peak %M KB" $RB3_TOP mem -t 1 --top=$t -l 40 $a $IDX $R 2> $m.$t.$tag.err > out.mem || die "$m $t $tag"
  tail -1 $m.$t.$tag.err; [ $(sha < out.mem) = ${ESHA[$t]} ] && echo "$m t=$t $tag: output identical to run_abml.sh's" || die "$m $t $tag differs"; rm out.mem
}
for r in 1 2 3; do
  [ -e round.done.$r ] && continue
  echo "== round $r $(date +%T)"
  for t in 1 10; do mem $t bin r$r; mem $t txt r$r; done
  touch round.done.$r
done
for t in 5 20 30; do [ -e once.done.$t ] || { mem $t bin r1; touch once.done.$t; }; done
for r in 1 2 3; do
  [ -e ctl.done.$r ] && continue
  cap taskset -c $CPU /usr/bin/time -f "text --endpoints scan run $r: %e s wall, %U s user, %S s system, peak %M KB" $KEBAB_BIN scan -i $KBB -o pm.r.tsv -l 40 -s -t 1 --endpoints $R 2> ctl.r$r.err || die "ctl $r"
  tail -1 ctl.r$r.err; cmp pm.r.tsv pm.real.tsv && echo "text scan run $r: output identical to the checked pm.tsv" || die "ctl $r differs"; rm pm.r.tsv; touch ctl.done.$r
done
echo "== done $(date '+%F %T')"
