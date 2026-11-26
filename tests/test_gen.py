import random, sys
seed=int(sys.argv[1]); random.seed(seed)
comp=str.maketrans("ACGT","TGCA")
def rc(s): return s.translate(comp)[::-1]
base="".join(random.choice("ACGT") for _ in range(3000))
refs=[]
for g in range(6):
    s=list(base)
    for i in range(len(s)):
        if random.random()<0.02: s[i]=random.choice("ACGT")
    refs.append("".join(s))
open("ref.fa","w").write("".join(f">g{i}\n{s}\n" for i,s in enumerate(refs)))
reads=[]
for r in range(int(sys.argv[2])):
    L=random.randint(150,900)
    if random.random()<0.1: s="".join(random.choice("ACGT") for _ in range(L))
    else:
        g=random.choice(refs); p=random.randint(0,len(g)-L); s=list(g[p:p+L])
        e=random.choice([0.01,0.03,0.08,0.15])
        for i in range(L):
            if random.random()<e: s[i]=random.choice("ACGT")
        s="".join(s)
        if random.random()<0.5: s=rc(s)
    reads.append(s)
open("reads.fa","w").write("".join(f">r{i}\n{s}\n" for i,s in enumerate(reads)))
