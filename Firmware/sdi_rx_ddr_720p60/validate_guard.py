"""Independent executable model of the V3 selection policy (not RTL simulation)."""
import random
from pathlib import Path
N=21; MASK=(1<<N)-1
def choose(mask):
    run=0
    for i in range(N):
        run=run+1 if mask>>i&1 else 0
        if run>=5:
            visited=(1<<(i+1))-1
            return i-2,visited,mask&visited,"early"
    run=best=end=0
    for j in range(2*N):
        i=j%N
        if mask>>i&1:
            run=min(N,run+1)
            if run>best:best,end=run,i
        else:run=0
    return ((end-(best-1)//2)%N if best>=3 else None),MASK,mask,"full"

def reference(mask):
    starts=[i for i in range(N-4) if (mask>>i)&31==31]
    if starts:
        i=starts[0];return i+2,(1<<(i+5))-1
    return None,MASK

masks=[0,MASK,1<<9,0b11,0b111,(1<<20)|3,(1<<19)|(1<<20)|1,(7<<8),0x04bff7,0xbff,0xff]
rng=random.Random(137);masks.extend(rng.randrange(MASK+1) for _ in range(20000))
for m in masks:
    k,v,p,mode=choose(m)
    early,visited=reference(m)
    assert v==visited and p==m&visited
    if mode=="early":
        assert k==early and all(p>>i&1 for i in range(k-2,k+3))
    else:
        assert early is None
        has3=any(all(m>>((i+j)%N)&1 for j in (-1,0,1)) for i in range(N))
        assert (k is not None)==has3
        if has3:assert all(m>>((k+j)%N)&1 for j in (-1,0,1))
assert choose(0xff)==(2,31,31,"early")
assert choose(0xbff)==(2,31,31,"early")
assert choose(0x700)==(9,MASK,0x700,"full")
assert choose(0x180001)==(20,MASK,0x180001,"full")
def arm(mask,checked,errors,unique,late_errors=0,locked=True):
    phase,_,_,_=choose(mask)
    return phase is not None and checked==250000 and errors==0 and unique and late_errors==0 and locked
assert arm(0xff,250000,0,True)
for args in [(0x200,250000,0,True),(0xff,249999,0,True),(0xff,250000,1,True),(0xff,250000,0,False),(0xff,250000,0,True,1),(0xff,250000,0,True,0,False)]:
    assert not arm(*args)
p=Path(__file__).parent
old=p.parent/'sdi_rx_ddr_720p60_phase_guard_v2'/'phase_scan.v'
if old.exists():
    ports=lambda t:t.split(')(\n',1)[1].split(');',1)[0]
    assert ports(old.read_text())==ports((p/'phase_scan.v').read_text())
print(f'PASS: {len(masks):,} masks; early-center, full fallback, narrow rejection, final admission model; unchanged ports (if V2 source present).')
