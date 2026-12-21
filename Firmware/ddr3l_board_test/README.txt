XC7A35 / 3G-SDI FPGA - DDR3L BRING-UP
====================================
Standalone two-phase bench diagnostic for board schematic pages 6 & 10.
No SDI stream or external optical source needed. Both SDI chips held reset.

FIRST CHECK HARDWARE, THEN RUN THE CLOCK-ONLY PROJECT
- U8 = MT41K512M8DA-107 IT:P (4Gb/512MiB x8); confirm actual installed.
- Bank35 VCCO and RAM must be 1.35V. Measure VTT and VTTREF near U9;
  both expected approximately 0.675V during normal operation.
- Y1 part on schematic = SiT8008BI-73-XXS-100.000000, powered from 1.35V.
  Manufacturer XX variant range is 2.25-3.63V; the standard 1.8V
  variant also does not specify 1.35V. Confirm actual fitted part and
  supply. Do not raise DDR3/FPGA bank voltage or short C28/C89 blindly.
  C28 series 33pF + C89 shunt 33pF gives no defined DC bias.
  Even a functioning frequency diagnostic is NOT evidence that this
  oscillator/circuit is within its electrical operating conditions.
- If hardware does not match the schematic, share actual changes.
  The clock test only reads F4 via SSTL135, requiring VCCO=1.35V and
  VREF~0.675V; no DDR3 pin is driven. R18 keeps memory RESET_N low
  and unused FPGA pins are set to PULLNONE. Do not connect any new
  oscillator/rail directly until its input level compatibility is checked.
- The previous SDI TX project established that Y3 on pins N17/P18
  is usable as a nominal 148.5MHz reference on your board.

1) Extract to D:/FPGA/ddr3l_board_test
2) Vivado Tcl Console:
       source D:/FPGA/ddr3l_board_test/create_clock_project.tcl
3) Synthesize, implement, review timing/DRCs, generate bitstream.
   Only the existing Y3 diagnostic path uses its inherited nonclock
   fabric-route override; F4 is MRCC and uses dedicated routing.
   Program matching .bit/.ltx. Wait 2 seconds; solid LED = clock
   frequency roughly correct; blinking = absent, out of range or
   measurement not ready.
4) Hardware Manager Tcl:
       source D:/FPGA/ddr3l_board_test/read_clock.tcl
   Send results. Two asynchronous divided clocks are counted during
   the same independent CFGMCLK window. Frequency derived from ratio
   to Y3 = 148.5MHz * Y1_edges / Y3_edges. Expected about 100 MHz;
   if Y3 absent, Y1_edges still indicate activity but not calibrated frequency.
   This does not measure jitter, duty cycle, amplitude or waveform.

PHASE 2: MIG AND RAM TEST
After clock hardware is confirmed, follow MIG_SETUP.txt to configure
MIG on your actual Vivado version. The native UI and pin map are supplied,
not a fabricated or precompiled memory-controller .prj. Start with
16 MiB, 2 address-dependent complementary patterns; later run all
512 MiB. Data DQ mapping follows actual U8 pins. Compare error halts
at first failure and captures address/expected/actual data. DDR3 timing
margin and simultaneous streaming bandwidth are separate tests.

TEST STATUS
Reference/model/pin/Tcl sanity checks are included. No Vivado or FPGA HDL
simulator was available when preparing the kit; run included HDL
testbench locally if desired. Neither project has been synthesized,
routed or programmed on this hardware. No DDR3 DRC is waived.
