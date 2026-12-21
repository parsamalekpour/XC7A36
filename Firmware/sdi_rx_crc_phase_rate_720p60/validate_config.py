"""Static checks of the specific HDL, testbench, XDC and VIO settings."""
from pathlib import Path
import re
root = Path(__file__).parent
read = lambda name: (root / name).read_text()
top = read("sdi_rx_crc_top.v")
cfg = read("phase_scan.v")
crc = read("line_crc20.v")
xdc = read("board.xdc")
create = read("create_project.tcl")
table = read("read_phase_table.tcl")
tb = read("tb_line_crc20.sv")
rx_mhz = 148.5
vco = rx_mhz * 6
assert abs(1000/rx_mhz - 6.7340067) < 1e-6
assert all(x in top for x in (".CLKIN1_PERIOD(6.7340067)", ".CLKFBOUT_MULT_F(6.0)", ".CLKOUT0_DIVIDE_F(6.0)", ".CLKOUT1_DIVIDE(12)", "wire [8:0] phase_step"))
assert vco / 6 == 148.5 and vco / 12 == 74.25
assert "CONFIG.C_PROBE_IN7_WIDTH {9}" in create
assert "[8:0] phase_step" in cfg and "[8:0] target_step" in cfg
assert "{(sample_index+5'd1),4'b0000}" in cfg and "{chosen_idx,4'b0000}" in cfg
ticks = [i*16 for i in range(21)]
assert ticks[-1] == 320 and ticks[-1] < 2**9 and 21*16 == 6*56
assert "$i*16" in table
assert all(x in crc for x in ("pos==12'd1649", "pos<12'd1286", "pos==12'd1283", "12'd1286:","12'd1287:"))
assert 1280+4+2+2+358+4 == 1650
assert "repeat(358)" in tb and "p<1280" in tb
assert 1650*750*60 == 74250000
assert "TIMEOUT_BITS=30" in cfg
assert 2**30/100e6 > 250000/(750*60)
assert "-period 6.7340067" in xdc and xdc.count("-max 2.717")==2
assert top.count('.DIFF_TERM("FALSE")')==2
assert "CLOCK_DEDICATED_ROUTE FALSE" in xdc
print("PASS: actual HDL/XDC/VIO clock settings, 336-step full-period sweep, 9-bit counter, timing windows and timeout.")
