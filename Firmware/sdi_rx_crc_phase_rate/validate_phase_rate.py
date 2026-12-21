"""Software reference of V4 selection logic; independent from HDL simulation."""
import random
N=21
def rtl(rows):
    valid=[r is not None for r in rows]
    clean=[r==(0,0) for r in rows]
    score=[(r[0]+16*r[1]) if r is not None else 0 for r in rows]
    run=best=end=idx=0
    for _ in range(2*N):
        if clean[idx]:
            run=min(N,run+1)
            if run>best:best,end=run,idx
        else:run=0
        idx=(idx+1)%N
    if best:return (end-(best-1)//2)%N
    bestsingle=None; besttriple=None
    for i in range(N):
        if valid[i] and (bestsingle is None or score[i]<score[bestsingle]):
            bestsingle=i
        if valid[i] and valid[(i-1)%N] and valid[(i+1)%N]:
            key=(2*score[i]+score[(i-1)%N]+score[(i+1)%N],score[i])
            if besttriple is None or key<besttriple[0]:besttriple=key,i
    return besttriple[1] if besttriple else bestsingle

def independent(rows):
    good=[i for i in range(N) if rows[i]==(0,0)]
    if good:
        if len(good)==N:return set(range(N))
        runs=[]
        for start in good:
            if (start-1)%N in good:continue
            span=0
            while (start+span)%N in good:span+=1
            runs.append((span,(start+span//2)%N,(start+(span-1)//2)%N))
        m=max(r[0] for r in runs)
        return {p for n,a,b in runs if n==m for p in (a,b)}
    def s(i):
        b,f=rows[i];return b+16*f
    eligible=[i for i in range(N) if rows[i] is not None]
    tri=[i for i in eligible if (i-1)%N in eligible and (i+1)%N in eligible]
    if tri:return {min(tri,key=lambda i:(2*s(i)+s((i-1)%N)+s((i+1)%N),s(i),i))}
    return {min(eligible,key=lambda i:(s(i),i))} if eligible else {None}

rng=random.Random(67)
samples=[[None]*N,[(0,0)]*N,[(10+abs(i-9)*10,0) for i in range(N)],
         [(0,0) if i in (18,19,20,0,1,2) else (20,1) for i in range(N)]]
for _ in range(10000):
    samples.append([rng.choice([None,(0,0),(rng.randrange(100),rng.randrange(8))]) for _ in range(N)])
for rows in samples:
    assert rtl(rows) in independent(rows),rows
assert rtl(samples[2])==9
assert rtl(samples[3])==0
print("PASS: 10,004 phase score cases (clean circular runs, weighted triplets, timeout exclusion and fallback).")
