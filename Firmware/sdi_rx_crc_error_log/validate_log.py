"""Independent checks for ST292 line-word format and 128-bit log packing."""
import random
from pathlib import Path
N=1125
for line in range(1,N+1):
    ln0=((1^((line>>6)&1))<<9)|((line&127)<<2)
    ln1=0x200|((line>>7)<<2)
    assert ((ln1>>2)&15)*128+((ln0>>2)&127)==line
    assert (ln0>>9)&1 != ((ln0>>8)&1) and not (ln0&3)
    assert ln1&0x3c3==0x200
# Mirrors the published packing map, with random vectors for field extraction.
fields=[("pos",0,12),("Y_line",12,11),("C_line",23,11),
        ("Y_LN_ok",34,1),("C_LN_ok",35,1),("Y_bad",36,1),("C_bad",37,1),
        ("frame",38,1),("crc",39,1),("Y_synd",40,18),("C_synd",58,18),
        ("Y_fmt",76,1),("C_fmt",77,1),("eav",78,1),("unexpected",79,1),
        ("crc_seen",80,1),("tick",88,32),("hyp",120,1),("dual",121,1)]
rng=random.Random(297)
for _ in range(5000):
    expected={n:rng.getrandbits(w) for n,_,w in fields}
    value=sum(expected[n]<<lo for n,lo,w in fields)
    assert value.bit_length()<=128
    got={n:(value>>lo)&((1<<w)-1) for n,lo,w in fields}
    assert got==expected
# Check gray code increments for asynchronous count visibility.
for count in range(64):
    a=count^(count>>1); b=(count+1)^((count+1)>>1)
    assert (a^b).bit_count()==1
# Generate a known mock VIO record for the Tcl decoder test.
r={"pos":2199,"Y_line":562,"C_line":562,"Y_LN_ok":1,"C_LN_ok":1,
   "Y_bad":1,"C_bad":1,"crc":1,"Y_synd":0x12345,"C_synd":0x23456,
   "eav":1,"crc_seen":1,"tick":123456789,"hyp":1,"dual":0}
sample=sum(r.get(n,0)<<lo for n,lo,w in fields)
print("PASS: 1,125 line numbers, 5,000 record formats, gray count steps.")
print(f"MOCK={sample:032X}")
