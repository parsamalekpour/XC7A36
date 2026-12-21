#!/usr/bin/env python3
"""Independent cycle-level executable reference, not HDL simulation.
Checks address/generation arithmetic, two queues with randomized backpressure,
per-sweep accounting, stable stalled commands/data, corruption and timeout.
"""
from collections import deque
from random import Random

MASK=(1<<64)-1
def pattern(addr,gen):
    p=((0b101001<<26)|addr)^0x39C5A670
    return ((((~p)&0xffffffff)<<32)|p) ^ (MASK if gen else 0)

def run(seed, bits=10, chunk_bits=7, inject=False, starvation=False):
    rnd=Random(seed); total=1<<bits; half=total//2; chunk=1<<chunk_bits
    mem=[None]*total; wq=deque(); rq=deque()
    state='FILL'; wc=dc=rc=cc=0; read_half=0; gen=[0,0]; write_group=True
    count_w=count_r=sweeps=0; old_cmd=old_data=None
    phase_cycles=no_progress=0; durations=[]
    for cycle in range(100000):
        phase_cycles+=1
        fill=state=='FILL'; verify=state=='VERIFY'; mix=state=='MIX'; drain=state=='DRAIN'
        target=half if mix or drain else total
        base_w=half if mix and read_half==0 else 0
        base_r=half if (mix or drain) and read_half==1 else 0
        write_mode=fill or mix and write_group
        read_mode=verify or mix and not write_group
        wg=(1-gen[1-read_half]) if mix else 0
        rg=gen[read_half] if mix or drain else 0
        wd_en=write_mode and dc<target and len(wq)<2 and (not mix or dc//chunk==wc//chunk)
        rd_en=read_mode and rc<target and len(rq)<32
        wr_en=write_mode and wc<target and len(wq)>0
        cmd=('W',base_w|wc) if wr_en else ('R',base_r|rc) if rd_en else None
        wd=pattern(base_w|dc,wg) if wd_en else None
        if old_cmd is not None: assert cmd==old_cmd
        if old_data is not None: assert wd==old_data
        rdy=(not starvation) and rnd.random()<.78
        wrdy=(not starvation) and rnd.random()<.72
        response=(not starvation) and bool(rq) and rnd.random()<.64
        wf=bool(wr_en and rdy); rf=bool(rd_en and rdy); df=bool(wd_en and wrdy)
        old_cmd=cmd if cmd is not None and not rdy else None
        old_data=wd if wd is not None and not wrdy else None
        if response:
            a,d=rq.popleft(); assert a==base_r|cc
            if inject and sweeps>=3: d ^= 1
            if d!=pattern(a,rg):
                assert inject and sweeps>=3
                return 'corrupt'
            count_r+=1
        if wf:
            a=base_w|wc; assert a<total and wq
            mem[a]=wq.popleft(); count_w+=1
        if df: wq.append(wd)
        if rf:
            a=base_r|rc; assert a<total and mem[a] is not None
            rq.append((a,mem[a]))
        no_progress=0 if wf or rf or df or response else no_progress+1
        if no_progress>=512:
            assert starvation
            return 'timeout'
        wc0,rc0,cc0=wc,rc,cc
        wc+=int(wf);dc+=int(df);rc+=int(rf);cc+=int(response)
        assert dc-wc==len(wq) and rc-cc==len(rq)
        assert 0<=len(wq)<=2 and 0<=len(rq)<=32
        if fill and wf and wc0==total-1:
            assert wc==dc==total and not wq and not rq
            durations.append(phase_cycles); phase_cycles=0
            state='VERIFY'
        elif verify and response and cc0==total-1:
            assert rc==cc==total and not rq
            durations.append(phase_cycles); phase_cycles=0
            state='MIX'; wc=dc=rc=cc=0
        elif mix:
            if wf and (wc0+1)%chunk==0: write_group=False
            if rf and (rc0+1)%chunk==0:
                if rc0==half-1: state='DRAIN'
                else: write_group=True
        elif drain and response and cc0==half-1:
            assert wc==dc==rc==cc==half and not wq and not rq
            durations.append(phase_cycles); phase_cycles=0
            sweeps+=1
            assert count_w==count_r==total+sweeps*half
            gen[1-read_half]^=1
            assert all(d==pattern(i,gen[i//half]) for i,d in enumerate(mem))
            read_half^=1; state='MIX'; write_group=True; wc=dc=rc=cc=0
            if sweeps==8:
                assert not inject and min(durations)>0
                return 'clean'
    raise RuntimeError('reference simulation timeout')

if __name__=='__main__':
    for s in range(30):
        assert run(s, bits=10+(s%2), chunk_bits=2+s%7)=='clean'
    assert run(5,inject=True)=='corrupt'
    assert run(8,starvation=True)=='timeout'
    # Boundary addresses and exact geometry for 512 MiB x8.
    n=1<<26
    assert (n-1)*8==0x1ffffff8 and n*8==512*1024**2
    assert ((n//2)*8)==0x10000000
    for i in [0,1,7,n//2-1,n//2,n-1]:
        assert pattern(i,0)^pattern(i,1)==MASK
    assert len({pattern(i,0) for i in [0,1,7,n//2-1,n//2,n-1]})==6
    assert 800*n/100_000_000>350
    print('PASS: 30 randomized clean reference runs, corruption, starvation, address bounds and arithmetic.')
