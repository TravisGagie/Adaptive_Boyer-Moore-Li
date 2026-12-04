#!/bin/bash
# The short ladder (final request of 2026-12-03): rungs 3 to 7 at L = 40, tau = 1, 5, 10, 20. KeBaB is the released
# cd2fdf3 (1.1.0), FASTA output sorted with -s; our ropebwt3 reads that FASTA's headers (ropebwt3-ladder-on-top.patch).
# Rungs 5 to 7 give the exact tau longest MEMs of every read.
#   MODE=check  every step once, untimed (ropebwt3 with TH threads, default 12; KeBaB always -t 1); records each
#               output's checksum in CK and runs the checks.
#   MODE=time   NR interleaved rounds (default 3), every step one thread pinned to $CPU in the 11 GB cgroup, every
#               output compared with CK's checksum. Times go to ladder_times.tsv (rung, tau, run, step, wall_s,
#               peak_KB). Resumable: done.* files.
# A rung's total for one round is the sum of its steps; the scan S and rung 7's sample are shared by every tau.
#   scan      S: --scan-mode skip, -l 40 -s, FASTA (rungs 3 to 6); must equal rung 2's FASTA (CHKFA)
#   rung 3    S + unmodified ropebwt3 r285 (RB3) mem -l 40 S.fa (output through sha256sum; must equal CHKBML)
#   rung 4    S + the authors' ropebwt3 r260 + ropebwt3_kebab.patch (RB3_T): mem -T tau -l 40 S.fa
#   rung 5    S + RB3N --top=tau -l 40 --pm=S.fa (whole-read fall-back from L = 1)
#   rung 6    S + RB3N --top=tau -l 40 --pm=S.fa --pm-only, then split (ladder_split.py, seqtk subseq), the short
#             reads through the ordinary scan at 21 (-l 21 -s) and RB3N --top=tau -l 21 --pm (whole-read fall-back)
#   rung 7    a sample of NS = 5,000 reads (seed 20261203) through rung 6's pipeline (its skip-ahead scan at 40
#             shared by every tau); L0 = the largest length that works for 90% of the sampled reads
#             (ladder_level.py); then all the reads through the same pipeline from L0 (skip-ahead scan at L0,
#             --pm-only, split, 21 with fall-back). Every read is run, the sample included, instead of copying the
#             23 GB of reads without it.
#   rung 8    (request of 2026-12-04) rung 7 without the extra passes over the reads: the sample is read by seeking
#             to its records (ladder_sample_idx.py, with the record index FQIDX made once by ladder_fqidx.py; the
#             same reads as rung 7's sample), and each --pm-only level writes its short reads itself (RB3S
#             --short-out) for the level at 21, which runs on that small file with the whole-read fall-back. No split
#             and no seqtk. RUNGS=8 runs rung 8 alone; its outputs must equal rung 7's (CK7).
#             SAMPLER=rej (request of 2026-12-04, later): the sample is drawn by rejection from random byte offsets
#             (ladder_sample_rej.py, LMIN bytes), with no index and no pass; its L0 differ from rung 7's, so its
#             outputs are checked like the other rungs' (checksums recorded in CK by MODE=check). No builds.
# Needs: DATA WORK (common.sh), KEBAB_NEW (cd2fdf3), RB3 (unmodified r285), RB3_T, RB3N (r285 + ropebwt3-top.patch +
# ropebwt3-ladder-on-top.patch), CK, REFS, CHKFA, CHKBML, OURS40 (chk.KA.tau: rung 5's output with the ordinary scan).
source "$(dirname "$0")/common.sh"
: "${MODE:?}" "${KEBAB_NEW:?}" "${RB3:?}" "${RB3_T:?}" "${RB3N:?}" "${CK:?}" "${REFS:?}" "${CHKFA:?}" "${CHKBML:?}" "${OURS40:?}"
RUNGS=${RUNGS:-"3 4 5 6 7"}; TS=${TS:-"1 5 10 20"}; NR=${NR:-3}; TH=${TH:-12}; NS=${NS:-5000}; SEED=${SEED:-20261203}; Q=${Q:-0.9}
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

scanS() { done_ S && [ -s S.fa ] && return; st 3 - scan - $KEBAB_NEW scan -i $KBB -o S.fa -l 40 -s -t 1 --scan-mode skip $R
  [ "$(sha S.fa)" = "$CHKFA" ] || die "S.fa (skip-ahead) differs from rung 2's FASTA"; mark S; }
