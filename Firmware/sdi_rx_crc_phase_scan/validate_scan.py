"""Check the exact circular run selection algorithm and tap arithmetic.
This is a software reference model, NOT RTL/Vivado simulation.
"""
import random
N=21
def rtl(mask):
    run=best=end=idx=0
    for _ in range(2*N):
        if (mask>>idx)&1:
            run=min(N,run+1)
            if run>best:
                best,end=run,idx
        else:run=0
        idx=(idx+1)%N
    if not best:return None,0
    raw=end+N-((best-1)//2)
    return (raw-N if raw>=N else raw),best
def reference(mask):
    lengths=[]
    for start in range(N):
        run=0
        while run<N and ((mask>>((start+run)%N))&1):run+=1
        lengths.append(run)
    return max(lengths)
rng=random.Random(297)
samples=[0,(1<<21)-1, sum(1<<i for i in [18,19,20,0,1,2]), 1<<20, 1]
samples += [rng.getrandbits(21) for _ in range(20000)]
for m in samples:
    center,length=rtl(m)
    assert length==reference(m),(m,center,length)
    if center is not None:
        assert (m>>center)&1 and 0<=center<21
        assert center*8<=160
assert rtl(samples[2])==(0,6)
assert abs(1e12/(56*891e6)*168-1e12/297e6)<1e-8
print('PASS: circular longest-eye selection, 20,005 phase masks; 168 fine steps per clock period.')
