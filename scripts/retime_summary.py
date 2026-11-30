#!/usr/bin/env python3
"""Medians, minima and maxima of results/retime/times.tsv (retime.sh); KeBaB rows per run = scan + ropebwt3; peaks in GB = KiB * 1024 / 10^9."""
import csv,statistics as st,sys
rows=list(csv.DictReader(open(sys.argv[1]),delimiter='\t'))
from collections import defaultdict
d=defaultdict(dict); pk=defaultdict(list)
for r in rows:
    d[(r['row'],r['tau'],r['step'])][int(r['run'])]=float(r['wall_s']); pk[(r['row'],r['step'])].append(int(r['peak_KB']))
def show(name,vals):
    v=sorted(vals); print(f"{name}\tn={len(v)}\tmed={st.median(v):.2f}\tmin={v[0]:.2f}\tmax={v[-1]:.2f}\tspread={(v[-1]-v[0])/st.median(v)*100:.2f}%")
for x in ['KA','KB']:
    show(x+' scan',d[(x,'-','scan')].values())
for t in '1 5 10 20'.split():
    m=d[('KA',t,'mem')]; s=d[('KA','-','scan')]
    show(f'KA mem t={t}',m.values()); show(f'KA total t={t}',[m[r]+s[r] for r in m])
for x in ['D2','D1']:
    for t in '1 5 10 20'.split(): show(f'{x} t={t}',d[(x,t,'mem')].values())
show('BML',d[('BML','-','mem')].values()); show('KB mem',d[('KB','-','mem')].values())
m=d[('KB','-','mem')]; s=d[('KB','-','scan')]; show('KB total',[m[r]+s[r] for r in m])
for k,v in sorted(pk.items()): print('peak',k,max(v),f"{max(v)*1024/1e9:.4f} GB")
