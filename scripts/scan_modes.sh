#!/bin/bash
# KeBaB's scan alone in its two modes, ordinary (--scan-mode prefetch, KeBaB's default and the mode every table
# uses) and skip-ahead (--scan-mode skip), at each L0 in $LS (default 21 40 60 80 100 150), binary endpoints, one
# thread pinned to $CPU in the 11 GB cgroup. KEBAB_SKIP = KeBaB cd2fdf3 + patches/kebab-binary-endpoints-cd2fdf3.patch.
# CHK = a folder with each configuration's untimed output (MODE$L0.bin); every timed output must equal it.
# NR rounds (default 3); in each round every configuration once, the two modes' order alternating by round.
# Times and peaks go to scan_times.tsv (mode, L0, run, wall_s, peak_KB). Resumable: done.* files.
source "$(dirname "$0")/common.sh"; : "${KEBAB_SKIP:?}" "${CHK:?}"
LS=${LS:-"21 40 60 80 100 150"}; NR=${NR:-3}
cd "$WORK" || exit 1
T=$WORK/scan_times.tsv; [ -s $T ] || printf 'mode\tL0\trun\twall_s\tpeak_KB\n' > $T
echo "== start $(date '+%F %T'); up since $(uptime -s); L0 $LS; kebab $(sha256sum < $KEBAB_SKIP | cut -c1-16)"
for r in $(seq 1 $NR); do
  echo "== round $r $(date '+%F %T')"
  [ $((r % 2)) = 1 ] && MODES="prefetch skip" || MODES="skip prefetch"
  for L in $LS; do for m in $MODES; do [ -e done.$m.$L.r$r ] && continue
    cap taskset -c $CPU /usr/bin/time -f "%e %M" -o tm.tmp $KEBAB_SKIP scan -i $KBB -o pm.r.bin -l $L -s -t 1 \
      --binary-endpoints --scan-mode $m $R 2> $m.$L.r$r.err || die "$m L0=$L run $r"
    read w p < tm.tmp; printf '%s\t%s\t%s\t%s\t%s\n' $m $L $r $w $p >> $T; echo "  $m L0=$L run $r: $w s, peak $p KB"
    cmp -s pm.r.bin $CHK/$m$L.bin || die "$m L0=$L run $r output differs"; rm pm.r.bin; touch done.$m.$L.r$r
  done; done
done
echo "== done $(date '+%F %T')"
