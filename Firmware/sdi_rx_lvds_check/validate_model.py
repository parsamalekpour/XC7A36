"""Independent executable reference for the decoder + sliding TRS detector.
Does not simulate or prove FPGA I/O timing, nor simulate Verilog primitives.
"""
from random import Random

def bits(w):
    return [(w >> i) & 1 for i in range(10)]

def xyz(f,v,h):
    return 0x200 | f<<8 | v<<7 | h<<6 | (v^h)<<5 | (f^h)<<4 | (f^v)<<3 | (f^v^h)<<2

def encode(stream):
    h = [0]*9
    z = 0
    out=[]
    for d in stream:
        s=d^h[4]^h[8]
        h=[s]+h[:8]
        z^=s
        out.append(z)
    return out

def decode_blocks(raw):
    prev=[0]*10
    for i in range(0,len(raw),10):
        w=raw[i:i+10]
        if len(w)!=10: break
        a=prev+w
        yield [a[b+10]^a[b+9]^a[b+5]^a[b+4]^a[b+1]^a[b] for b in range(10)]
        prev=w

def intword(b):
    return sum(x<<i for i,x in enumerate(b))

def valid(w):
    return w==xyz((w>>8)&1,(w>>7)&1,(w>>6)&1)

def scan(raw):
    # Match exact windows used in RTL, with the same 15-cycle startup mask.
    history=[0]*90
    sav=eav=0
    for cycle,w in enumerate(decode_blocks(raw)):
        history=history[10:]+w
        if cycle<15: continue
        found=set()
        for p in range(10):
            sd=[intword(history[40+p+j:40+p+j+10]) for j in range(0,40,10)]
            hd=[intword(history[p+j:p+j+10]) for j in range(0,80,10)]
            if sd[:3]==[0x3ff,0,0] and valid(sd[3]):
                found.add((sd[3]>>6)&1)
            if hd[:6]==[0x3ff,0x3ff,0,0,0,0] and hd[6]==hd[7] and valid(hd[6]):
                found.add((hd[6]>>6)&1)
        sav+=0 in found
        eav+=1 in found
    return sav,eav

def flatten(words):
    return [b for w in words for b in bits(w)]

def reverse_lanes(s):
    return [b for i in range(0,len(s),5) for b in s[i:i+5][::-1]]

def run():
    for offset in range(10):
        data=[0]*offset+flatten([0x155]*24)
        for f in range(2):
            for v in range(2):
                for h in range(2):
                    x=xyz(f,v,h)
                    data+=flatten([0x3ff,0,0,x]+[0x155]*24)
                    data+=flatten([0x3ff,0x3ff,0,0,0,0,x,x]+[0x155]*24)
        data+=flatten([0x155]*24)
        raw=encode(data)
        assert [x for block in decode_blocks(raw) for x in block]==data[:len(data)//10*10]
        assert scan(raw)==(8,8),(offset,scan(raw))
        # Verify receive-side reverse-lane hypothesis restores bit sequence.
        reversed_raw=reverse_lanes(raw[:len(raw)//10*10])
        assert scan(reverse_lanes(reversed_raw))==(8,8)
        bad=[0]*offset+flatten([0x155]*24+[0x3ff,0,0,xyz(0,0,0)^4]+[0x155]*24+
                [0x3ff,0x3ff,0,0,0,0,xyz(0,0,1)^4,xyz(0,0,1)^4]+[0x155]*24)
        assert scan(encode(bad))==(0,0)
    rng=Random(12)
    assert scan([0]*10000)==(0,0)
    assert scan([rng.randrange(2) for _ in range(100000)])==(0,0)
    print("PASS: NRZI/descramble, 10 offsets, all XYZ combinations, SD/HD TRS, both lane orders, invalid parity and no-signal/random rejection")

if __name__=="__main__":
    run()