bml() { done_ bml && return   # rungs 2 and 3's search: unmodified mem -l 40 on the pseudo-MEMs, output through sha256sum
  if [ $MODE = time ]; then
    cap bash -c "taskset -c $CPU /usr/bin/time -f '%e %M' -o tm.tmp $RB3 mem -t 1 -l 40 $IDX S.fa 2> 3.-.mem.r$r.err | taskset -c $((CPU + 1)) sha256sum > bml.sha" || die "bml run $r"
    read w p < tm.tmp; printf '3\t-\t%s\tmem\t%s\t%s\n' $r $w $p >> $T; echo "  rung 3 mem run $r: $w s, peak $p KB"
  else cap bash -c "$RB3 mem -t $TH -l 40 $IDX S.fa 2> 3.-.mem.chk.err | sha256sum > bml.sha" || die "check: bml"; fi
  [ "$(cut -d' ' -f1 bml.sha)" = "$CHKBML" ] || die "rung 3's output differs from BML's (chk.KB) in run $r"; mark bml; }
r4() { done_ 4.$1 && return; st 4 $1 mem out.tmp $RB3_T mem -t $(thr) -T $1 -l 40 $IDX S.fa; same 4.$1 out.tmp
  [ $MODE = check ] && mv out.tmp c4.$1 || rm out.tmp; mark 4.$1; }
# tier NAME TAU RUNG IN NAMES READS: split IN (a --pm-only output) into final lines and short reads, then the short
# reads through the ordinary scan at 21 and --top at 21 with the whole-read fall-back; writes pass$NAME.$t, short$NAME.$t, B$NAME.$t
tier() { local n=$1 t=$2 g=$3 in=$4 names=$5 reads=$6
  st $g $t ${n}split - python3 -I $S/ladder_split.py $in $names $t short$n.$t pass$n.$t
  st $g $t ${n}subseq f$n.$t.fq seqtk subseq $reads short$n.$t
  st $g $t ${n}scan21 - $KEBAB_NEW scan -i $KBB -o f$n.$t.fa -l 21 -s -t 1 f$n.$t.fq
  st $g $t ${n}mem21 B$n.$t $RB3N mem -t $(thr) --top=$t -l 21 --pm=f$n.$t.fa $IDX f$n.$t.fq
  rm f$n.$t.fq f$n.$t.fa; }
r5() { done_ 5.$1 && return; st 5 $1 mem out.tmp $RB3N mem -t $(thr) --top=$1 -l 40 --pm=S.fa $IDX $R
  [ "$(sha out.tmp)" = "$(cat $OURS40/chk.KA.$1)" ] || die "rung 5 tau $1 differs from chk.KA.$1 (the same with the ordinary scan)"; rm out.tmp; mark 5.$1; }
r6() { local t=$1; done_ 6.$t && return
  st 6 $t mem40 A.$t $RB3N mem -t $(thr) --top=$t -l 40 --pm=S.fa --pm-only $IDX $R
  tier 6 $t 6 A.$t whole.tsv $R; same 6pass.$t pass6.$t; same 6B.$t B6.$t
  rm A.$t; [ $MODE = time ] && rm pass6.$t B6.$t short6.$t; mark 6.$t; }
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
  rm -f sA.$t passs.$t shorts.$t Bs.$t m.$t.fa MA.$t; [ $MODE = time ] && rm pass7.$t B7.$t short7.$t; mark 7.$t; }
# ck8 KEY FILE: rung 8's FILE must equal rung 7's output KEY (CK7); with SAMPLER=rej, its own check run's (CK)
ck8() { if [ "$SAMPLER" = rej ]; then same 8r.$1 $2; else [ "$(sha $2)" = "$(cat $CK7/7$1.sha)" ] || die "rung 8's $2 differs from rung 7's (run $r)"; fi; }
r8s() { done_ 8s && [ -s s8.fa ] && return
  if [ "$SAMPLER" = rej ]; then st 8 - sample s8.fq python3 -I $S/ladder_sample_rej.py $R $NS $SEED ${LMIN:?} s8.names
  else st 8 - sample s8.fq python3 -I $S/ladder_sample_idx.py $R $FQIDX $NS $SEED s8.names; fi
  st 8 - scan40 - $KEBAB_NEW scan -i $KBB -o s8.fa -l 40 -s -t 1 --scan-mode skip s8.fq
  ck8 names s8.names; ck8 s.fa s8.fa; mark 8s; }
# builds: each round, rung 8's record index and rung 7's read list (whole.tsv), each once, timed and compared with
# the files used (FQIDX, whole.tsv); reported apart from the rungs (request of 2026-12-04)
builds() { done_ builds && return
  st 8 - fqidx - python3 -I $S/ladder_fqidx.py $R fqidx.tmp
  [ "$(sha fqidx.tmp)" = "$(sha $FQIDX)" ] || die "the record index built in run $r differs from FQIDX"
  st 7 - readlist readlist.tmp awk 'NR % 4 == 1 {n = substr($1, 2)} NR % 4 == 2 {printf "%s\t0\t%d\n", n, length($0)}' $R
  [ "$(sha readlist.tmp)" = "$(sha whole.tsv)" ] || die "the read list built in run $r differs from whole.tsv"
  rm fqidx.tmp readlist.tmp; mark builds; }
