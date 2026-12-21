XC7A35 / 3G-SDI FPGA - DDR3L TO HD-SDI PLAYBACK (720p60, V1)
===========================================================
Upgrade the previous DDR3L bandwidth-test Vivado project. Use the same
verified mig_7series_0, board pinout, active reset polarity, and the known
working 720p60 LMH0340 physical transmitter (Y3 N17/P18 as drawn).
No receive input, SFP signal, I2C changes or new board modifications required.

GOAL
Write one colorful 1280x720 10-bit YCbCr 4:2:2 frame into DDR3L,
verify the full active frame, then repeatedly read ACTUAL DDR data for SDI.
The RGB-like bars are custom legal-range YCbCr, not a standardized
SMPTE color-bar alignment signal. No direct pattern-to-TX bypass exists.
Black video is generated independently when playback is not available.
The SDI transmitter regenerates all timing/framing and CRC from the
actual selected active samples; SDI encoding remains continuous.

1. INSTALL AND BUILD
1) Extract this ZIP into D:/FPGA/sdi_ddr_720p60, so upgrade_project.tcl,
   read_playback.tcl and the supplied HDL/XDC files are directly inside.
2) Preserve your previous working DDR stress test .bit and .ltx, and
   ideally archive/copy the Vivado project before changing its top.
3) Open your working DDR project:
      D:/FPGA/ddr3l_board_test/memory_project/ddr3l_ram_test.xpr
   (this is the same project upgraded to DDR bandwidth test previously).
4) In Vivado Tcl Console:
      source D:/FPGA/sdi_ddr_720p60/upgrade_project.tcl

The installer checks existing MIG part/clock/voltage/BL8/native/STRICT
settings and matches reset polarity to XML. It adds a new top, three VIOs,
XPM_FIFO support and TX/CDC constraints. MIG is NOT regenerated, its
clocking and pins are unchanged. Keep this extracted directory accessible.
The new TX constraints use the proven as-drawn Y3 location N17/P18 and
inherited non-dedicated Y3 route exception. Do not copy it to a new board
without reviewing the physical clock routing. No DDR or active video
data-clock timing bypass is added. XPM FIFO internal CDC constraints
are retained; no blanket clock-group exclusion is made between DDR and TX.

5) Reset stale synthesis/implementation runs if necessary.
   Run Synthesis, Implementation. Review DRCs, timing summary (especially
   100 MHz UI and 148.5 MHz TX), and report_cdc. Do NOT generate/program
   a bitstream with unexpected timing/DRC violations. Pre-bitstream pin
   checker verifies the DDR pins and original TX/control pins/standards.
   The inherited TX board-level external output setup/hold/trace skew
   timing is still not signed off. This is a lab test with the old
   proven TX serializer path.
6) Generate Bitstream, program the NEW .bit and matching .ltx with JTAG.
7) Wait a few seconds. Connect the same HD-SDI monitor to J2, using 75-ohm
   coax. Expected 720p60 picture: eight vertical color bars at top; varied
   colorful horizontal checker strips below, subtle luminance variation.
   Before frame playback, valid black video should appear.
   Receiver LMH0341 remains held in reset. No live SDI input needed.

2. READ DIAGNOSTICS (HW MANAGER TCL)
      source D:/FPGA/sdi_ddr_720p60/read_playback.tcl

Expected healthy state (NOT measured here):
  core_ref_locked=1, ui_alive=1, calib_ok=1, ui_reset_active=0
  ram_verified=1, ram_fail=0
  tx_mmcm_ok=1, tx_alive=1, tx_ready_status=1, serializer_lock=1
  playback_active=1, tx_fail=0, run_interrupted=0
  mem_state=3 (STREAM)
  frame_written=288000, init_checked=288000
  ram_read_frames and played_frames increasing (~60/s); DDR reader can be
  ahead of TX by a fraction of a frame because it prefetches.
  mem_error_code=0, tx_fault_code=0, tx_underruns=0
  fifo_wr_level/fifo_rd_level near the high watermark during steady state;
  vary as video is consumed. min_fifo_level is observed minimum of the
  read-domain count while playback active (not a hard latency guarantee).
  played_words increments by 1843200 for each complete active frame.
  tx_frames also includes startup/fallback black frames.
  Counters have independent VIO clocks; do not treat them as one
  simultaneous atomic snapshot of all clock domains.
Send full Tcl report AND report whether the monitor has color, black, or
no signal. Repeat after 5 minutes (counters should continue increasing).
USER LED (active-low):
   OFF = missing DDR or TX reference lock, unless sticky failure overrides.
   Slow blink = waiting for calibration, verify, FIFO prime or serializer lock.
   Solid ON = DDR frame verified, playback running, TX PLL lock.
   Fast blink = detected memory/TX error or established clock/UI loss.

3. ARCHITECTURE
  Y1 100MHz -> MIG 100MHz UI (DDR3-800)
                 |
  color pattern -> WDF -> DDR3L frame (address 0, volatile 2.304 MB)
                 |
  ordered read verify -> real DDR read data -> combine 5x64bit
                 |
       320-bit x 512 group asynchronous XPM FIFO
                 |
  Y3 148.5MHz -> local group register -> 10bit C/Y active words
                 |
  original 720p60 timing, CRC, VPID, scrambler and NRZI -> LMH0340 -> J2

