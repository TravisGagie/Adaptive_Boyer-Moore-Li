#!/bin/bash
# Re-time the two baselines that need no patch, as the unmodified tools run them: unmodified ropebwt3 3.10-r285
# (b408339, RB3) and unpatched KeBaB 4bed76f (KEBAB), interleaved, three rounds (NR):
#   BML  mem -l 40 on the whole reads (zstd on the next CPU, as run_fb_bml.sh)
#   KB   KeBaB + BML: kebab scan -l 40 -s to disk, then mem -l 40 on the pseudo-MEMs (zstd on the next CPU)
# Each timed output must be byte-identical to the earlier timed runs' (results/retime/chk.BML, chk.KB, and the
# scan's chk.KB.fa; retime.sh checked those against run_fb_bml.sh's and run_abml.sh's outputs).
# Times and peaks go to times.tsv (row, tau, run, wall_s, peak_KB, step). Resumable: done.* files.
source "$(dirname "$0")/common.sh"; : "${RB3:?}" "${KEBAB:?}"
C=$S/../results/retime; NR=${NR:-3}
cd "$WORK" || exit 1
sha() { sha256sum | cut -d' ' -f1; }
T=$WORK/times.tsv; [ -s $T ] || printf 'row\ttau\trun\twall_s\tpeak_KB\tstep\n' > $T
echo "== start $(date '+%F %T'); up since $(uptime -s); ropebwt3 $($RB3 version) $(sha256sum < $RB3 | cut -c1-16), kebab $(sha256sum < $KEBAB | cut -c1-16)"
zmem() {  # ROW RUN INPUT: mem -l 40 | zstd on the next CPU
  local row=$1 r=$2 in=$3
  cap bash -c "taskset -c $CPU /usr/bin/time -f '%e %M' -o tm.tmp $RB3 mem -t 1 -l 40 $IDX $in 2> $row.-.mem.r$r.err | taskset -c $((CPU + 1)) zstd -q -T1 > out.zst" || die "$row run $r"
  read w p < tm.tmp; printf '%s\t-\t%s\t%s\t%s\tmem\n' $row $r $w $p >> $T; echo "  $row mem run $r: $w s, peak $p KB"
  [ $(zstd -dc out.zst | sha) = $(cat $C/chk.$row) ] || die "$row run $r output differs"; rm out.zst; }
for r in $(seq 1 $NR); do
  echo "== round $r $(date '+%F %T')"
  [ -e done.BML.r$r ] || { zmem BML $r $R; touch done.BML.r$r; }
  if [ ! -e done.KB.r$r ]; then
    [ -e done.KB.scan.r$r ] || { cap taskset -c $CPU /usr/bin/time -f "%e %M" -o tm.tmp $KEBAB scan -i $KBB -o B.fa -l 40 -s -t 1 $R 2> KB.-.scan.r$r.err || die "KB scan $r"
      read w p < tm.tmp; printf 'KB\t-\t%s\t%s\t%s\tscan\n' $r $w $p >> $T; echo "  KB scan run $r: $w s, peak $p KB"
      [ $(sha < B.fa) = $(cat $C/chk.KB.fa) ] || die "KB scan $r output differs"; touch done.KB.scan.r$r; }
    zmem KB $r B.fa; rm B.fa; touch done.KB.r$r
  fi
done
echo "== done $(date '+%F %T')"
