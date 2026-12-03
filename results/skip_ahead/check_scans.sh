#!/bin/bash
# untimed: the new KeBaB (cd2fdf3 + binary endpoints) in both modes at each L0, 4 at a time
D=~/diamond/abml-rt/data; K=~/research/deps/kebab-cd2fdf3-binep.bin; cd ~/diamond/abml-skip/chk
job() { local m=$1 L=$2
  systemd-run --user --scope -q -p MemoryMax=11G -p MemorySwapMax=0 $K scan -i $D/zymo.kbb -o $m$L.bin -l $L -s -t 1 --binary-endpoints --scan-mode $m $D/all.fq 2> $m$L.err; echo "$m $L exit $? $(date +%T)"; }
for L in 21 40 60 80 100 150; do for m in prefetch skip; do
  while [ $(jobs -rp | wc -l) -ge 4 ]; do wait -n; done
  job $m $L &
done; done; wait; echo ALL DONE
