SDI RX CRC V2 -- XC7A35T-2CSG324C-2 / LMH0341 / Vivado 2019.1
==============================================================
Targets 1080p59.94/60 3G-SDI Level A only. Receiver-only; same board
pinout as v1; no SMBus or hardware changes. No fabricated timing pass.

Your v1 timing report showed:
- worst internal setup slack -1.819 ns (4.699 ns data path, 3.367 ns clock)
  in u_probe/u_c0/line_length_reg[0] -> line_length_reg[2]/R.
- worst input hold slack -2.817 ns at slow corner, with clock path 4.097 ns
  and data IBUFDS 0.820 ns.
- worst reported LVDS input setup slack +2.089 ns at fast corner.

This V2 addresses both problems experimentally:
- New MMCME2_BASE with 297 MHz and phase-related 148.5 MHz outputs.
  Feedback BUFG compensates the global clock path; the upstream
  non-clock-capable N2/N1-to-MMCM fabric delay remains unguaranteed.
- 297 MHz only for DDR capture and two-word transfer. Descrambling,
  bit alignment, line control and dual CRC operate at 148.5 MHz
  on 20-bit C/Y pairs. The former learned-length feedback is replaced
  with fixed 2200 pairs per line for the intended 1080p60 geometry.
- No false paths applied to LVDS inputs or between the two related
  MMCM clocks. Previous LVDS input delays are retained, including
  both edges. PCB skew is assumed zero pending real board data.
- Compile-time PHASE_DEG shifts both MMCM output clocks by the same
  TIME amount. Default=0. Multiples of 15 degrees permit matched
  phase settings at the 3/6 VCO dividers. Do not select settings by
  trial and error without reviewing timing at each build.

1. Extract and source in Tcl console (use your actual path):
       set ::phase_deg 0
       set ::with_vio 1
       source D:/FPGA/sdi_rx_crc_v2/create_project.tcl

2. Run Synthesis and Implementation. Before programming, run:
       open_run impl_1
       report_timing_summary
       report_timing -from [get_ports {rx_p[*]}] -delay_type min_max -max_paths 10
       report_clocks
   Verify both generated clocks exist and are timed. Review all setup
   and hold failures; negative WNS or WHS means timing is NOT closed.
   Do not assume the MMCM solved the input hold problem just because
   other paths have improved. If needed, send the reports before changing
   the phase. The -phase parameter is a test knob, not a bypass.
   If placement fails because of N2/N1, send the exact DRC/Place error.
   The non-dedicated input route may still be unacceptable across PVT.
   A calibrated phase/delay capture or changing the PCB to clock-capable
   pins may ultimately be necessary.

3. When timing is acceptable, program the bitstream with your 1080p60
   SFP source connected. Wait a few seconds. User LED:
       SOLID ON    Recently checking lines, no CRC or framing errors
                   recorded since startup settling time.
       SLOW BLINK  CRC or framing error recorded and stream still aligned
                   or being checked.
       FAST BLINK  MMCM clock seen but no unique verified pair alignment.
       OFF         No recent MMCM core clock activity (may include
                   absent SDI or MMCM not locked).
   Reprogram for fresh zero counters. VIO probes are unchanged:
       0 lines_checked, 1 y_crc_errors, 2 c_crc_errors,
       3 crc_bad_lines, 4 framing_errors (all 32-bit unsigned)
       5 status_flags (4-bit binary; ideal 0111).
   Expected increase ~67,500 checked lines/s (60) or 67,433/s (59.94),
   including vertical blanking. All error counters should stay zero.
   This checks active-region/EAV/LN line CRC, not HANC or physical BER.
   Counts exclude settling, unqualified intervals and malformed lines.

Tests: python validate_crc20.py checks reference CRC and all 20 pair
phases, corrupted Y/C/CRC words and malformed EAV. The included
tb_line_crc20.sv exercises the line checker (run behavioral simulation).
The Python test passed. Vivado 2019.1 is not installed here, so HDL
simulation, synthesis, implementation/placement and hardware timing
are UNVERIFIED. The XDC clock-delay model is still a starter assumption,
not full board timing sign-off.
