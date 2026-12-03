#!/bin/bash
# The ladder (revised request of 2026-12-03): KeBaB exactly as released (cd2fdf3, 1.1.0, FASTA output sorted with
# -s), our ideas only in ropebwt3. Rungs 2 to 7 at L = 40, tau = 1, 5, 10, 20; from rung 6 on, the tau longest MEMs
# of length >= 21, and a read with fewer is flagged (no whole-read search).
#   MODE=check  every step once, untimed (ropebwt3 with TH threads, default 12; KeBaB always -t 1); records each
#               output's checksum in CK and runs the checks.
#   MODE=time   NR interleaved rounds (default 3), every step one thread pinned to $CPU in the 11 GB cgroup, every
#               output compared with CK's checksum. Times go to ladder_times.tsv (rung, tau, run, step, wall_s,
#               peak_KB). Resumable: done.* files.
# A rung's total for one round is the sum of its steps; the scans and rung 7's sample are shared by every tau.
#   scans     F: ordinary (prefetch) scan, -l 40 -s, FASTA (rung 2)
#             S: --scan-mode skip, -l 40 -s, FASTA (rungs 3 to 6); byte-identical to F
#   rungs 2,3 F or S + unmodified ropebwt3 r285 (RB3) mem -l 40 on the FASTA; F and S are the same bytes, so the
#             search is run once per round on S.fa and counts for both
#   rung 4    S + the authors' ropebwt3 r260 + ropebwt3_kebab.patch (RB3_T): mem -T tau -l 40 S.fa
#   rung 4'   S + RB3N --top=tau -l 40 --pm=S.fa --pm-only --no-raise (reads the FASTA headers; sequences from the reads)
#   rung 5    S + RB3N --top=tau -l 40 --pm=S.fa --pm-only
#   rung 6    rung 5, then split (ladder_split.py, seqtk subseq), the short reads through the ordinary scan at 21
#             (-l 21 -s) and RB3N --top=tau -l 21 --pm --pm-only; reads still short are flagged
#   rung 7    a sample of NS = 5,000 reads (seed 20261203) through rung 6's pipeline (its skip-ahead scan at 40
#             shared by every tau); L0 = the largest length that works for 90% of the sampled reads
#             (ladder_level.py); then all the reads through the same pipeline from L0 (skip-ahead scan at L0,
#             --pm-only, split, 21). Every read is run, the sample included, instead of copying the reads without it.
#   side note (round 1 only, tau in $TW, default 1 20): rung 7's flagged reads searched whole from L = 1
#             (RB3N --top=tau -l 1)
# Needs: DATA WORK (common.sh), KEBAB_NEW (cd2fdf3), RB3 (unmodified r285), RB3_T, RB3N (r285 + ropebwt3-top.patch +
# ropebwt3-ladder-on-top.patch), CK, REFS; CHKBML (checksum of BML's output on the pseudo-MEMs, or '' to record it).
source "$(dirname "$0")/common.sh"
: "${MODE:?}" "${KEBAB_NEW:?}" "${RB3:?}" "${RB3_T:?}" "${RB3N:?}" "${CK:?}" "${REFS:?}"
TS=${TS:-"1 5 10 20"}; TW=${TW:-"1 20"}; NR=${NR:-3}; TH=${TH:-12}; NS=${NS:-5000}; SEED=${SEED:-20261203}; Q=${Q:-0.9}
cd "$WORK" || exit 1; mkdir -p "$CK"
if [ ! -s whole.tsv ]; then
  if [ "$(head -c1 $R)" = @ ]; then awk 'NR % 4 == 1 {n = substr($1, 2)} NR % 4 == 2 {printf "%s\t0\t%d\n", n, length($0)}' $R > whole.tsv
  else awk '/^>/ {if (n != "") printf "%s\t0\t%d\n", n, l; n = substr($1, 2); l = 0; next} {l += length($0)} END {if (n != "") printf "%s\t0\t%d\n", n, l}' $R > whole.tsv; fi
fi
T=$WORK/ladder_times.tsv; [ $MODE = time ] && { [ -s $T ] || printf 'rung\ttau\trun\tstep\twall_s\tpeak_KB\n' > $T; }
sha() { sha256sum < "$1" | cut -d' ' -f1; }
r=0
# st RUNG TAU STEP OUTFILE CMD...: CMD with stdout to OUTFILE ('-' for none); in time mode timed and pinned
st() { local g=$1 t=$2 s=$3 o=$4; shift 4; [ "$o" = - ] && o=/dev/null
  if [ $MODE = time ]; then
    cap taskset -c $CPU /usr/bin/time -f "%e %M" -o tm.tmp "$@" > $o 2> $g.$t.$s.r$r.err || die "rung $g tau $t $s run $r"
    read w p < tm.tmp; printf '%s\t%s\t%s\t%s\t%s\t%s\n' $g $t $r $s $w $p >> $T; echo "  rung $g tau=$t $s run $r: $w s, peak $p KB"
  else cap "$@" > $o 2> $g.$t.$s.chk.err || die "check: rung $g tau $t $s"; echo "  check: rung $g tau=$t $s done $(date +%T)"; fi; }
