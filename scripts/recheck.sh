#!/bin/bash
# Every check of run_abml.sh again, reading each input to its end (zstd -t, line counts), in run_abml.sh's $WORK
# (before its final compression of the outputs).
source "$(dirname "$0")/common.sh"; : "${REFS:?}"; set -e
REF=$REFS/c1.top30.zst; A40=$REFS/c.mem.zst; cd "$WORK"
echo "== recheck $(date '+%F %T')"
for f in $REF $A40 B.mem.zst; do zstd -tq $f; echo "$f: zstd -t ok, $(zstdcat $f | wc -l) lines"; done
echo "reads: $(( $(wc -l < $R) / 4 ))"
for t in 1 5 10 20 30; do
  for x in D1 D2 E; do o=$x.$t
    echo "$o.mem: $(wc -l < $o.mem) lines (wc)"
    python3 -I $S/check_top.py $o.mem $REF $R $t > $o.recheck
    cat $o.recheck; grep -q 'EXACT$' $o.recheck
  done
done
python3 -I $S/check_allmems.py B.mem.zst $A40
echo "== recheck done $(date '+%F %T')"
