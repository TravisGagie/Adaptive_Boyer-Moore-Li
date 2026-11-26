#!/bin/sh
# Turn the FASTA that "kebab scan -s" writes (records named READ:START-END,
# 1-based inclusive) into the pseudo-MEM list for "ropebwt3 mem --top=INT --pm":
# READ <tab> START-1 <tab> END, in the same order.
#   kebab_to_pm.sh fragments.fa > pm.tsv
awk '/^>/ { h = substr($1, 2); i = match(h, /:[0-9]+-[0-9]+$/); if (!i) { print "bad header: " h > "/dev/stderr"; exit 1 }
            split(substr(h, i + 1), se, "-"); printf "%s\t%d\t%d\n", substr(h, 1, i - 1), se[1] - 1, se[2] }' "$1"
