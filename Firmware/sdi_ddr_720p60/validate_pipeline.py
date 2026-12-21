#!/usr/bin/env python3
"""Independent cycle model of V2 native response, compare and commit stages.
This is not HDL simulation. Uses tagged/oracle data, random request/response
stalls, one response per UI cycle, wrap, corrupt final VERIFY, corrupt STREAM,
missing read end, unexpected response and FIFO-full error.
"""
from collections import deque
from dataclasses import dataclass
from random import Random

@dataclass(frozen=True)
class Beat:
    index: int
    stream: bool
    expected: int
    actual: int
    valid_request: bool=True
    end: bool=True
    @property
    def error(self):
        return 3 if not self.valid_request else 2 if not self.end else 1 if self.actual!=self.expected else 0

def expected(i):
    # Unique deterministic data for the modeled address; actual HDL palette
    # packing is unchanged and separately checked by V1 validate_reference.py.
    return ((i*0x9E3779B97F4A7C15)^0x12345678ABCDEF00)&((1<<64)-1)

def run(seed, n=500, mode='clean'):
    assert n%5==0
    rnd=Random(seed); state='verify'; rcount=0; req_index=0
    fifo=deque(); outstanding=deque(); p1=p2=None; held=False
    checked=0; commits=0; read_frames=0; partial=[]; first_bad=None
    fault=None; max_credit=0; consecutive=0; max_consecutive=0
    saw_wrap=False
    for tick in range(10*n+100000):
        # Commit stage acts on old p2 current cycle, then p1 advances.
        if p2 is not None:
            code=p2.error
            if not code and p2.stream!=(state=='stream'): code=3
            if not code and p2.stream and p2.index%5==4 and mode=='fifo_full' and p2.index==9:
                code=5
            if code:
                fault=(code,p2.index,p2.expected,p2.actual)
                break
            if state=='verify':
                assert not p2.stream and p2.index==checked
                checked+=1
                if checked==n:
                    assert p2.index==n-1 and not outstanding and p1 is None
            else:
                assert p2.stream and p2.index==commits%n
                partial.append(p2.actual)
                commits+=1
                if p2.index%5==4:
                    i=p2.index-4
                    assert partial==[expected(x) for x in range(i,i+5)]
                    fifo.append((i//5,tuple(partial)));partial=[]
                if p2.index==n-1:
                    read_frames+=1;assert commits==read_frames*n
                    saw_wrap=True
                    if read_frames==3 and mode=='clean': break

        # Random UI backpressure; outstanding count excludes both pipeline
        # stages. Hold present commands regardless of prog_full changes.
        prog_full=state=='stream' and rnd.random()<.14
        can_req=len(outstanding)<32 and (req_index<n if state=='verify' else not prog_full)
        present=held or can_req
        accept=present and rnd.random()<.83
        resp=bool(outstanding) and rnd.random()<.82
        next_p1=None
        if resp:
            i=outstanding.popleft()
            assert i==(rcount%n)
            stream=state=='stream'
            corrupt=mode=='last_verify' and not stream and i==n-1
            corrupt=corrupt or (mode=='stream_bad' and stream and read_frames>=1 and i==13)
            missing=mode=='missing_end' and stream and i==7
            next_p1=Beat(i,stream,expected(i),expected(i)^(1 if corrupt else 0),True,not missing)
            if (corrupt or missing) and first_bad is None: first_bad=next_p1
            rcount+=1
            consecutive+=1
            max_consecutive=max(max_consecutive,consecutive)
        else:
            consecutive=0
        if mode=='unexpected' and state=='stream' and tick%137==0 and not resp:
            next_p1=Beat(rcount%n,True,0,123,False,True)
            first_bad=next_p1
        if accept:
            assert req_index<n
            outstanding.append(req_index)
            if state=='stream': req_index=(req_index+1)%n
            else:req_index+=1
        held=present and not accept
        max_credit=max(max_credit,len(outstanding))
        assert len(outstanding)<=32

        p2,p1=p1,next_p1
        if state=='verify' and checked==n:
            assert not held and req_index==n and rcount==n and not outstanding
            assert p1 is None and p2 is None and not fifo
            state='stream';req_index=0;rcount=0
    else:
        raise AssertionError('timeout')

    if mode=='clean':
        assert fault is None and checked==n and read_frames==3 and saw_wrap
        assert len(fifo)==3*n//5
        assert [idx for idx,_ in fifo]==list(range(n//5))*3
        assert max_consecutive>=5
    elif mode=='last_verify':
        assert fault==(1,n-1,expected(n-1),expected(n-1)^1)
        assert state=='verify' and checked==n-1 and not fifo
    elif mode=='stream_bad':
        assert fault==(1,13,expected(13),expected(13)^1) and first_bad.index==13
        assert commits==n+13 and len(fifo)==n//5+2
    elif mode=='missing_end':
        assert fault==(2,7,expected(7),expected(7))
    elif mode=='unexpected':
        assert fault is not None and fault[0]==3
    elif mode=='fifo_full':
        assert fault==(5,9,expected(9),expected(9))
        assert len(fifo)==1
    return max_credit

if __name__=='__main__':
    for s in range(32):
        run(s)
        run(s,mode='last_verify')
        run(s,mode='stream_bad')
        run(s,mode='missing_end')
        run(s,mode='unexpected')
        run(s,mode='fifo_full')
    # Model actual full-frame burst count, plus three complete read sweeps.
    run(28,n=288000)
    print('PASS: 32 seeds x 6 pipeline cases; full 288,000-burst verify and 3 streaming frame wraps.')
    print('PASS: native credits, delayed error/address tags, final-verify rejection and group order.')
