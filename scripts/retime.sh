#!/bin/bash
# Re-time every row of the table with the final patches, interleaved: ropebwt3 r285 + patches/ropebwt3-top.patch
# (RB3_TOP) and KeBaB 4bed76f + patches/kebab-binary-endpoints.patch (KEBAB_BIN), for every row, including BML and
# KeBaB + BML (without --top, the patched ropebwt3's mem is the unmodified one; run_binary.sh's check 1 shows the
# patched KeBaB's default scan output is the unmodified one's).
# Rows (each "run" of a row covers tau = 1, 5, 10, 20, one process per tau):
#   KA  KeBaB + adaptive BML from L = 40: kebab scan --binary-endpoints, then mem --top=t -l 40 --pm=pm.bin --pm-bin
#   D2  adaptive BML from L = 40: mem --top=t -l 40 --pm=whole.tsv
#   D1  adaptive BML from L = 1: mem --top=t -l 1
#   BML mem -l 40 on the whole reads (zstd on the next CPU, as run_fb_bml.sh)
#   KB  KeBaB + BML: kebab scan -l 40 -s to disk, then mem -l 40 on the pseudo-MEMs (zstd on the next CPU)
# Rounds 1-10: KA in every round; D2, D1, BML and KB in rounds 1-3. Within a round: KA, D2, D1, BML, KB.
# Checks, all before any timing (12 threads, 11 GB cgroup):
#   KA: mem --pm-bin output sha256 = run_binary.sh's (= run_abml.sh's E outputs), t = 1, 5, 10, 20
#   D1, D2: check_top.py against the -l 1 reference (each read's MEM lengths exact)
#   BML: output identical to the earlier timed run's (OLD_BML, run_fb_bml.sh's bml.mem.zst)
#   KB: output identical to the earlier timed run's (OLD_B, run_abml.sh's B.mem.zst)
# Every timed output must be byte-identical to its check's (sha256). Times and peaks go to times.tsv.
# Resumable: finished steps are marked with done.* files.
source "$(dirname "$0")/common.sh"; : "${REFS:?}" "${RB3_TOP:?}" "${KEBAB_BIN:?}" "${OLD_BML:?}" "${OLD_B:?}"
REF=$REFS/c1.top30.zst; TS="1 5 10 20"; NR=${NR:-10}; NR3=${NR3:-3}
declare -A ESHA=([1]=a2ed6d9ab70113a73d15fcf4b3000f4dcebdb820cb32aa48356c411ac3b11381 [5]=01b5f888857eea16c513410fbd789f484b46230d98094f8d1de8911e63c30ed7
  [10]=fad6eaf4d85d353a7c8542c54c3594a3e691d7240a3668b806ab3c14b1d7f35f [20]=e058a6d4c09c340576a8e704f1b85b20ac74e31ad75a824b53bc433c5f7f4092)
cd "$WORK" || exit 1
sha() { sha256sum | cut -d' ' -f1; }
T=$WORK/times.tsv; [ -s $T ] || printf 'row\ttau\trun\twall_s\tpeak_KB\tstep\n' > $T
args() { case $1 in KA) echo "-l 40 --pm=pm.bin --pm-bin";; D2) echo "-l 40 --pm=whole.tsv";; D1) echo "-l 1";; esac; }
echo "== start $(date '+%F %T'); up since $(uptime -s); ropebwt3 $(sha256sum < $S/../patches/ropebwt3-top.patch | cut -c1-16), $($RB3_TOP version)"
# 0. inputs
[ -s whole.tsv ] || awk 'NR % 4 == 1 {n = substr($1, 2)} NR % 4 == 2 {printf "%s\t0\t%d\n", n, length($0)}' $R > whole.tsv
if [ ! -s pm.bin ]; then cap $KEBAB_BIN scan -i $KBB -o pm.bin -l 40 -s -t 1 --binary-endpoints $R 2> pm.bin.err || die "pm.bin"; fi
# 1. checks
if [ ! -e checks.done ]; then
  for t in $TS; do
    [ -e chk.KA.$t ] || { h=$(cap $RB3_TOP mem -t 12 --top=$t $(args KA) $IDX $R 2> chk.KA.$t.err | sha) || die "check KA t=$t"
      [ $h = ${ESHA[$t]} ] || die "KA t=$t: $h, expected ${ESHA[$t]}"; echo $h > chk.KA.$t; echo "KA t = $t: identical to the earlier timed runs' output"; }
    for x in D2 D1; do [ -e chk.$x.$t ] && continue
      cap $RB3_TOP mem -t 12 --top=$t $(args $x) $IDX $R 2> chk.$x.$t.err > chk.$x.$t.mem || die "check $x t=$t"
      python3 -I $S/check_top.py chk.$x.$t.mem $REF $R $t > chk.$x.$t.check; tail -1 chk.$x.$t.check
      grep -q EXACT chk.$x.$t.check || die "$x t=$t not exact"
      sha < chk.$x.$t.mem > chk.$x.$t; rm chk.$x.$t.mem; echo "$x t = $t: exact (each read's MEM lengths those of the -l 1 reference)"; done
  done
  [ -e chk.BML ] || { a=$(zstd -dc $OLD_BML | sha); h=$(cap $RB3_TOP mem -t 12 -l 40 $IDX $R 2> chk.BML.err | sha) || die "check BML"
    [ $h = $a ] || die "BML: $h, earlier $a"; echo $h > chk.BML; echo "BML: identical to the earlier timed run's output"; }
  [ -e chk.KB ] || { cap $KEBAB_BIN scan -i $KBB -o B.fa -l 40 -s -t 1 $R 2> chk.KB.scan.err || die "check KB scan"
    sha < B.fa > chk.KB.fa; a=$(zstd -dc $OLD_B | sha); h=$(cap $RB3_TOP mem -t 12 -l 40 $IDX B.fa 2> chk.KB.err | sha) || die "check KB"
    rm B.fa; [ $h = $a ] || die "KB: $h, earlier $a"; echo $h > chk.KB; echo "KB: identical to the earlier timed run's output"; }
  touch checks.done
