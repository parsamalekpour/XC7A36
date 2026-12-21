720p60 DDR PLAYBACK — TIMING FIX V2
=================================
This patch is for the existing sdi_ddr_720p60 project, not a standalone
Vivado project. It preserves MIG settings, FPGA pin assignments, TX
clocking, native data order, output format and VIO interfaces.

1. Close the implemented/synthesized design in Vivado (keep project open).
2. Back up D:/FPGA/sdi_ddr_720p60. Extract the files in this archive into
   that existing folder, replacing ddr_frame_player.v and cdc_playback.xdc.
   The testbench and Python checker are optional, not synthesis sources.
   Do not add a second copy of the HDL or XDC to the project. Verify
   get_files *ddr_frame_player.v and get_files *cdc_playback.xdc each
   report a single file, at the replaced path.
3. In the Tcl console, run:
      reset_run synth_1
      launch_runs synth_1 -jobs 4
      wait_on_run synth_1
      launch_runs impl_1 -jobs 4
      wait_on_run impl_1
      open_run impl_1
      report_timing_summary -delay_type min_max -max_paths 3
   (Or reset and rerun Synthesis and Implementation in Flow Navigator.)
4. Check setup WNS >= 0, setup TNS = 0, hold WHS >= 0, hold THS = 0;
   also review unconstrained paths, CDC, and DRC warnings. If timing still
   fails, source D:/FPGA/sdi_ddr_720p60/check_timing_v2.tcl and send the
   generated reports. No new bitstream until timing and constraints pass.
5. Generate Bitstream, program it with its matching LTX, and run:
      source D:/FPGA/sdi_ddr_720p60/read_playback.tcl

Changes:
- Register each MIG response, expected word and corresponding metadata;
  register compare/error result on the next cycle, then commit data.
  Native credits/coordinates still advance at one beat per clock.
  At 100 MHz this adds two clocks (20 ns) of pipeline latency, not a
  reduction in peak beat throughput. FIFO reserve covers pipeline beats.
- Five first-stage single-bit synchronizer endpoints have individual
  bounded datapath-only requirements rather than unrelated clock phase
  requirements. Real synchronous paths remain fully timed; XPM FIFO
  internal CDC constraints are left alone.
- No frequency, DDR, LVDS, or pixel-format modification.

Verification: independent Python model (32 seeds x 6 cases plus full
288000-native-burst verify and three stream wraps). Updated HDL testbench
included but not executed here; no Vivado or HDL simulator available.
Actual implementation timing, CDC/DRC results and hardware playback still
need verification on your PC. Do not remove real constraints to force a pass.
