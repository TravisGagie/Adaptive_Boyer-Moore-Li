# Brute-force test for ropebwt3-top.patch (options --top, --pm and --pm-only). Run in an empty scratch directory:
#   RB3=/path/to/patched/ropebwt3 python3 test_check.py
# It writes ref.fa, reads.fa, pm.tsv and the index there, and prints "checks N failures 0".
import os, random, subprocess, sys, gzip, struct
R=os.environ.get("RB3","./ropebwt3")
HERE=os.path.dirname(os.path.abspath(__file__))
comp=str.maketrans("ACGT","TGCA")
def rc(s): return s.translate(comp)[::-1]
def fa(fn):
    out=[];name=None
    for l in open(fn):
        l=l.strip()
        if l.startswith(">"): name=l[1:]
        else: out.append((name,l))
    return out
def run(args, expect_fail=False):
    o=subprocess.run([R,"mem"]+args+["ref.fmd","reads.fa"],capture_output=True,text=True)
    if expect_fail: return "ERROR" in o.stderr
    assert o.returncode==0 and "ERROR" not in o.stderr, o.stderr
    res={}
    for l in o.stdout.splitlines():
        f=l.split("\t"); res.setdefault(f[0],[]).append((int(f[1]),int(f[2])))
    return res
def brute(text, s):
    m=len(s); ML=[0]*m; j=0
    for i in range(m):
        if j<i: j=i
        while j<m and s[i:j+1] in text: j+=1
        ML[i]=j-i
    return [(i,i+ML[i]) for i in range(m) if ML[i]>0 and (i==0 or ML[i-1]<=ML[i])]
def ok(got, mems, t, lo):
    # got must be distinct true MEMs, at most t of them, with the lengths of the t longest MEMs of length >= lo
    exp=sorted((e-s for s,e in mems if e-s>=lo), reverse=True)[:t]
    return len(set(got))==len(got) and set(got)<=set(mems) and sorted((e-s for s,e in got), reverse=True)==exp
fails=0; checks=0; nofb=0; binchecks=0
for seed in range(int(os.environ.get("S0","1")),int(os.environ.get("S1","6"))):
    subprocess.run([sys.executable,os.path.join(HERE,"test_gen.py"),str(seed),"150"],check=True)
    subprocess.run([R,"build","-d","-o","ref.fmd","ref.fa"],capture_output=True,check=True)
    subprocess.run([R,"ssa","-o","ref.fmd.ssa","-s","4","-t","1","ref.fmd"],capture_output=True,check=True)
    with gzip.open("ref.fmd.len.gz","wt") as o:
        for n,q in fa("ref.fa"): o.write(f"{n}\t{len(q)}\n")
    refs=[s for _,s in fa("ref.fa")]; text="#".join(refs+[rc(s) for s in refs])
    reads=fa("reads.fa"); bm={n:brute(text,s) for n,s in reads}
    random.seed(100+seed)
    for L0 in (12,20,25,40):
        got=run(["-l",str(L0),"-t1"])                       # unmodified path (validates the brute force)
        for n,s in reads:
            checks+=1
            if set(got.get(n,[]))!={x for x in bm[n] if x[1]-x[0]>=L0}: fails+=1; print("PLAIN",seed,L0,n)
        # pseudo-MEMs from an emulated filter: the k-mers of both strands plus false positives
        k=min(11,L0-1)
        kt={text[i:i+k] for i in range(len(text)-k+1)}; fp={}
        def f(x):
            if x in kt: return True
            if x not in fp: fp[x]=random.random()<0.15
            return fp[x]
        with open("pm.tsv","w") as o:
            for n,s in reads:
                segs=[];i=0;m=len(s)
                while i<=m-k:
                    if f(s[i:i+k]):
                        a=i
                        while i+1<=m-k and f(s[i+1:i+1+k]): i+=1
                        if i+k-a>=L0: segs.append((a,i+k))
                    i+=1
                for a,b in sorted(segs,key=lambda x:-(x[1]-x[0])): o.write(f"{n}\t{a}\t{b}\n")
        subprocess.run([sys.executable,os.path.join(HERE,"..","scripts","pm_to_bin.py"),"reads.fa","pm.tsv","pm.bin"],check=True)
        for t in (1,2,3,5,10,30):
            for extra in (["-t1"],["-t4"],["-t3","-K","2000"],["-t1","-p","2"]):
                got=run(["-l",str(L0),"--top",str(t)]+extra)                     # whole reads: t longest of length >= L0
                for n,s in reads:
                    checks+=1
                    if not ok(got.get(n,[]),bm[n],t,L0): fails+=1; print("TOP",seed,L0,t,extra,n)
                got=run(["-l",str(L0),"--top",str(t),"--pm","pm.tsv"]+extra)   # pseudo-MEMs, then fallback: t longest of any length
                for n,s in reads:
                    checks+=1
                    if not ok(got.get(n,[]),bm[n],t,1): fails+=1; print("PM",seed,L0,t,extra,n)
                checks+=1; binchecks+=1                                              # --pm-bin: same output as the text file
                if run(["-l",str(L0),"--top",str(t),"--pm","pm.bin","--pm-bin"]+extra)!=got: fails+=1; print("PMBIN",seed,L0,t,extra)
                got=run(["-l",str(L0),"--top",str(t),"--pm","pm.tsv","--pm-only"]+extra)   # pseudo-MEMs only: t longest of length >= L0
                for n,s in reads:
                    checks+=1
                    if not ok(got.get(n,[]),bm[n],t,L0): fails+=1; print("PMONLY",seed,L0,t,extra,n)
                    if sum(1 for x in bm[n] if x[1]-x[0]>=L0)<t: nofb+=1
                checks+=1; binchecks+=1
                if run(["-l",str(L0),"--top",str(t),"--pm","pm.bin","--pm-bin","--pm-only"]+extra)!=got: fails+=1; print("PMBIN-ONLY",seed,L0,t,extra)
    # error handling: pseudo-MEMs out of read order, and not longest first
    open("pm.tsv","w").write("r5\t10\t80\nr2\t0\t50\n"); checks+=1
    if not run(["-l","20","--top","3","--pm","pm.tsv"],True): fails+=1; print("ERR order")
    open("pm.tsv","w").write("r2\t0\t50\nr2\t60\t140\n"); checks+=1
    if not run(["-l","20","--top","3","--pm","pm.tsv"],True): fails+=1; print("ERR sorted")
    checks+=1
    if not run(["-l","20","--top","3","--pm-only"],True): fails+=1; print("ERR pm-only without pm")
    # error handling for --pm-bin: truncated, one record too many, one too few, a text file, not longest first, no --pm
    b=open("pm.bin","rb").read(); bad={"truncated":b[:-3],"extra record":b+struct.pack("<I",0),"text":open("reads.fa","rb").read(),
        "missing record":b"KBPM"+struct.pack("<I",1),"unsorted":b"KBPM"+struct.pack("<IIIIII",1,2,0,50,60,140)+struct.pack("<I",0)*(len(reads)-1)}
    for nm,x in bad.items():
        open("bad.bin","wb").write(x); checks+=1
        if not run(["-l","20","--top","3","--pm","bad.bin","--pm-bin"],True): fails+=1; print("ERR bin",nm)
    checks+=1
    if not run(["-l","20","--top","3","--pm-bin"],True): fails+=1; print("ERR pm-bin without pm")
print("checks",checks,"failures",fails)
print("of which --pm-bin output comparisons:",binchecks)
print("pm-only checks on reads with fewer than t MEMs of length >= L:",nofb)