fi
# 2. timings
tm() {  # ROW TAU RUN STEP CMD...: timed on CPU $CPU in the cgroup; stdout to out.tmp
  local row=$1 t=$2 r=$3 st=$4; shift 4
  cap taskset -c $CPU /usr/bin/time -f "%e %M" -o tm.tmp "$@" > out.tmp 2> $row.$t.$st.r$r.err || die "$row t=$t $st run $r"
  read w p < tm.tmp; printf '%s\t%s\t%s\t%s\t%s\t%s\n' $row $t $r $w $p $st >> $T; echo "  $row t=$t $st run $r: $w s, peak $p KB"; }
topk() { local x=$1 r=$2 t
  for t in $TS; do [ -e done.$x.$t.r$r ] && continue
    tm $x $t $r mem $RB3_TOP mem -t 1 --top=$t $(args $x) $IDX $R
    [ $(sha < out.tmp) = $(cat chk.$x.$t) ] || die "$x t=$t run $r output differs"; rm out.tmp; touch done.$x.$t.r$r; done; }
zmem() {  # ROW RUN INPUT: mem -l 40 | zstd on the next CPU, as run_fb_bml.sh
  local row=$1 r=$2 in=$3
  cap bash -c "taskset -c $CPU /usr/bin/time -f '%e %M' -o tm.tmp $RB3_TOP mem -t 1 -l 40 $IDX $in 2> $row.-.mem.r$r.err | taskset -c $((CPU + 1)) zstd -q -T1 > out.zst" || die "$row run $r"
  read w p < tm.tmp; printf '%s\t-\t%s\t%s\t%s\tmem\n' $row $r $w $p >> $T; echo "  $row mem run $r: $w s, peak $p KB"
  [ $(zstd -dc out.zst | sha) = $(cat chk.$row) ] || die "$row run $r output differs"; rm out.zst; }
for r in $(seq 1 $NR); do
  echo "== round $r $(date '+%F %T')"
  if [ ! -e done.KA.scan.r$r ]; then
    cap taskset -c $CPU /usr/bin/time -f "%e %M" -o tm.tmp $KEBAB_BIN scan -i $KBB -o pm.r.bin -l 40 -s -t 1 --binary-endpoints $R 2> KA.-.scan.r$r.err || die "KA scan $r"
    read w p < tm.tmp; printf 'KA\t-\t%s\t%s\t%s\tscan\n' $r $w $p >> $T; echo "  KA scan run $r: $w s, peak $p KB"
    cmp -s pm.r.bin pm.bin || die "KA scan $r output differs"; rm pm.r.bin; touch done.KA.scan.r$r
  fi
  topk KA $r
  [ $r -le $NR3 ] || continue
  topk D2 $r; topk D1 $r
  [ -e done.BML.r$r ] || { zmem BML $r $R; touch done.BML.r$r; }
  if [ ! -e done.KB.r$r ]; then
    [ -e done.KB.scan.r$r ] || { cap taskset -c $CPU /usr/bin/time -f "%e %M" -o tm.tmp $KEBAB_BIN scan -i $KBB -o B.fa -l 40 -s -t 1 $R 2> KB.-.scan.r$r.err || die "KB scan $r"
      read w p < tm.tmp; printf 'KB\t-\t%s\t%s\t%s\tscan\n' $r $w $p >> $T; echo "  KB scan run $r: $w s, peak $p KB"
      [ $(sha < B.fa) = $(cat chk.KB.fa) ] || die "KB scan $r output differs"; touch done.KB.scan.r$r; }
    zmem KB $r B.fa; rm B.fa; touch done.KB.r$r
  fi
done
echo "== done $(date '+%F %T')"
