#!/bin/bash
# ropebwt3's forward-backward (mem --old-mem) and BML (mem), unmodified, both -l 40 on the whole reads, under
# run_abml.sh's conditions: one thread pinned to CPU $CPU (zstd on the next CPU), 11 GB cgroup without swap, wall time
# and peak memory. Each output must be exactly the whole-read reference's MEMs (check_allmems.py --whole).
source "$(dirname "$0")/common.sh"; : "${REFS:?}" "${RB3:?}"
A40=$REFS/c.mem.zst; cd "$WORK" || exit 1
echo "== start $(date '+%F %T'); $($RB3 version)"
for m in fb bml; do a="-l 40"; [ $m = fb ] && a="--old-mem -l 40"
  [ -e done.$m ] && continue
  echo "== $m ($a) $(date +%T)"
  cap bash -c "taskset -c $CPU /usr/bin/time -f '$m mem $a: %e s wall, %U s user, peak %M KB' $RB3 mem -t 1 $a $IDX $R 2> $m.err | taskset -c $((CPU + 1)) zstd -q -T1 > $m.mem.zst" || die "$m"
  tail -1 $m.err
  python3 -I $S/check_allmems.py --whole $m.mem.zst $A40 || die "$m differs from the reference"
  touch done.$m
done
echo "== done $(date '+%F %T')"
