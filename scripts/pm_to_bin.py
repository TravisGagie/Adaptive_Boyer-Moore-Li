#!/usr/bin/env python3
# Convert a text pseudo-MEM file (lines NAME<tab>START<tab>END, reads in read order) to the binary
# format read by "ropebwt3 mem --pm FILE --pm-bin".  Only for checking: KeBaB should write the format itself.
#   python3 pm_to_bin.py READS.fa[.gz|.fq] PM.tsv OUT.bin
# Format, little-endian: the 4 bytes "KBPM", uint32 1, then for EVERY read, in read order (including
# reads with no pseudo-MEM), uint32 n and n pairs of uint32 (START, END), 0-based, END exclusive, longest first.
import sys, gzip, struct
def names(fn):
    f = gzip.open(fn, "rt") if fn.endswith(".gz") else open(fn)
    first = f.readline()
    if first[:1] == ">":
        yield first[1:].split()[0]
        for l in f:
            if l[:1] == ">": yield l[1:].split()[0]
    else:  # FASTQ, four lines per read
        yield first[1:].split()[0]
        for i, l in enumerate(f):
            if i % 4 == 3: yield l[1:].split()[0]
def main(reads, pm, out):
    f = open(pm); o = open(out, "wb"); o.write(b"KBPM" + struct.pack("<I", 1))
    line = f.readline()
    for nm in names(reads):
        a = []
        while line:
            x = line.rstrip("\n").split("\t")
            if x[0] != nm: break
            a += [int(x[1]), int(x[2])]
            line = f.readline()
        o.write(struct.pack("<I", len(a) // 2)); o.write(struct.pack("<%dI" % len(a), *a))
    if line: sys.exit("line for a read out of read order: " + line)
if __name__ == "__main__": main(*sys.argv[1:4])
