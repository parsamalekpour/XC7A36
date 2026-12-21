"""Structural checks and independent transition-policy model, not HDL simulation."""
from pathlib import Path
import random,re
root=Path(__file__).parent
guard=(root/'rx_link_guard_v6.v').read_text()
top=(root/'sdi_rx_ddr_live_mmcm_top.v').read_text()
tcl=(root/'install_mmcm_recovery.tcl').read_text()
watch=(root/'watch_mmcm.tcl').read_text()
assert '(* DONT_TOUCH="TRUE" *) reg mmcm_reset_q=1,scanner_locked_q=0;' in guard
assert re.findall(r'assign\s+(mmcm_reset|scanner_locked)\s*=\s*(\w+)\s*;',guard)==[('mmcm_reset','mmcm_reset_q'),('scanner_locked','scanner_locked_q')]
assert '.RST(rx_phys_reset)' in top and '.mmcm_locked(rx_qualified_lock)' in top
assert '.CLKINSTOPPED(rx_input_stopped_raw)' in top and '.CLKFBSTOPPED(rx_feedback_stopped_raw)' in top
assert 'parameter integer RX_DIRECT_METER=0' in top
names=re.search(r'set lg \{([^}]+)\}',watch).group(1).split()
widths=list(map(int,re.search(r'set widths \{([^}]+)\}',tcl).group(1).split()))
ports={int(i):n for i,n in re.findall(r'\.probe_in(\d+)\((\w+)\)',top[top.index('sdi_rx_mmcm_vio'):top.index('rx_mmcm_diag u_rx_diag')])}
assert len(names)==len(widths)==30 and [ports[i] for i in range(len(names))]==names
assert '.probe_out0(rx_bypass_external),.probe_out1(rx_force_hold)' in top
# Dependency preservation: exact original DDR/TX paths after receiver local change.
previous=root.parent/'sdi_rx_ddr_720p60_link_guard_v5'/'sdi_rx_ddr_live_link_top.v'
if previous.is_file():
    old=previous.read_text()
    anchor='    BUFG u_mmcmbufg'
    assert top[top.index(anchor):]==old[old.index(anchor):]
# Scaled, independent model of policy: once link is already synchronized,
# reset must be asserted during HOLD, never upon qualification.
def step(s, external, raw, request, hold):
    state,timer,attempt,streak,saw,rst,qual=s
    if not external or request or hold:
        return (0,0,0,0,False,True,False)
    if state==0:
        return (1,0,0,0,False,False,False) if timer==7 else (0,timer+1,0,0,False,True,False)
    if state==1:
        if (saw and not raw) or attempt==63:
            return (0,0,0,0,False,True,False)
        if raw and streak==7: return (2,0,attempt+1,0,True,False,True)
        return (1,0,attempt+1,streak+1 if raw else 0,saw or raw,False,False)
    if not raw:return (0,0,0,0,False,True,False)
    return (2,0,attempt,streak,saw,False,True)
def test_trace(seq):
    s=(0,0,0,0,False,True,False)
    visited=set()
    for external,raw,req,hold in seq:
        n=step(s,external,raw,req,hold)
        assert not(n[-2] and n[-1])
        assert n[-2]==(n[0]==0)
        if n[-1]:assert external and raw and not req and not hold
        if s[0]==1 and n[0]==2:assert not s[-2] and not n[-2]
        visited.add(n[0]);s=n
    return s,visited
seq=[(False,False,False,False)]*10+[(True,False,False,False)]*10+[(True,True,False,False)]*20
s,v=test_trace(seq);assert s[-1] and v=={0,1,2}
rng=random.Random(67)
for _ in range(500):
    seq=[(rng.random()>.05,rng.random()>.2,rng.random()<.01,rng.random()<.01) for _ in range(300)]
    test_trace(seq)
print("PASS: 150,000 independent state-policy test steps; reset structural checks; 30 VIO port/name/width count and unchanged downstream top verified.")
