#!/bin/bash
# The KeBaB authors' pipeline as released (KeBaB 1.1.0) against ours, interleaved, for L in $LS (default 21 40) and
# tau = 1, 5, 10, 20:
#   theirs (TH): unpatched KeBaB cd2fdf3 (KEBAB_NEW), FASTA output, default scan mode:
#                  kebab scan -i zymo.kbb -o fragL.fa -l L -s -t 1 all.fq
#                then ropebwt3 3.9-r260 (dd8d285) + their ropebwt3_kebab.patch (RB3_T):
#                  ropebwt3 mem -t 1 -T tau -l L zymo.fmd fragL.fa
#   ours (KL):   KeBaB 4bed76f + patches/kebab-binary-endpoints.patch (KEBAB_BIN), binary endpoints:
#                  kebab scan -i zymo.kbb -o pmL.bin -l L -s -t 1 --binary-endpoints all.fq
#                then ropebwt3 r285 + patches/ropebwt3-top.patch (RB3_TOP):
#                  ropebwt3 mem -t 1 --top=tau -l L --pm=pmL.bin --pm-bin zymo.fmd all.fq
# Every run: one thread pinned to $CPU in the 11 GB cgroup. Each scan runs once per round; each total is that
# round's scan plus its search. Checks were made before (untimed): TCHK has their fragL.fa checksums (frag.sha256)
# and their outputs' checksums (TL.tau.sha, each output EXACT by check_topT.py); our outputs' checksums are
# OURS21/chk.KL.tau and OURS40/chk.KA.tau (EXACT by check_top.py), our pseudo-MEM files PM21 and PM40.
# Their FASTA file is too large to keep twice, so their timed scan replaces fragL.fa in TCHK and must match its
# checksum. A timed output of theirs whose bytes differ (e.g. order) is rechecked with check_topT.py instead.
# NR rounds (default 3); the order of theirs and ours alternates by round. Times go to topT_times.tsv
# (row, L, tau, run, wall_s, peak_KB, step). Resumable: done.* files.
source "$(dirname "$0")/common.sh"
: "${KEBAB_NEW:?}" "${RB3_T:?}" "${KEBAB_BIN:?}" "${RB3_TOP:?}" "${TCHK:?}" "${OURS21:?}" "${OURS40:?}" "${PM21:?}" "${PM40:?}" "${REFS:?}"
LS=${LS:-"21 40"}; TS="1 5 10 20"; NR=${NR:-3}
cd "$WORK" || exit 1
T=$WORK/topT_times.tsv; [ -s $T ] || printf 'row\tL\ttau\trun\twall_s\tpeak_KB\tstep\n' > $T
sha() { sha256sum | cut -d' ' -f1; }
tm() {  # ROW L TAU RUN STEP CMD...: stdout to out.tmp
  local row=$1 L=$2 t=$3 r=$4 st=$5; shift 5
  cap taskset -c $CPU /usr/bin/time -f "%e %M" -o tm.tmp "$@" > out.tmp 2> $row.$L.$t.$st.r$r.err || die "$row L=$L t=$t $st run $r"
  read w p < tm.tmp; printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' $row $L $t $r $w $p $st >> $T; echo "  $row L=$L t=$t $st run $r: $w s, peak $p KB"; }
ours_chk() { [ $1 = 21 ] && cat $OURS21/chk.KL.$2 || cat $OURS40/chk.KA.$2; }
pm() { [ $1 = 21 ] && echo $PM21 || echo $PM40; }
scan() { local x=$1 L=$2 r=$3; [ -e done.$x.$L.scan.r$r ] && return
  if [ $x = TH ]; then
    rm -f $TCHK/frag$L.fa
    tm TH $L - $r scan $KEBAB_NEW scan -i $KBB -o $TCHK/frag$L.fa -l $L -s -t 1 $R
    [ "$(sha < $TCHK/frag$L.fa)" = "$(grep " frag$L.fa\$" $TCHK/frag.sha256 | cut -d' ' -f1)" ] || die "TH L=$L scan run $r output differs"
  else
    tm KL $L - $r scan $KEBAB_BIN scan -i $KBB -o pm.r.bin -l $L -s -t 1 --binary-endpoints $R
    cmp -s pm.r.bin $(pm $L) || die "KL L=$L scan run $r output differs"; rm pm.r.bin
  fi; rm -f out.tmp; touch done.$x.$L.scan.r$r; }
search() { local x=$1 L=$2 t=$3 r=$4; [ -e done.$x.$L.$t.r$r ] && return
  if [ $x = TH ]; then
    tm TH $L $t $r mem $RB3_T mem -t 1 -T $t -l $L $IDX $TCHK/frag$L.fa
    if [ "$(sha < out.tmp)" != "$(cat $TCHK/T$L.$t.sha)" ]; then
      python3 -I $S/check_topT.py out.tmp $REFS/c1.top30.zst $WORK/whole.tsv $L $t > TH.$L.$t.r$r.recheck
      grep -q EXACT TH.$L.$t.r$r.recheck || die "TH L=$L t=$t run $r output wrong"; echo "  (bytes differ from the check's; EXACT on recheck)"
    fi
  else
    tm KL $L $t $r mem $RB3_TOP mem -t 1 --top=$t -l $L --pm=$(pm $L) --pm-bin $IDX $R
    [ "$(sha < out.tmp)" = "$(ours_chk $L $t)" ] || die "KL L=$L t=$t run $r output differs"
  fi; rm out.tmp; touch done.$x.$L.$t.r$r; }
[ -s whole.tsv ] || awk 'NR % 4 == 1 {n = substr($1, 2)} NR % 4 == 2 {printf "%s\t0\t%d\n", n, length($0)}' $R > whole.tsv
echo "== start $(date '+%F %T'); up since $(uptime -s); L $LS"
for r in $(seq 1 $NR); do
  echo "== round $r $(date '+%F %T')"
  [ $((r % 2)) = 1 ] && ROWS="TH KL" || ROWS="KL TH"
  for L in $LS; do
    for x in $ROWS; do scan $x $L $r; done
    for t in $TS; do for x in $ROWS; do search $x $L $t $r; done; done
  done
done
echo "== done $(date '+%F %T')"
