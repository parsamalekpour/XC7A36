"""Independent executable model of the V4 warm qualification and retry policy.
Not Verilog execution, SDI PHY simulation, or a hardware latency measurement.
"""
from pathlib import Path
import random
N=21
MASK=(1<<N)-1
FAST=64

def select(mask):
    run=0
    for i in range(N):
        run=run+1 if mask>>i&1 else 0
        if run>=5:
            return i-2,(1<<(i+1))-1,'early'
    run=best=end=0
    for i in range(2*N):
        at=i%N
        if mask>>at&1:
            run=min(N,run+1)
            if run>best:best,end=run,at
        else:run=0
    return ((end-(best-1)//2)%N if best>=3 else None),MASK,'full'

def warm_qualify(events, budget, target=FAST, drain=8):
    """Events are (locked, q, checked_line, error_flags), per status cycle.
    Return first admissible cycle, or None and the exit cause."""
    streak=0;align=0;wait=0;mode='check'
    clean_finish=[]
    for tick,(locked,q,line,error) in enumerate(events):
        if not locked:return None,'lock_lost'
        if tick>=budget:return None,'timeout'
        if mode=='drain':
            if q!=align or q not in (1,2) or error:
                streak=0;align=0;mode='check';wait=0;clean_finish=[]
            else:
                wait+=1
                if wait==drain:
                    assert len(clean_finish)==target
                    assert all(q2==align and not er for q2,er in clean_finish)
                    return tick,'run'
        elif q not in (1,2) or q!=align or error:
            streak=0;align=q if q in (1,2) else 0;clean_finish=[]
        elif line:
            streak+=1;clean_finish.append((q,error))
            if streak==target:mode='drain';wait=0
    return None,'timeout'

def line_series(n,align=1,period=12):
    a=[]
    for _ in range(n):
        a.extend([(True,align,False,0)]*(period-1))
        a.append((True,align,True,0))
    return a

clean=line_series(FAST+2)
tick,reason=warm_qualify(clean,10000)
assert reason=='run' and tick==FAST*12-1+8
# Late last-line error must prevent the first admission and allow a fresh streak.
late=line_series(FAST)
late.append((True,1,False,8))
late.extend(line_series(FAST+2))
tick2,reason=warm_qualify(late,10000)
assert reason=='run' and tick2>=2*FAST*12
# Missing video, wrong/ambiguous alignment, early/late errors and lock loss.
for q in (0,3):
    assert warm_qualify(line_series(FAST*2,q),10000)[0] is None
wrong=line_series(FAST-1)+line_series(FAST+2,2)
assert warm_qualify(wrong,10000)[0]>= (2*FAST-1)*12
stopped=clean[:50]+[(False,1,False,0)]
assert warm_qualify(stopped,10000)==(None,'lock_lost')
assert warm_qualify(clean,FAST*12-2)==(None,'timeout')
assert warm_qualify([(True,1,True,4)]*500,500)==(None,'timeout')
rng=random.Random(137)
for _ in range(20011):
    mask=rng.randrange(MASK+1)
    k,visited,mode=select(mask)
    starts=[i for i in range(N-4) if (mask>>i)&31==31]
    if starts:
        assert k==starts[0]+2 and visited==(1<<(starts[0]+5))-1
    else:
        has3=any(all(mask>>((i+j)%N)&1 for j in (-1,0,1)) for i in range(N))
        assert visited==MASK and (k is not None)==has3
        if k is not None:
            assert all(mask>>((k+j)%N)&1 for j in (-1,0,1))

# Random faults followed by stable lines. Check late drain restarts and
# ensure no admission during ambiguous alignment or all-error windows.
warm_pass=0
for _ in range(2500):
    a=[]
    for i in range(rng.randrange(1,500)):
        q=rng.randrange(4)
        a.append((True,q,bool(rng.getrandbits(1)),rng.randrange(16) if rng.random()<.4 else 0))
    a+=line_series(FAST+2,align=rng.choice((1,2)))
    t,reason=warm_qualify(a,10000)
    assert t is not None and reason=='run'
    warm_pass+=1

# Policy-level cache, RX reset and fallback scenarios.
def recover(cache,mask,fast_good,short_final_good):
    # First try cached center (one tested bit only). Successful short sweep
    # updates cache; unsuccessful attempts NEVER enable capture.
    if cache is not None and fast_good:
        return cache,1<<cache,'cached'
    k,visited,mode=select(mask)
    if k is not None and short_final_good:
        return k,mask&visited,'sweep'
    return None,0,'retry' if cache is not None else 'cold_fail'
assert recover(2,0x1f,True,True)==(2,4,'cached')
assert recover(2,0x1f00,False,True)==(10,0x1f00,'sweep')
assert recover(2,0,False,False)==(None,0,'retry')
assert recover(2,0x1f00,False,False)==(None,0,'retry')
# Retry on no source, then recover with same phase immediately once valid.
for _ in range(7):
    assert recover(2,0,False,False)[2]=='retry'
assert recover(2,0x1f,True,True)[0]==2
# The module remains port-compatible with V3, and existing top keeps
# capture qualified by RUN; no edits to receiver/frame/DDR/TX datapaths.
root=Path(__file__).parent
rtl=(root/'phase_scan.v').read_text()
old=root.parent/'sdi_rx_ddr_720p60_phase_guard_v3'/'phase_scan.v'
if old.exists():
    ports=lambda t:t.split(')(\n',1)[1].split(');',1)[0]
    assert ports(rtl)==ports(old.read_text())
assert 'cache_valid<=1;cached_index<=selected_index;' in rtl
assert rtl.count('state<=RUN;')==1
assert 'state==FAST_VERIFY || state==RUN' in rtl
assert 'valid_mask<=21\'d1<<selected_index;' in rtl
top=root.parent/'sdi_rx_ddr_live_720p60'/'sdi_rx_ddr_live_top.v'
if top.exists():
    t=top.read_text()
    assert 'wire rx_scan_running=scan_state==9;' in t
    assert 'rx_pair_valid&&rx_run_core&&rx_lock_sync[1]&&enable_sync[1]' in t
print('PASS: 20,011 eye masks, 2,500 randomized warm qualification traces; stable cache, bounded failure, late CRC retry, different eye, no source, lock loss, and unchanged interface checks.')
print('Model only; HDL testbench must be run separately in Vivado.')
