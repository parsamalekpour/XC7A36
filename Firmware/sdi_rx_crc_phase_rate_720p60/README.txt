HD-SDI RX CRC -- 720p59.94/60 phase-rate diagnostic
==================================================
Vivado target: XC7A35T-2CSG324C (xc7a35tcsg324-2).
Independent project derived from the hardware-tested V4 1080p60
receiver. Do NOT load the old 1080p60 bitstream for 720p.

Format and timing
-----------------
* Target 1280x720 progressive at 60 or 59.94 frames/s.
* Nominal SDI rate 1.485 Gbps; LMH0341 5-bit DDR, RXCLK 148.5 MHz.
* MMCM: 148.5 MHz x 6 = 891 MHz VCO, output /6 = 148.5 MHz,
  output /12 = 74.25 MHz. Both outputs are fine-phase shifted.
* 20-bit C/Y pairs, 1650 pairs/line, 1280 nominal picture pairs,
  750 lines/frame, ~45,000 lines/s. CRC covers the 1280 nominal
  picture-region pairs plus EAV and LN0/LN1, not HANC or SAV.
* With pair position 0 immediately after SAV: EAV XYZ at 1283;
  LN0/1 at 1284/1285; CRC words at 1286/1287; next SAV XYZ at 1649.
* The 21 phase settings are 0,16,...320 fine steps; a full input-clock
  period is 336 fine steps. Resolution = 1/(56*891 MHz), nominal
  20.04 ps; adjacent samples are ~320.7 ps apart. 9-bit phase counter.
* Per-phase target = 250,000 checked lines (~5.56 s if aligned).
  Timeout expanded to 2^30 status-clock cycles to allow an HD-rate
  measurement even at a 100 MHz status clock. Actual time depends on
  configuration oscillator. Invalid/ambiguous points aren't ranked
  as clean. All 21 complete points take at least ~117 s; invalid
  points can extend the scan considerably.
* Phase selection policy unchanged: center of longest circular run
  of completed zero-error points; otherwise weighted neighboring
  score (bad CRC lines + 16 * framing events), or minimum valid
  single-point score if no valid triplets. This is diagnostic only.

Hardware and constraints
------------------------
No PCB, I2C, or termination changes. All RX pairs continue to use
LVDS_25, DIFF_TERM=FALSE (six external 100-ohm termination resistors
are installed). Existing board pin mapping is unchanged. RXCLK N2/N1
is NOT a clock-capable pair; inherited non-dedicated input route is
for laboratory experiments only. XDC now models a 6.734 ns RXCLK and
DDR input delays of 0.650 to 2.717 ns on both edges. Based on TI's
default 650 ps before/after-clock timing and zero assumed PCB skew.
This is not a measured board timing specification. Check setup and
hold; never waive new DRCs or failed internal timing paths.

Quick start
-----------
1. Extract the whole folder to D:/FPGA/sdi_rx_crc_phase_rate_720p60.
2. Connect a stable 720p60 optical input BEFORE programming.
3. In Vivado Tcl Console:
       set ::with_vio 1
       source D:/FPGA/sdi_rx_crc_phase_rate_720p60/create_project.tcl
4. Run Synthesis, Implementation and Timing Summary. Review internal
   148.5/74.25 MHz paths, status logic, RX input timing and DRC.
   Generate bitstream only after checking implementation. This is not
   a production timing-closed design; the existing RX fabric route
   and bench-only phase calibration do not guarantee PVT margins.
5. Program using this project's matching .bit and .ltx.
6. Wait at least 2-3 minutes. If scan_state is still intermediate,
   wait longer. LED fast blink during scan; after scan:
   - Solid ON: RUN, aligned, activity detected, no recorded errors.
   - Slow blink: RUN with errors OR FAIL (read VIO to distinguish).
   - OFF: no MMCM lock (confirm source format / RXCLK).
7. From Hardware Manager Tcl Console:
       source D:/FPGA/sdi_rx_crc_phase_rate_720p60/read_phase_table.tcl
   Send the entire CSV table. It reports 21 rows, actual phase step,
   valid flag, checked lines, CRC and framing errors, and score.
   The VIO row index output does NOT control the MMCM phase.
8. Read live counters:
       source D:/FPGA/sdi_rx_crc_phase_rate_720p60/read_live_counters.tcl
   Repeat after 60 seconds with the same stable input; send both
   outputs. The script reads only input probes and converts hexadecimal
   to decimal. Do not query INPUT_VALUE of the view_index output.

VIO details
-----------
All original V4 probe names retained. phase_step widened to 9 bits.
scan_state=9 = RUN (selected phase). 10 = FAIL (no valid phase or
phase-shift handshake timeout). Other states are intermediate.
valid_mask: complete 250,000-line unambiguous measurements, possibly
with errors. pass_mask: completed measurements with zero errors.
Ideal masks: 1FFFFF hex. A nonzero valid_mask but zero pass_mask means
measurements completed yet every completed point contained errors.
An all-zero mask is not evidence that every pixel is corrupted:
it means that no phase completed the measurement.
Main live counters start fresh after selection; an MMCM lock loss
restarts calibration. Reprogram to deliberately repeat the scan.
status_flags bits [3:0]: sticky error, unique alignment in RUN,
recent line check, recent RX activity. Ideal 0x7.
view_* probes describe the selected inspection row, not live counters.

Limitations
-----------
This project isolates receive performance at the HD rate. It checks
line-level CRC/structure only; it does not yet validate full-frame
line numbers/geometry, preserve video, drive SDI output, or use DDR3.
CRC errors can derive from any part of the SDI chain, not solely from
the FPGA. A clean test is encouraging, not proof of zero BER or
production-grade operation over voltage/temperature.
Python CRC/phase reference tests and static clock/geometry checks are
included; Tcl scripts checked with mocked Hardware Manager commands.
Vivado/HDL simulator not installed in the creation environment:
actual HDL simulation, synthesis, implementation, and hardware
operation remain to be verified locally. See included testbenches.

References:
SMPTE ST 296 (720p), ST 292-1 (HD-SDI/CRC).
TI AN-1988, https://www.ti.com/lit/an/snla122a/snla122a.pdf
AMD UG472, 7 Series Clocking Resources (MMCM fine phase shifts).