r8() { local t=$1 L0; done_ 8.$t && return
  st 8 $t smem40 passs8.$t $RB3S mem -t $(thr) --top=$t -l 40 --pm=s8.fa --pm-only --short-out=shorts8.$t.fa $IDX s8.fq
  st 8 $t sscan21 - $KEBAB_NEW scan -i $KBB -o fs8.$t.fa -l 21 -s -t 1 shorts8.$t.fa
  st 8 $t smem21 Bs8.$t $RB3S mem -t $(thr) --top=$t -l 21 --pm=fs8.$t.fa $IDX shorts8.$t.fa
  st 8 $t level L0.$t python3 -I $S/ladder_level.py passs8.$t,Bs8.$t s8.names $t $Q
  L0=$(cat L0.$t); ck8 L0.$t L0.$t; echo "  tau=$t: L0 = $L0"
  st 8 $t scanL0 - $KEBAB_NEW scan -i $KBB -o m8.$t.fa -l $L0 -s -t 1 --scan-mode skip $R
  st 8 $t memL0 pass8.$t $RB3S mem -t $(thr) --top=$t -l $L0 --pm=m8.$t.fa --pm-only --short-out=short8.$t.fa $IDX $R
  st 8 $t 8scan21 - $KEBAB_NEW scan -i $KBB -o f8.$t.fa -l 21 -s -t 1 short8.$t.fa
  st 8 $t 8mem21 B8.$t $RB3S mem -t $(thr) --top=$t -l 21 --pm=f8.$t.fa $IDX short8.$t.fa
  ck8 pass.$t pass8.$t; ck8 B.$t B8.$t
  rm -f passs8.$t shorts8.$t.fa fs8.$t.fa Bs8.$t m8.$t.fa f8.$t.fa; [ $MODE = time ] && rm pass8.$t B8.$t short8.$t.fa; mark 8.$t; }

echo "== $MODE start $(date '+%F %T'); up since $(uptime -s); reads $R; ropebwt3 $(sha256sum < ${RB3S:-$RB3N} | cut -c1-16)"
if [ "$RUNGS" = 8 ]; then
  : "${RB3S:?}" "${FQIDX:?}" "${CK7:?}"
  if [ $MODE = check ]; then
    r8s; for t in $TS; do r8 $t; done
    for t in $TS; do
      python3 -I $S/check_ladder.py pass8.$t,B8.$t $REFS/c1.top30.zst whole.tsv $t 0
      grep '^>' short8.$t.fa | cut -c2- > short8.$t
      echo "tau $t: rung 8: L0 $(cat L0.$t); at L0 $(wc -l < whole.tsv) reads, at 21 $(wc -l < short8.$t), whole from 1 $(python3 -I $S/ladder_whole.py B8.$t short8.$t $t)"
    done
  else
    for r in $(seq 1 $NR); do
      echo "== round $r $(date '+%F %T')"
      B=builds; [ "$SAMPLER" = rej ] && B=:
      if [ $((r % 2)) = 1 ]; then $B; r8s; for t in $TS; do r8 $t; done; else r8s; for t in $(echo $TS | tr ' ' '\n' | tac); do r8 $t; done; $B; fi
      rm -f s8.fa s8.fq s8.names
    done
  fi
elif [ $MODE = check ]; then
  scanS; bml; echo "rung 3: S.fa equals rung 2's FASTA, and BML's output on it equals rung 2's (chk.KB)"; r7s
  for t in $TS; do r4 $t; r5 $t; echo "rung 5 tau $t: byte-identical to chk.KA.$t (exact)"; r6 $t; r7 $t; done
  echo "== checks $(date +%T)"
  for t in $TS; do
    python3 -I $S/check_topT.py c4.$t $REFS/c1.top30.zst whole.tsv 40 $t | tail -1
    python3 -I $S/check_ladder.py pass6.$t,B6.$t $REFS/c1.top30.zst whole.tsv $t 0
    python3 -I $S/check_ladder.py pass7.$t,B7.$t $REFS/c1.top30.zst whole.tsv $t 0
    echo "tau $t: rung 6: at 40 $(wc -l < whole.tsv) reads, at 21 $(wc -l < short6.$t), whole from 1 $(python3 -I $S/ladder_whole.py B6.$t short6.$t $t)"
    echo "tau $t: rung 7: L0 $(cat L0.$t); at L0 $(wc -l < whole.tsv) reads, at 21 $(wc -l < short7.$t), whole from 1 $(python3 -I $S/ladder_whole.py B7.$t short7.$t $t)"
  done
else
  for r in $(seq 1 $NR); do
    echo "== round $r $(date '+%F %T')"
    if [ $((r % 2)) = 1 ]; then scanS; bml; r7s; else r7s; scanS; bml; fi
    for t in $TS; do
      if [ $((r % 2)) = 1 ]; then r4 $t; r5 $t; r6 $t; r7 $t; else r7 $t; r6 $t; r5 $t; r4 $t; fi
    done
    rm -f S.fa s7.fa s7.fq s7.names
  done
fi
echo "== done $(date '+%F %T')"