# same NAME FILE: in check mode record FILE's checksum as NAME; in time mode FILE must have it
same() { if [ $MODE = check ]; then sha $2 > $CK/$1.sha; else [ "$(sha $2)" = "$(cat $CK/$1.sha)" ] || die "$1 run $r differs from the check"; fi; }
thr() { [ $MODE = time ] && echo 1 || echo $TH; }
done_() { [ $MODE = time ] && [ -e done.$1.r$r ]; }
mark() { [ $MODE = time ] && touch done.$1.r$r; true; }

scanF() { done_ F && return; st 2 - scan - $KEBAB_NEW scan -i $KBB -o F.fa -l 40 -s -t 1 $R; same F.fa F.fa
  [ $MODE = check ] && [ -n "${CHKFA:-}" ] && { [ "$(sha F.fa)" = "$CHKFA" ] && echo "F.fa equals rung 2's earlier FASTA" || die "F.fa differs from rung 2's earlier FASTA"; }
  rm F.fa; mark F; }
scanS() { done_ S && [ -s S.fa ] && return; st 3 - scan - $KEBAB_NEW scan -i $KBB -o S.fa -l 40 -s -t 1 --scan-mode skip $R
  [ "$(sha S.fa)" = "$(cat $CK/F.fa.sha)" ] || die "S.fa (skip-ahead) differs from F.fa (ordinary)"; mark S; }
bml() { done_ bml && return   # rungs 2 and 3's search: unmodified mem -l 40 on the pseudo-MEMs, output through sha256sum
  if [ $MODE = time ]; then
    cap bash -c "taskset -c $CPU /usr/bin/time -f '%e %M' -o tm.tmp $RB3 mem -t 1 -l 40 $IDX S.fa 2> 23.-.mem.r$r.err | taskset -c $((CPU + 1)) sha256sum > bml.sha" || die "bml run $r"
    read w p < tm.tmp; printf '23\t-\t%s\tmem\t%s\t%s\n' $r $w $p >> $T; echo "  rungs 2/3 mem run $r: $w s, peak $p KB"
  else cap bash -c "$RB3 mem -t $TH -l 40 $IDX S.fa 2> 23.-.mem.chk.err | sha256sum > bml.sha" || die "check: bml"; fi
  cut -d' ' -f1 bml.sha > bml.sha1; mv bml.sha1 bml.sha; same bml bml.sha; mark bml; }
r4() { done_ 4.$1 && return; st 4 $1 mem out.tmp $RB3_T mem -t $(thr) -T $1 -l 40 $IDX S.fa; same 4.$1 out.tmp
  [ $MODE = check ] && mv out.tmp c4.$1 || rm out.tmp; mark 4.$1; }
r4p() { done_ 4p.$1 && return; st 4p $1 mem out.tmp $RB3N mem -t $(thr) --top=$1 -l 40 --pm=S.fa --pm-only --no-raise $IDX $R
  same 4p.$1 out.tmp; [ $MODE = check ] && mv out.tmp c4p.$1 || rm out.tmp; mark 4p.$1; }
# tier NAME TAU RUNG IN NAMES READS: split IN (a --pm-only output) into final lines and short reads, then the short
# reads through the ordinary scan at 21 and --pm-only at 21; writes pass$NAME.$t, short$NAME.$t, B$NAME.$t
tier() { local n=$1 t=$2 g=$3 in=$4 names=$5 reads=$6
  st $g $t ${n}split - python3 -I $S/ladder_split.py $in $names $t short$n.$t pass$n.$t
  st $g $t ${n}subseq f$n.$t.fq seqtk subseq $reads short$n.$t
  st $g $t ${n}scan21 - $KEBAB_NEW scan -i $KBB -o f$n.$t.fa -l 21 -s -t 1 f$n.$t.fq
  st $g $t ${n}mem21 B$n.$t $RB3N mem -t $(thr) --top=$t -l 21 --pm=f$n.$t.fa --pm-only $IDX f$n.$t.fq
  rm f$n.$t.fq f$n.$t.fa; }
r56() { local t=$1
  if ! done_ 5.$t; then st 5 $t mem A.$t $RB3N mem -t $(thr) --top=$t -l 40 --pm=S.fa --pm-only $IDX $R; same 5.$t A.$t; mark 5.$t; fi
  done_ 6.$t && { rm -f A.$t; return; }
  tier 6 $t 6 A.$t whole.tsv $R; same 6pass.$t pass6.$t; same 6B.$t B6.$t
  [ $MODE = check ] && mv A.$t c5.$t || rm A.$t pass6.$t B6.$t short6.$t; mark 6.$t; }
