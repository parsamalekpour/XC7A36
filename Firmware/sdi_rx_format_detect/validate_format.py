"""Executable independent event-level model, not HDL simulation or timing signoff."""
FORMATS = [
    # expected code, total 10-bit words, active words, total lines, interlaced, HD
    (1,1728,1440,625,True,False),
    (2,1716,1440,525,True,False),
    (3,3960,2560,750,False,True),
    (4,3300,2560,750,False,True),
    (5,5280,3840,1125,True,True),
    (6,4400,3840,1125,True,True),
    (7,5500,3840,1125,False,True),
    (8,5280,3840,1125,False,True),
    (9,4400,3840,1125,False,True),
    (12,8250,2560,750,False,True),
    (13,7920,2560,750,False,True),
    (14,6600,2560,750,False,True),
    (15,5500,3840,1125,True,True),
]
LINE_KIND = {
    (False,1444,1728):1, (False,1444,1716):2,
    (True,2568,3960):3, (True,2568,3300):4,
    (True,2568,8250):10,(True,2568,7920):11,(True,2568,6600):12,
    (True,3848,5280):5, (True,3848,4400):6,(True,3848,5500):7,
}
INTERLACE={(1,625):1,(2,525):2,(5,1125):5,(6,1125):6,(7,1125):15}
PROGRESSIVE={(3,750):3,(4,750):4,(5,1125):8,(6,1125):9,(7,1125):7,
             (10,750):12,(11,750):13,(12,750):14}
def raster(total,active,lines,interlaced,hd,frames=4):
    # Timestamps of EAV/SAV detection: offset to end of TRS cancels.
    # Start at a nonzero line to validate initial partial-frame rejection.
    for n in range(lines*frames):
        y=(n+51)%lines
        f=int(interlaced and y>=lines//2)
        v=int((y<20 or lines//2<=y<lines//2+20) if interlaced else y<30)
        t=n*total
        yield t,t-(active+(8 if hd else 4)),hd,f,v
def identify(events):
    prev_eav=None
    previous_kind=stable_lines=0
    f_lines=v_lines=0
    previous_f=previous_v=f_primed=v_primed=f_seen=0
    out=[]
    for eav,sav,hd,f,v in events:
        k=0 if prev_eav is None else LINE_KIND.get((hd,eav-sav,eav-prev_eav),0)
        prev_eav=eav
        same=k!=0 and k==previous_kind
        emitted=0
        if previous_f and not f:
            if f_primed and same and stable_lines>=f_lines:
                emitted=INTERLACE.get((k,f_lines),0)
            f_lines=1
            f_primed=1
        else: f_lines=min(f_lines+1,2047)
        if not previous_v and v:
            if v_primed and same and stable_lines>=v_lines and not f_seen and not f:
                emitted=PROGRESSIVE.get((k,v_lines),0)
            v_lines=1
            v_primed=1
            f_seen=f
        else:
            v_lines=min(v_lines+1,2047)
            f_seen=f_seen or f
        stable_lines=min(stable_lines+1,2047) if same else int(k!=0)
        previous_kind,previous_f,previous_v=k,f,v
        if emitted: out.append(emitted)
    return out

def rate_group(count):
    if 3200<=count<=3550:return 1
    if 17600<=count<=19500:return 2
    if 35200<=count<=39000:return 3
    return 0
def led(geometry,rate,enable3g=True):
    if rate==1 and geometry in (1,2):return geometry
    if rate==2 and 3<=geometry<=15:return geometry
    if rate==3:return {8:10,9:11}.get(geometry,31) if enable3g else 31
    return 30
for code,total,active,lines,interlaced,hd in FORMATS:
    events=list(raster(total,active,lines,interlaced,hd))
    result=identify(events)
    assert len(result)>=2 and set(result)=={code},(code,result)
    wrong_active=identify(raster(total,active+2,lines,interlaced,hd))
    assert not wrong_active,(code,wrong_active)
    wrong_lines=identify(raster(total,active,lines+1,interlaced,hd))
    assert not wrong_lines,(code,wrong_lines)
for hz,expected in [(27e6,1),(148.5e6,2),(148.5e6/1.001,2),(297e6,3),(297e6/1.001,3),(10e6,0)]:
    assert rate_group(round(hz/8/1000))==expected
assert led(8,2)==8 and led(9,2)==9 and led(8,3)==10 and led(9,3)==11
assert led(8,3,False)==31 and led(0,3)==31 and led(0,2)==30
print('PASS: 13 raster geometries, active widths, total line counts, integer/fractional clock rate groups, LED code mapping')
