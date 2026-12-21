#!/usr/bin/env python3
"""Independent reference calculations / event model, not HDL simulation."""
from collections import deque
from random import Random

WIDTH,HEIGHT=1280,720
WORDS=WIDTH*HEIGHT*2
GROUPS=WORDS//32; BURSTS=GROUPS*5
MASK=(1<<64)-1
PALETTE=[
 (721,512,512),(674,176,543),(581,589,176),(534,253,207),
 (251,771,817),(204,435,848),(111,848,481),(64,512,512)]
def samples(row,col):
    bar=col//10
    if row>=512:bar^=(row>>4)&7
    y,cb,cr=PALETTE[bar]
    y+=(row^col)&15
    return (cb,y,cr,y)*8

def packing():
    index=0
    for row in range(HEIGHT):
        for col in range(80):
            w=samples(row,col)
            assert all(4<=v<=1019 for v in w)
            packed=sum(x<<(10*i) for i,x in enumerate(w))
            beats=[(packed>>(64*i))&MASK for i in range(5)]
            actual=sum(b<<(64*i) for i,b in enumerate(beats))
            assert tuple((actual>>(10*i))&1023 for i in range(32))==w
            assert index*8==row*3200+col*40
            index+=5
    assert index==BURSTS==288000
    assert BURSTS*8==2304000
    assert WORDS==1843200 and GROUPS==57600
    print('PASS: all 57,600 groups / 288,000 burst addresses / 1,843,200 active words packed and unpacked exactly.')

def event_model(force_fail=False):
    # 100MHz UI time period=297 units; 148.5MHz TX period=200 units.
    # start after initial frame verify, model queue with actual group tags.
    rnd=Random(72)
    q=deque(); req=deque(); partial=[]; rd_i=0; returned=0
    ui_next=0; tx_next=0; ui_cycle=0
    playing=False;fault=False;group=None;word_idx=0;out_count=0;frames=0
    x=0;line=1;min_level=514;max_level=0;max_pending=0;held=False
    # Initial blank frame plus two complete playback frames.
    max_tx=3*3300*750+2000
    tx_count=0
    while tx_count<max_tx:
        if ui_next<=tx_next:
            ui_next+=297; ui_cycle+=1
            high=len(q)>=448
            # 3us pauses in native command/read responses, plus independent stalls.
            normal_pause=(ui_cycle%65537)<300
            forced=force_fail and frames==1 and line>=35 and line<55
            pause=normal_pause or forced
            response=bool(req) and req[0][1]<=ui_cycle and not pause and rnd.random()<.78
            if response:
                i,_=req.popleft();assert i==returned% BURSTS;returned+=1
                partial.append(i)
                if len(partial)==5:
                    gid=partial[0]//5
                    assert partial==list(range(gid*5,gid*5+5));partial=[]
                    if len(q)>=512:raise AssertionError('FIFO overflow')
                    q.append(gid);max_level=max(max_level,len(q))
            wants=held or (not high and len(req)<32)
            if wants:
                if not pause and rnd.random()<.75:
                    req.append((rd_i,ui_cycle+12))
                    rd_i=(rd_i+1)%BURSTS;held=False
                else:held=True
            max_pending=max(max_pending,len(req))
            assert len(req)<=32
        else:
            tx_next+=200;tx_count+=1
            active=(26<=line<=745 and x>=740)
            if not playing and not fault and x==0 and line==1 and len(q)>=128:
                playing=True
            elif playing:
                min_level=min(min_level,len(q))
                last=active and group is not None and word_idx==31
                pop=(bool(q) and ((group is None and not active) or last))
                if active and group is None:
                    fault=True;playing=False
                    assert force_fail, (line,x,frames)
                    print('PASS: injected DDR pause causes explicit underrun, not shifted video.')
                    return
                if active:
                    assert group==(out_count//32)%GROUPS
                    assert word_idx==out_count%32
                    out_count+=1
                    if last:group=None;word_idx=0
                    else:word_idx+=1
                if pop:group=q.popleft();word_idx=0
                if x==3299 and line==750:
                    frames+=1
                    assert out_count==frames*WORDS
                    if frames==2 and not force_fail:
                        print(f'PASS: timed 2 complete frames, min FIFO={min_level}, max FIFO={max_level}, max pending={max_pending}; random stalls + periodic 3us pauses.')
                        return
            x+=1
            if x==3300:x=0;line=line%750+1
    raise AssertionError('reference event deadline')

if __name__=='__main__':
    packing()
    event_model()
    event_model(True)
