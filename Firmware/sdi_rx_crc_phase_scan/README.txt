SDI RX CRC V3 -- LAB-ONLY automatic MMCM sampling phase scan
XC7A35T-2CSG324C-2 / LMH0341 / 1080p59.94/60 3G Level A
==========================================================
Your V2 timing report:
  148.5MHz core setup +2.140ns, 297MHz capture logic +1.443ns,
  related 297->148.5MHz transfer +1.162ns, LVDS hold +1.455ns,
  LVDS setup -1.875ns (5 failing endpoints, TNS -9.312ns).
  All hold timing passed. Remaining failures are only input setup.

The worst input setup deficit exceeds the available input hold margin
by 0.420ns. A simple phase translation of the same timing-edge pairing
cannot guarantee both margins. This is a laboratory diagnostic to see
whether a real sampling window exists on your current board, not a
claim that static timing closure is possible with this pinout.

DO NOT use this test image as a production receiver. Keep input/RX
timing analysis enabled. Vivado may still report failed RX input timing
at the initial clock phase. That is expected for a phase scan, NOT a
certification. Do not ignore DRC errors or unresolved internal timing
violations. No changes were made to electrical pinout, serializer
controls or LVDS XDC input delays. N2/N1 still are not clock-capable.

Operation:
- Dynamic MMCM applies phase increments to both 297MHz and 148.5MHz
  outputs at once. 891MHz VCO gives a nominal 20.04ps per increment.
- Samples 21 positions (0,8,...160 fine steps) across a full 3.367ns
  recovered-clock cycle, ~160.3ps between tested positions.
- During each point: stop evaluating while changing phase, settle,
  then test for at least 300 framed checked lines, both CRCs clean,
  and exactly one valid pair alignment; each test is ~10-20ms depending
  on the actual configuration oscillator frequency.
- Find longest consecutive circular run of passing positions; choose
  its middle sample, move there and continue counting fresh CRCs.
  A very narrow clean window is not a robust production result.
- Reprogram to repeat; a detected MMCM lock loss restarts scan and
  counters. If fiber removal does not lose MMCM lock, reprogram to
  scan again. Have your known optical 1080p60 source connected first.

1. Extract and run in Vivado Tcl Console:
       set ::with_vio 1
       source D:/FPGA/sdi_rx_crc_phase_scan/create_project.tcl

2. Run Synthesis, Implementation and Timing Summary. Check 297MHz,
   148.5MHz and 297->148.5MHz paths, phase-control paths and DRC.
   If ONLY RX input setup/hold remain unclosed, generating this
   diagnostic bitstream for an isolated bench test can measure
   functional capture at current conditions. Keep all timing constraints
   and DRCs enabled. If other timing paths or DRCs fail, send the report.
   If Vivado disallows implementation/bitstream, send the exact failure.
   This is strictly not an operational timing sign-off.

3. Program with 1080p60 optical input active; wait at least 5 seconds.
   LED:
        OFF         MMCM not locked / starting
        FAST BLINK  scanning or not currently checking valid lines
        SLOW BLINK  no passing phase found, phase-control timeout or
                    an error recorded after calibration
        SOLID ON    selected phase currently checking lines without
                    CRC or framing errors since scan completed

4. VIO probes (optional, decimal except pass_mask/status_flags):
   0 lines_checked, 1 y_crc_errors, 2 c_crc_errors, 3 crc_bad_lines,
   4 framing_errors (all 32-bit, saturating, after calibration only).
   5 status_flags (4-bit binary, clean is 0111).
   6 pass_mask (21-bit binary or hex; bit i=1 means phase i passed)
   7 phase_step (8-bit, nominal 20.04ps per step, 0..160)
   8 scan_state (4-bit: 0 reset,1 wait lock,2 settle,3 test,4 move,
       5 wait PS,6 search,7 choose,8 final settle,9 RUN,10 FAIL)
   9 selected_index (5-bit, 0..20: multiply by 8 for phase_step).
   Send me pass_mask, selected_index, scan_state and five counters.
   For a 60Hz source expected ~675,000 lines in a 10s fresh interval.

Limitations:
- This is a common-clock phase search, not per-lane calibration and
  not formal closure across process/voltage/temperature. No claim is
  made for other SDI geometries or Level B. CRC covers active words
  through EAV/LN, not entire transport/ANC or a physical BER test.
- CRC and circular phase-window Python reference tests passed.
  Includes behavioral checker and mock scan-controller HDL testbenches.
  HDL simulation, Vivado synthesis/implementation, dynamic MMCM behavior
  and board timing have NOT been tested here (Vivado unavailable).
- VIO is optional; set ::with_vio 0 before sourcing for LED-only.
