# Settings shared by the scripts; set these before running them (sourced by each script).
#   DATA      folder with the reads (all.fq), the ropebwt3 index (zymo.fmd) and the KeBaB filter (zymo.kbb)
#   REFS      folder for the two reference outputs (c.mem.zst, c1.top30.zst; references.sh writes them)
#   RB3       unmodified ropebwt3 3.10-r285 (b408339)
#   RB3_TOP   ropebwt3 r285 + patches/ropebwt3-top.patch (run_binary.sh), or + patches/ropebwt3-top-v1.patch (run_abml.sh)
#   RB3_COUNT ropebwt3 r285 + patches/ropebwt3-top-v1-count.patch (run_abml.sh's exactness runs; the same output, with counts)
#   KEBAB     unmodified KeBaB (4bed76f);  KEBAB_BIN  KeBaB 4bed76f + patches/kebab-binary-endpoints.patch
#   WORK      a scratch folder with room for about 40 GB;  CPU  the CPU to pin to (default 2; the next one is used too)
: "${DATA:?set DATA}" "${WORK:?set WORK}"
R=$DATA/all.fq; IDX=$DATA/zymo.fmd; KBB=$DATA/zymo.kbb; CPU=${CPU:-2}
S=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
set -o pipefail; export TMPDIR=$WORK/tmp; mkdir -p "$TMPDIR"
cap() { systemd-run --user --scope -q -p MemoryMax=11G -p MemorySwapMax=0 "$@"; }   # 11 GB, no swap
die() { echo "== STOPPED: $*"; exit 1; }