r7s() { done_ 7s && [ -s s7.fa ] && return
  st 7 - sample s7.names python3 -I $S/ladder_sample.py whole.tsv $NS $SEED
  st 7 - subseq s7.fq seqtk subseq $R s7.names
  st 7 - scan40 - $KEBAB_NEW scan -i $KBB -o s7.fa -l 40 -s -t 1 --scan-mode skip s7.fq
  same 7names s7.names; same 7s.fa s7.fa; mark 7s; }
r7() { local t=$1 L0; done_ 7.$t && return
  st 7 $t smem40 sA.$t $RB3N mem -t $(thr) --top=$t -l 40 --pm=s7.fa --pm-only $IDX s7.fq
  tier s $t 7 sA.$t s7.names s7.fq
  st 7 $t level L0.$t python3 -I $S/ladder_level.py passs.$t,Bs.$t s7.names $t $Q
  L0=$(cat L0.$t); same 7L0.$t L0.$t; echo "  tau=$t: L0 = $L0"
  st 7 $t scanL0 - $KEBAB_NEW scan -i $KBB -o m.$t.fa -l $L0 -s -t 1 --scan-mode skip $R
  st 7 $t memL0 MA.$t $RB3N mem -t $(thr) --top=$t -l $L0 --pm=m.$t.fa --pm-only $IDX $R
  tier 7 $t 7 MA.$t whole.tsv $R; same 7pass.$t pass7.$t; same 7B.$t B7.$t
  if [ $r -le 1 ] && [[ " $TW " == *" $t "* ]] && ! done_ w.$t; then   # side note: the flagged reads searched whole
    st w $t split - python3 -I $S/ladder_split.py B7.$t short7.$t $t shortw.$t passw.$t
    st w $t subseq fw.$t.fq seqtk subseq $R shortw.$t
    st w $t mem1 W.$t $RB3N mem -t $(thr) --top=$t -l 1 $IDX fw.$t.fq
    same w.$t W.$t; rm fw.$t.fq; [ $MODE = time ] && rm W.$t passw.$t shortw.$t; mark w.$t
  fi
  rm -f sA.$t passs.$t shorts.$t Bs.$t m.$t.fa; [ $MODE = time ] && rm MA.$t pass7.$t B7.$t short7.$t; mark 7.$t; }

echo "== $MODE start $(date '+%F %T'); up since $(uptime -s); reads $R; ropebwt3 $(sha256sum < $RB3N | cut -c1-16)"
if [ $MODE = check ]; then
  scanF; scanS; bml; r7s
  [ -n "${CHKBML:-}" ] && { [ "$(cat bml.sha)" = "$CHKBML" ] && echo "rungs 2/3: BML's output equals rung 2's earlier output (chk.KB)" || echo "rungs 2/3: BML's output DIFFERS from chk.KB"; }
  for t in $TS; do r4 $t; r4p $t; r56 $t; r7 $t; done
  echo "== checks $(date +%T)"
  for t in $TS; do
    cmp -s c4p.$t c5.$t && echo "rung 4' = rung 5 at tau $t (byte-identical)" || echo "rung 4' DIFFERS from rung 5 at tau $t"
    python3 -I $S/check_topT.py c4.$t $REFS/c1.top30.zst whole.tsv 40 $t | tail -1
    python3 -I $S/check_ladder.py c5.$t $REFS/c1.top30.zst whole.tsv $t 40
    python3 -I $S/check_ladder.py pass6.$t,B6.$t $REFS/c1.top30.zst whole.tsv $t 21
    python3 -I $S/check_ladder.py pass7.$t,B7.$t $REFS/c1.top30.zst whole.tsv $t 21
    [ -s W.$t ] && python3 -I $S/check_ladder.py pass7.$t,passw.$t,W.$t $REFS/c1.top30.zst whole.tsv $t 0
    echo "tau $t: rung 6: at 40, $(python3 -I $S/ladder_split.py c5.$t whole.tsv $t /dev/null /dev/null 2>&1); at 21, $(python3 -I $S/ladder_split.py B6.$t short6.$t $t /dev/null /dev/null 2>&1)"
    echo "tau $t: rung 7: L0 $(cat L0.$t); at L0, $(python3 -I $S/ladder_split.py MA.$t whole.tsv $t /dev/null /dev/null 2>&1 || echo -); at 21, $(python3 -I $S/ladder_split.py B7.$t short7.$t $t /dev/null /dev/null 2>&1)"
  done
else
  for r in $(seq 1 $NR); do
    echo "== round $r $(date '+%F %T')"
    if [ $((r % 2)) = 1 ]; then scanF; scanS; bml; r7s; else r7s; scanS; bml; scanF; fi
    for t in $TS; do
      if [ $((r % 2)) = 1 ]; then r4 $t; r4p $t; r56 $t; r7 $t; else r7 $t; r56 $t; r4p $t; r4 $t; fi
    done
    rm -f S.fa s7.fa s7.fq s7.names
  done
fi
echo "== done $(date '+%F %T')"