Packed active data:
  1280 x 720 x 20 bits = 18,432,000 bits = 2,304,000 bytes (2.197 MiB).
  Cb,Y0,Cr,Y1 sample order (10 bits/sample), least-significant sample first.
  32 words = 16 pixels = 320 bits = five 64-bit bursts; no padding.
  80 groups/line, 57,600 groups/frame, 288,000 native 8-byte bursts.
  3,200 bytes/active line.
  Native beat address increases by 8 on this x8 BL8 interface.
  TX raster 3300 10-bit words per line, 750 lines, active x740..3299,
  line 26..745; total 2,475,000 words/frame.
  Nominal DDR playback read load = 138.24 MB/s averaged over frame time;
  instantaneous active-video consumption = 185.625 MB/s.
  One-time full write and full comparison before color playback.
  During continuous read, up to 32 ordered beats outstanding; FIFO
  high watermark 448 groups, 64 groups of space reserved for in-flight
  beats. A stalled command remains valid if watermark changes.
  FIFO uses BRAM, 320-bit same-width FWFT, depth 512 groups,
  clocks asynchronous, write-domain reset, read/write reset-busy gated.
  All CRC checks involve actual DDR data; expected pattern is comparison
  only. At TX, local group register preloads during blanking or at the last
  word of the prior group. No fabricated pixel insertion or reordering.
  Color playback starts on full frame boundary with >=128 complete groups.

4. FAULT BEHAVIOR
  Missing data or a DDR error after starting: preserve SDI format, output
  legal black active words, regenerate correct CRC; stop data pops.
  Do not resume a misaligned FIFO mid-frame. Reprogram to restart.
  TX clock failure itself cannot maintain physical SDI output; clock loss
  is detected independently and reinitialization is required.
  run_interrupted is a sticky CFGMCLK-domain flag once both clock domains
  were established. If reset/calibration/clock is lost, the memory
  engine/FIFO may reset and counters clear; status remains sticky.
  Memory state: 0 WAIT_READY, 1 FILL, 2 VERIFY, 3 STREAM, 4 ERROR.
  Memory codes: 1 mismatch; 2 missing read end; 3 unsolicited response;
  4 no progress (~0.67s while native work pending); 5 FIFO full/busy
  when completing group; 6 invalid state.
  On compare errors bad_address, bad_expected, bad_actual capture first
  offending response. For timeout data fields may not be meaningful.
  TX codes: 1 missing group during active video; 2 RAM/FIFO readiness lost.
  A latched TX failure ends playback, so tx_underruns may only reach 1.
  If monitor is black with no errors and playback_active=0, wait/check
  priming/calibration; if color counters increase but monitor NO SIGNAL,
  investigate serializer lock, timing, cable, monitor format and previous
  known-good TX bitstream before changing the DDR logic.

5. REVERT
Best: program the preserved earlier .bit/.ltx or restore archived project.
To return to earlier bandwidth project in same Vivado project:
remove ONLY the three newly added XDCs (tx_clock.xdc, tx_pins.xdc,
cdc_playback.xdc) from project (not original common_board/memory_board).
Then source old D:/FPGA/ddr3l_bandwidth_stress/upgrade_project.tcl to set
old top, generics and pre-bitstream hook; reset runs and rebuild.
Unused new RTL and VIO definitions can stay in project.
The DDR test pattern writes the first 2,304,000 bytes of volatile memory;
no flash writes. This is playback only, not the live CRC/frame capture.

6. VALIDATION AND LIMITATIONS
  validate_reference.py independently tested all 57,600 group packings,
  every sample/address, and event-model timing for two full frames
  with random UI stalls and recurring 3us pauses; injected long DDR stall
  produced explicit underrun. Model != RTL simulation or hardware.
  validate_tcl.tcl passed mocked Vivado project/install/reset/VIO report
  checks. Does not exercise actual Vivado.
  Included HDL testbenches for native MIG behavioral read/write groups
  and TX full raster order/black fallback. They are NOT executed here
  (no Vivado nor HDL simulator in authoring environment).
  Optional on PC with Vivado command prompt, from extracted directory:
      xvlog ddr_color_pattern.v ddr_frame_player.v tx_frame_unpack.v sdi_hd_ddr_core.v
      xvlog -sv tb_ddr_frame_player.sv tb_tx_frame_unpack.sv
      xelab tb_ddr_frame_player -s tb_ddr_mem
      xsim tb_ddr_mem -runall
      xelab tb_tx_frame_unpack -s tb_ddr_tx
      xsim tb_ddr_tx -runall
  No synthesized bitstream, implementation or timing closure supplied;
  actual XPM FIFO, combined clock placement and hardware results need
  Vivado/bench verification. DDR memory oscillator electrical conditions
  and nonclock-capable Y3 route still need eventual production signoff.
  We used AMD UG953 (2019.1) XPM_FIFO_ASYNC and the verified previous
  720p60 raster and DDR test project. The integrated controller is new.
  https://www.amd.com/content/dam/xilinx/support/documents/sw_manuals/xilinx2019_1/ug953-vivado-7series-libraries.pdf
