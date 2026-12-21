"""Independent bank/read-pipeline model, not HDL simulation or timing signoff."""
from collections import deque
from pathlib import Path
import random,re
N=25
def simulate(seed):
    rng=random.Random(seed)
    mem=[[0]*N for _ in range(4)]
    valid_ids={0}
    play=0;pending=None;cap=None;pub=None
    req=resp=out_pos=0
    queue=deque();p1=p2=None
    frame_id=0;next_id=1
    capture_pos=0;readback_pos=0;cap_mode=None;cap_id=None
    done=0;switches=0;repeats=0;rejects=0;published=0;superseded=0;same_edge=0
    stall_count=0;counts=[]
    for cycle in range(30000):
        # Decisions use the old ownership state, as at an RTL clock edge.
        assert pending is None or pending!=play
        assert cap is None or (cap!=play and cap!=pending and cap!=0)
        free=next(k for k in (1,2,3) if k!=play and k!=pending)
        boundary=req==resp==out_pos==N and not queue and p1 is None and p2 is None
        take=boundary and pending is not None
        old_play=play;old_pending=pending
        if pub is not None:
            b,pid=pub
            assert b not in (0,old_play,old_pending) and cap is None
            assert all(x==pid for x in mem[b])
            assert pid in valid_ids
        # Commit previously pipelined responses before next read request.
        if p2 is not None:
            b,pos,pid=p2
            assert b==play and pos==out_pos and pid==frame_id and pid in valid_ids
            out_pos+=1
            if out_pos==N:done+=1
        p2,p1=p1,None
        if queue and rng.random()<(0.42 if seed%2 else 0.72):
            b,i=queue.popleft()
            assert b==play and i==resp
            # Read memory at RETURN time, deliberately stricter than prefetch.
            p1=(b,i,mem[b][i]);resp+=1
        if req<N and len(queue)<5:
            if rng.random()<(0.48 if seed%2 else 0.8):
                queue.append((play,req));req+=1
            else:stall_count+=1
        # Simulate exact whole-frame drain before a new bank is selected.
        if boundary:
            assert req==resp==out_pos==N
            if take:
                play=old_pending;pending=None;switches+=1
            elif play:repeats+=1
            frame_id=mem[play][0]
            assert frame_id in valid_ids and all(x==frame_id for x in mem[play])
            req=resp=out_pos=0
        # Publish newer complete candidate, including the take/publish race.
        if pub is not None:
            b,pid=pub
            if take:same_edge+=1
            if old_pending is not None and not take:superseded+=1
            pending=b;published+=1
            pub=None
            skip_start=True
        else:skip_start=False
        # Model independent input frame timing and faults, payload streamed
        # incrementally; verification reads the memory before publication.
        silence=(10000<=cycle<16000)
        if cap is None and not skip_start and not silence and rng.random()<0.5:
            cap=free;cap_id=next_id;next_id+=1;cap_mode='write'
            capture_pos=readback_pos=0
            assert cap not in (play,pending,0)
        elif cap_mode=='write' and cap is not None and not silence:
            if rng.random()<0.025:
                # A partially written bank is rejected; never publish.
                cap=None;cap_mode=None;rejects+=1
            elif rng.random()<0.8:
                mem[cap][capture_pos]=cap_id;capture_pos+=1
                if capture_pos==N:
                    # Reject corrupted input or a later readback mismatch.
                    cap_mode='readback' if rng.random()<0.85 else 'reject'
        elif cap is not None and cap_mode in ('readback','reject'):
            if cap_mode=='reject' or rng.random()<0.01:
                cap=None;cap_mode=None;rejects+=1
            elif rng.random()<0.8:
                assert mem[cap][readback_pos]==cap_id
                readback_pos+=1
                if readback_pos==N:
                    valid_ids.add(cap_id)
                    pub=(cap,cap_id);cap=None;cap_mode=None
        if cycle in (11000,15000):counts.append((switches,done,repeats))
    assert counts[0][0]==counts[1][0],('unexpected switch in silence',counts)
    assert counts[1][1]>counts[0][1] and counts[1][2]>counts[0][2]
    assert done>300 and switches>0 and rejects>0 and published>=switches
    # At end there's at most one waiting frame, not counting publish pulse.
    assert published==switches+superseded+int(pending is not None)
    return (done,switches,repeats,rejects,same_edge,stall_count)
tot=[0]*6
for seed in range(100):
    tot=[a+b for a,b in zip(tot,simulate(seed))]
assert tot[4]>0
# Explicit simultaneous take+publish and pending replacement ownership cases.
for active in range(4):
    for pending in (None,1,2,3):
        if pending==active:continue
        writer=next(b for b in (1,2,3) if b not in (active,pending))
        for take in (False,True):
            if take and pending is None:continue
            new_active=pending if take else active
            new_pending=writer
            assert new_active!=new_pending and writer!=0
# Full geometry and actual native bank stride.
assert 1280*720*20//8==288000*8==2304000
assert 288000%5==0
ranges=[(b<<22,(b<<22)+288000*8-1) for b in range(4)]
assert all(ranges[i][1]<ranges[i+1][0] for i in range(3))
assert ranges[-1][1]<512*1024*1024
# Check integration names/ports from actual source (not a Verilog parser).
root=Path(__file__).parent
top=(root/'sdi_rx_ddr_live_top.v').read_text()
for module,inst in [('ddr_live_player','u_player'),('ddr_live_capture','u_capture'),('live_frame_slots','u_slots')]:
    source=(root/(module+'.v')).read_text()
    decl=source.split('module '+module,1)[1]
    if decl.startswith(' #('):decl=decl.split(')(',1)[1]
    else:decl=decl.split('(',1)[1]
    decl=decl.split(');',1)[0]
    decl=re.sub(r'\b(input|output|wire|reg)\b|\[[^]]*\]|=\s*\d+', '', decl)
    ports={x.strip() for x in decl.split(',')}
    actual=re.search(r'\b'+module+r'\s+'+inst+r'\s*\((.*?)\);',top,re.S)
    assert actual,(module,inst)
    names=re.findall(r'\.([a-zA-Z_]\w*)\s*\(',actual.group(1))
    assert len(names)==len(set(names)) and set(names)==ports,(module,ports-set(names),set(names)-ports)
base=root.parent/'sdi_rx_ddr_720p60'/'sdi_rx_ddr_top.v'
if base.exists():
    ports=lambda t: t.split(')(\n',1)[1].split(');',1)[0]
    assert ports(base.read_text())==ports(top)
print('PASS: 3,000,000 randomized ownership/pipeline cycles; output frames=%d, switches=%d, repeats=%d, rejections=%d, simultaneous take/publish=%d, simulated request stalls=%d'%tuple(tot))
print('PASS: output continues during silence; no mixed frame, pending overwrite, protected-bank write, or unverified frame publication in model.')
print('PASS: full address geometry, named-port integration and unchanged board ports (if previous top available).')
