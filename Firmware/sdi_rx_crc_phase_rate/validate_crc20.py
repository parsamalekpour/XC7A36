"""Independent executable reference checks. Does not simulate FPGA routing.
Validates CRC XOR masks, timing windows, alignment of raw bits, line checks,
and deliberately corrupted samples/CRC words/markers.
"""
import re,random
from pathlib import Path
from functools import reduce

MASK=(1<<18)-1
def reverse18(x):
    return int(f"{x:018b}"[::-1],2)
def crc_ref(ws):
    # Normal polynomial x^18+x^5+x^4+1, in MSB-oriented storage.
    r=0
    for w in ws:
        for i in range(10):
            fb=((r>>17)^(w>>i))&1
            r=((r<<1)&MASK)^(0x31 if fb else 0)
    return reverse18(r)
def reflected_step(r,w):
    for i in range(10):
        r=(r>>1)^(0x23000 if (r^(w>>i))&1 else 0)
    return r
def crcwords(crc):
    return (((~(crc>>8)&1)<<9)|(crc&511),
            ((~(crc>>17)&1)<<9)|((crc>>9)&511))

src=Path(__file__).with_name('crc18_split.v').read_text()
masks={}
for part,k,m in re.findall(r"part_([ab])\[(\d+)\] = \^\(a & 28'h([0-9a-f]+)\)",src):
    masks[(part,int(k))]=int(m,16)
assert len(masks)==36
def masked(r,w):
    a=(r<<10)|w
    return sum((((a&masks['a',i]).bit_count()^(a&masks['b',i]).bit_count())&1)<<i for i in range(18))

def xyz(h,v=0,f=0):
    return 0x200|(f<<8)|(v<<7)|(h<<6)|((v^h)<<5)|((f^h)<<4)|((f^v)<<3)|((f^v^h)<<2)
def trs(h):
    x=xyz(h)
    return [0x3ff,0x3ff,0,0,0,0,x,x]
def make_line(n,length,flip_c=False,flip_y=False,flip_crc=False,bad_eav=False):
    c=[64+(i*3+n)%850 for i in range(1920)]
    y=[64+(i+n)%800 for i in range(1920)]
    ln0=(int(not(n&64))<<9)|((n&127)<<2)
    ln1=0x200|((n>>7)&15)<<2
    tail=[0x3ff,0,0,xyz(1),ln0,ln1]
    c0,c1=crcwords(crc_ref(c+tail)); y0,y1=crcwords(crc_ref(y+tail))
    data=[w for pair in zip(c,y) for w in pair]+trs(1)+[ln0,ln0,ln1,ln1,c0,y0,c1,y1]
    if flip_c:data[10]^=1
    if flip_y:data[55]^=2
    if flip_crc:data[3855]^=0x200
    if bad_eav:data[3847]^=4
    data += [0x200,0x040]*((length-len(data)-8)//2)+trs(0)
    assert len(data)==length
    return data

def check(w):
    structural=w[3840:3848]==trs(1) and w[-8:]==trs(0)
    if not structural:return (0,0,0,0,1)
    c=crcwords(crc_ref(w[:3852:2])); y=crcwords(crc_ref(w[1:3852:2]))
    c_bad=int(c!=(w[3852],w[3854])); y_bad=int(y!=(w[3853],w[3855]))
    return (1,y_bad,c_bad,int(c_bad or y_bad),0)

def scramble(words,offset,flip_raw_at=None):
    out=[]
    s=[0]*9; z=0
    # Scramble a non-aligned prefix too, then the words.
    for d in [0]*offset+[int((w>>i)&1) for w in words for i in range(10)]:
        a=d^s[4]^s[8]; s=[a]+s[:8]; z^=a; out.append(z)
    if flip_raw_at is not None:out[flip_raw_at]^=1
    return out
def reverse_lanes(s):
    return [b for i in range(0,len(s),5) for b in s[i:i+5][::-1]]
def decode20(raw):
    prev=0
    for k in range(0,len(raw)-19,20):
        z=sum(raw[k+i]<<i for i in range(20))
        a=(z<<10)|prev
        prev=z>>10
        d=0
        for i in range(20):
            d|=((a>>(i+10)^a>>(i+9)^a>>(i+5)^a>>(i+4)^a>>(i+1)^a>>i)&1)<<i
        yield d

def align20(raw):
    # 100-bit history plus matching delayed candidate/marker in RTL.
    history=0; phase=None; pairs=[]; saves=[]; eavs=[]
    for k,d in enumerate(decode20(raw)):
        history=(history>>20)|(d<<80)
        if k<15:continue
        if phase is None:
            for p in range(20):
                h=(history>>p)&((1<<80)-1)
                if h&((1<<60)-1)==0xfffff and h>>60==(xyz(0)|(xyz(0)<<10)):
                    phase=p
                    break
            continue
        h=(history>>phase)&((1<<80)-1)
        pair=h>>60
        marker=(h&((1<<60)-1))==0xfffff
        pairs.append(pair)
        saves.append(marker and pair==(xyz(0)|(xyz(0)<<10)))
        eavs.append(marker and pair==(xyz(1)|(xyz(1)<<10)))
    return pairs,saves,eavs

def check_pairs(pairs,saves,eavs):
    # Cycle-level aligned pair CRC and structure checker. The model
    # evaluates all completed lines; RTL starts counters after acquisition.
    result=[]
    c=y=0
    bc=by=False
    for j,(p,s,e) in enumerate(zip(pairs,saves,eavs)):
        pos=j%2200; lo=p&1023; hi=p>>10
        if pos==0:c=y=0;bc=by=False; eav=False; unexpected=False
        if pos<1926:
            c=masked(c,lo);y=masked(y,hi)
        if e:
            if pos==1923:eav=True
            else:unexpected=True
        if pos==1926:
            bc=lo!=crcwords(c)[0];by=hi!=crcwords(y)[0]
        if pos==1927:
            bc=bc or lo!=crcwords(c)[1];by=by or hi!=crcwords(y)[1]
        if s and pos!=2199:unexpected=True
        if pos==2199:
            result.append((1,int(by),int(bc),int(bc or by),0) if s and eav and not unexpected else (0,0,0,0,1))
    return result

def run():
    rng=random.Random(611)
    for _ in range(1000):
        c=rng.randrange(1<<18); w=rng.randrange(1024)
        assert masked(c,w)==reflected_step(c,w)
    vectors=[make_line(1,4400),make_line(2,4400,flip_c=True),make_line(3,4400,flip_y=True),
             make_line(4,4400,flip_c=True,flip_y=True),make_line(5,4400,flip_crc=True),
             make_line(6,4400,bad_eav=True)]
    expected=[(1,0,0,0,0),(1,0,1,1,0),(1,1,0,1,0),(1,1,1,1,0),(1,1,0,1,0),(0,0,0,0,1)]
    assert [check(w) for w in vectors]==expected
    stream=[0x200,0x40]*32+trs(0)+sum(vectors,[])+[0x155]*24
    for offset in range(20):
        raw=scramble(stream,offset)
        if offset%2:
            raw=reverse_lanes(raw[:len(raw)//20*20])
            raw=reverse_lanes(raw)
        pairs,saves,eavs=align20(raw)
        words=[w for p in pairs for w in (p&1023,p>>10)]
        assert words[:6*4400]==sum(vectors,[]),offset
        assert check_pairs(pairs,saves,eavs)[:6]==expected,offset
    print("PASS: 1000 CRC masks, all 20 pair phases, 2200 pair lines, clean/corrupt Y/C/CRC/framing.")
if __name__=='__main__':run()
