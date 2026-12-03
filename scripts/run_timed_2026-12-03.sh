#!/bin/bash
S=~/research/Adaptive_Boyer-Moore-Li/scripts
export DATA=~/diamond/abml-rt/data CPU=2
WORK=~/diamond/abml-skip/time CHK=~/diamond/abml-skip/chk KEBAB_SKIP=~/research/deps/kebab-cd2fdf3-binep.bin \
  bash $S/scan_modes.sh > ~/diamond/abml-skip/time/run.log 2>&1 || exit 1
WORK=~/diamond/abml-skip/topT KEBAB_NEW=~/research/deps/kebab-cd2fdf3.bin RB3_T=~/research/deps/ropebwt3-r260-kebabT.bin \
  KEBAB_BIN=~/research/deps/kebab-binep.bin RB3_TOP=~/research/deps/ropebwt3-top3/ropebwt3 TCHK=~/diamond/abml-skip/theirs \
  OURS21=~/diamond/abml-l20/work OURS40=~/diamond/abml-rt/work PM21=~/diamond/abml-skip/chk/prefetch21.bin \
  PM40=~/diamond/abml-skip/chk/prefetch40.bin REFS=~/diamond/abml-l20/refs \
  bash $S/topT_row.sh > ~/diamond/abml-skip/topT/run.log 2>&1
