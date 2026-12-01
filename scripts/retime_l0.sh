#!/bin/bash
# KeBaB + adaptive BML and adaptive BML alone from a starting threshold L0 (default 21: KeBaB needs L0 > k, so with
# k = 20 the smallest it allows), with the re-timing's binaries: ropebwt3 r285 + patches/ropebwt3-top.patch (RB3_TOP) and KeBaB 4bed76f +
# patches/kebab-binary-endpoints.patch (KEBAB_BIN), the same filter. Rows (each run covers tau = 1, 5, 10, 20):
#   KL  kebab scan -l L0 --binary-endpoints, then mem --top=t -l L0 --pm=pmL0.bin --pm-bin
#   AL  mem --top=t -l L0 --pm=whole.tsv (each whole read its one pseudo-MEM), only if ALONE=1
# Checks first (12 threads): every read's MEM lengths those of the -l 1 reference (check_top.py), each tau.
# Then NR rounds (default 3), interleaved: KL, then AL; each timed output byte-identical to its check's.
# Times and peaks go to times.tsv (row, tau, run, wall_s, peak_KB, step). Resumable: done.* files.
source "$(dirname "$0")/common.sh"; : "${REFS:?}" "${RB3_TOP:?}" "${KEBAB_BIN:?}"
REF=$REFS/c1.top30.zst; TS="1 5 10 20"; NR=${NR:-3}; L0=${L0:-21}; ALONE=${ALONE:-0}
cd "$WORK" || exit 1
sha() { sha256sum | cut -d' ' -f1; }
T=$WORK/times.tsv; [ -s $T ] || printf 'row\ttau\trun\twall_s\tpeak_KB\tstep\n' > $T
args() { case $1 in KL) echo "-l $L0 --pm=pm$L0.bin --pm-bin";; AL) echo "-l $L0 --pm=whole.tsv";; esac; }
ROWS="KL"; [ $ALONE = 1 ] && ROWS="KL AL"
echo "== start $(date '+%F %T'); up since $(uptime -s); L0 = $L0; rows $ROWS; ropebwt3 $(sha256sum < $S/../patches/ropebwt3-top.patch | cut -c1-16)"
# 0. inputs
[ -s whole.tsv ] || awk 'NR % 4 == 1 {n = substr($1, 2)} NR % 4 == 2 {printf "%s\t0\t%d\n", n, length($0)}' $R > whole.tsv
if [ ! -s pm$L0.bin ]; then cap $KEBAB_BIN scan -i $KBB -o pm$L0.bin -l $L0 -s -t 1 --binary-endpoints $R 2> pm$L0.bin.err || die "pm$L0.bin"; fi
# 1. checks
for x in $ROWS; do for t in $TS; do [ -e chk.$x.$t ] && continue
  cap $RB3_TOP mem -t 12 --top=$t $(args $x) $IDX $R 2> chk.$x.$t.err > chk.$x.$t.mem || die "check $x t=$t"
  python3 -I $S/check_top.py chk.$x.$t.mem $REF $R $t > chk.$x.$t.check; tail -1 chk.$x.$t.check
  grep -q EXACT chk.$x.$t.check || die "$x t=$t not exact"
  sha < chk.$x.$t.mem > chk.$x.$t; rm chk.$x.$t.mem; echo "$x t = $t: exact (each read's MEM lengths those of the -l 1 reference)"; done; done
# 2. timings
tm() {  # ROW TAU RUN STEP CMD...: timed on CPU $CPU in the cgroup; stdout to out.tmp
  local row=$1 t=$2 r=$3 st=$4; shift 4
  cap taskset -c $CPU /usr/bin/time -f "%e %M" -o tm.tmp "$@" > out.tmp 2> $row.$t.$st.r$r.err || die "$row t=$t $st run $r"
  read w p < tm.tmp; printf '%s\t%s\t%s\t%s\t%s\t%s\n' $row $t $r $w $p $st >> $T; echo "  $row t=$t $st run $r: $w s, peak $p KB"; }
topk() { local x=$1 r=$2 t
  for t in $TS; do [ -e done.$x.$t.r$r ] && continue
    tm $x $t $r mem $RB3_TOP mem -t 1 --top=$t $(args $x) $IDX $R
    [ $(sha < out.tmp) = $(cat chk.$x.$t) ] || die "$x t=$t run $r output differs"; rm out.tmp; touch done.$x.$t.r$r; done; }
for r in $(seq 1 $NR); do
  echo "== round $r $(date '+%F %T')"
  if [ ! -e done.KL.scan.r$r ]; then
    cap taskset -c $CPU /usr/bin/time -f "%e %M" -o tm.tmp $KEBAB_BIN scan -i $KBB -o pm.r.bin -l $L0 -s -t 1 --binary-endpoints $R 2> KL.-.scan.r$r.err || die "KL scan $r"
    read w p < tm.tmp; printf 'KL\t-\t%s\t%s\t%s\tscan\n' $r $w $p >> $T; echo "  KL scan run $r: $w s, peak $p KB"
    cmp -s pm.r.bin pm$L0.bin || die "KL scan $r output differs"; rm pm.r.bin; touch done.KL.scan.r$r
  fi
  topk KL $r
  [ $ALONE = 1 ] && topk AL $r
done
echo "== done $(date '+%F %T')"
