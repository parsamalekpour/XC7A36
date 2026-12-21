"""Static pin/geometry checks and independent RAM test protocol model.
Not a Verilog/PHY simulation.
"""
import csv,random,re
from pathlib import Path
p=Path(__file__).parent
rows=list(csv.DictReader((p/'mig_pin_map.csv').open()))
pins={r['MIG signal (actual U8 pin order)']:r['FPGA pin'] for r in rows}
assert len(rows)==len(set(pins.values()))==39
assert [pins[f'ddr3_dq[{i}]'] for i in range(8)]==['B6','B7','C6','D8','E7','C5','E5','E6']
assert [pins[f'ddr3_addr[{i}]'] for i in range(16)]==['G3','J4','G2','G6','H4','J2','A1','K1','B1','H2','B2','C1','F1','H1','E1','G1']
assert all(pin not in pins.values() for pin in ('F4','D7','F6','F5','J3','D4','D5'))
x=(p/'mig_fixed_pins.xdc').read_text()
assert dict((port,pin) for pin,port in re.findall(r'PACKAGE_PIN (\w+) \[get_ports \{([^}]+)\}\]',x))==pins
t=(p/'check_memory_pinout.tcl').read_text()
for port,pin in pins.items():assert f'{{{port}}} {pin}' in t
assert 2**(16+10+3)==512*1024*1024
assert 2**21*8==16*1024*1024 and 2**26*8==512*1024*1024
mask=(1<<64)-1
def value(i,sweep):
    lo=((0b101001<<26)|i)^0x39C5A670
    return (((~lo&0xffffffff)<<32)|lo)^(mask if sweep else 0)
assert len({value(i,0) for i in range(10000)})==10000
assert all(value(i,0)^value(i,1)==mask for i in (0,1,2**21-1,2**26-1))
assert (2**26-1)*8==0x1ffffff8
# Mock handshake model for deterministic address-based test. Holds write
# data until accepted, issues command after that, compares later.
def execute(inject=False, alias=False):
    rng=random.Random(123)
    mem={}
    for sweep in (0,1):
        for i in range(256):
            while rng.randrange(4)==0:pass
            w=value(i,sweep)
            while rng.randrange(4)==0:pass
            mem[i & 127 if alias else i]=w
        for i in range(256):
            while rng.randrange(4)==0:pass
            read=mem[i & 127 if alias else i]
            if inject and i==37:read^=1
            if read!=value(i,sweep):return i*8
    return None
assert execute() is None
assert execute(inject=True)==296
assert execute(alias=True)==0
for cfg_rate in (33e6,50e6,65e6,100e6):
    seconds=2**24/cfg_rate
    y1=round(100e6*seconds/2048)
    y3=round(148.5e6*seconds/2048)
    assert abs(148.5*y1/y3-100)<0.02
    assert 2*y3-(y3>>4)<=3*y1<=2*y3+(y3>>4)
print("PASS: 39-pin mapping, address geometry, reference pattern, injected corruption/alias detection, clock ratio model.")
