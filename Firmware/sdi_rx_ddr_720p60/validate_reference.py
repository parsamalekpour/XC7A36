"""Independent checks of frame layout, packet boundaries, readback and arbitration.
This does not simulate RTL, vendor IP, DDR timing, CDC or placement.
"""
from collections import deque
from array import array
import random
from pathlib import Path
BASE=0x400000
N=288000
MASK=(1<<64)-1

def pixel(line,col):
    return ((64+(2*line+col)%800)<<10)|(64+(line+3*col)%850)

def fold(h,w):
    return (((h<<7)|(h>>57))&MASK)^w

def blank(n):return n<=25 or n>=746

def xyz(h,n):
    v=int(blank(n));return 0x200|(v<<7)|(h<<6)|((v^h)<<5)|(h<<4)|(v<<3)|((v^h)<<2)

def lnwords(n):return (((not(n&64))<<9)|((n&127)<<2),0x200|((n>>7)<<2))

def decode_ln(a,b):
    assert (a&3)==(b&3)==0 and (a>>9)!=((a>>8)&1) and (b>>5)==16
    return ((b>>2)&7)*128+((a>>2)&127)

# Full-frame geometry, all 57,600 groups and 288,000 ordered native beats.
mem=array('Q'); h=0
for line in range(1,751):
    nxt=line%750+1
    assert decode_ln(*lnwords(nxt))==nxt
    assert ((xyz(1,nxt)>>7)&1)==blank(nxt)
    if blank(line):continue
    for col in range(0,1280,16):
        pairs=[pixel(line,col+k) for k in range(16)]
        group=sum(pair<<(20*k) for k,pair in enumerate(pairs))
        beats=[(group>>(64*k))&MASK for k in range(5)]
        combined=sum(beat<<(64*k) for k,beat in enumerate(beats))
        assert [(combined>>(20*k))&0xfffff for k in range(16)]==pairs
        for w in beats:mem.append(w);h=fold(h,w)
assert len(mem)==N and len(mem)*8==2304000
assert N*8<BASE and BASE+8*N==0x632800
read=0
for word in mem:read=fold(read,word)
assert read==h
for i in [0,1,N//2,N-1]:
    test=0
    for j,w in enumerate(mem):test=fold(test,w^(1 if i==j else 0))
    assert test!=h
assert fold(fold(0,mem[0]),mem[1])!=fold(fold(0,mem[1]),mem[0])
print('PASS: all frame addresses, 57600 groups, 288000 beats, readback fingerprint and injected single-bit errors.')
# Full 750-line frame admission. Model frame-level policy, including final CRC.
def accept(lines):
    count=0
    for cur,(n,crc_ok,geometry,amount) in enumerate(lines,1):
        if n!=cur%750+1 or not crc_ok or not geometry:return False
        count+=amount
    return len(lines)==750 and count==57600
lines=[(n%750+1,True,True,0 if blank(n) else 80) for n in range(1,751)]
assert accept(lines)
for i in [0,25,300,744,749]:
    bad=lines[:];n,_,g,a=bad[i];bad[i]=(n,False,g,a);assert not accept(bad)
    bad=lines[:];n,c,_,a=bad[i];bad[i]=(n,c,False,a);assert not accept(bad)
    bad=lines[:];n,c,g,a=bad[i];bad[i]=(2 if n!=2 else 3,c,g,a);assert not accept(bad)
assert not accept(lines[:-1]);bad=lines[:];bad[25]=(27,True,True,79);assert not accept(bad)
print('PASS: complete-frame acceptance; CRC, last blanking-line, LN, length and geometry rejects.')
# Independent scheduler/ordered-response reference. One elastic slot and
# client credits; fake MIG has variable command stalls / in-order responses.
for seed in range(20):
    rng=random.Random(seed); q=deque(); slot=None; pending=[0,0]; issued=[0,0]; returned=[0,0];
    expect=[deque(),deque()]; owner=0; chunk=0; idle=0; accepted=0
    limit=[2000,1100]; credits=[32,16]
    for t in range(40000):
        native_ready=rng.random()>.25
        old_slot=slot
        ready=slot is None or native_ready
        if slot is not None and native_ready:
            ident,num=slot;q.append((t+rng.randrange(1,30),ident,num));slot=None;accepted+=1
        if q and q[0][0]<=t and rng.random()>.15:
            _,ident,num=q.popleft();assert expect[ident].popleft()==num
            pending[ident]-=1;returned[ident]+=1
        offered=[issued[k]<limit[k] and pending[k]<credits[k] and rng.random()>.12 for k in (0,1)]
        if ready:
            urgent=bool(rng.randrange(12)==0 and offered[0])
            c=0 if urgent else owner if offered[owner] else (1-owner if offered[1-owner] and idle==4 else None)
            if c is not None:
                slot=(c,issued[c]);expect[c].append(issued[c]);issued[c]+=1;pending[c]+=1;idle=0
                if c!=owner:owner=c;chunk=1
                elif chunk==127:owner=1-owner;chunk=0
                else:chunk+=1
            elif not offered[owner] and offered[1-owner]:idle=min(4,idle+1)
            elif not offered[1-owner]:idle=0
        else:assert slot==old_slot
        assert len(q)<=48 and all(0<=pending[k]<=credits[k] for k in (0,1))
        if returned==limit:break
    assert issued==returned==limit and accepted==sum(limit) and not q and slot is None
print('PASS: 20 randomized ordered-response/command-backpressure scheduler cases.')
