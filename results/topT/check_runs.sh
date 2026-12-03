#!/bin/bash
D=~/diamond/abml-rt/data; RB=~/research/deps/ropebwt3-r260-kebabT.bin; cd ~/diamond/abml-skip/theirs
for L in 40 21; do for t in 1 5 10 20; do
  systemd-run --user --scope -q -p MemoryMax=11G -p MemorySwapMax=0 /usr/bin/time -f "%e %M" -o T$L.$t.time $RB mem -t 12 -T $t -l $L $D/zymo.fmd frag$L.fa > T$L.$t.mem 2> T$L.$t.err
  echo "L=$L t=$t exit $? $(cat T$L.$t.time) $(date +%T)"; done; done; echo ALL DONE
