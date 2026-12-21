720p60 RX + DDR3L CAPTURE/READBACK + INDEPENDENT TX PLAYBACK
===========================================================
Target XC7A35T-2CSG324C, LMH0341 SFP input, LMH0340 output.
This is the NEXT DIAGNOSTIC STEP after your timing-passed 720p60 DDR
playback V2, not the final last-valid-frame switcher. Preserve that known
working design (especially its .bit/.ltx and source/constraint paths).

QUICK START
1. Extract the contents to D:/FPGA/sdi_rx_ddr_720p60.
2. Archive/back up the working DDR playback project and .bit/.ltx.
   Open the SAME working project (.xpr), top sdi_ddr_top, with V2 player
   and V2 CDC constraint installed. Close any open synthesized/implemented
   design. Do not open the standalone RX project or modify the MIG GUI.
3. In Vivado Tcl Console:
      source D:/FPGA/sdi_rx_ddr_720p60/upgrade_project.tcl
      reset_run synth_1
      launch_runs synth_1 -jobs 4
      wait_on_run synth_1
      launch_runs impl_1 -jobs 4
      wait_on_run impl_1
      open_run impl_1
      report_timing_summary -delay_type min_max -max_paths 10
   Top becomes sdi_rx_ddr_top. Existing sources and IP remain referenced;
   previous top remains in project but is unused. New VIOs are generated.
4. Review all setup and hold requirements, CDC, DRC and utilization.
   Required WNS >= 0, WHS >= 0, TNS/THS = 0. Check unconstrained paths.
   If a violation remains, DO NOT program. Run:
      source D:/FPGA/sdi_rx_ddr_720p60/check_timing.tcl
   Send timing_summary.txt and relevant clock/CDC/DRC reports.
   The pre-bitstream hook checks all DDR/RX/TX/control pins.
5. Connect known stable Raspberry Pi HDMI -> SDI -> fibre input configured
   720p60 (not 1080p60). Connect SDI output monitor. Generate bitstream
   only after timing and DRC/CDC review, program matching .bit and .ltx.
   Output should still be the original colored pattern, never live RX yet.
6. Wait for the RX phase sweep (21 points, 250000 lines each; at least
   ~117 s at 720p60, longer on invalid phases). USER LED still indicates
   original TX/playback health; RX diagnostics are read through VIO.
      source D:/FPGA/sdi_rx_ddr_720p60/read_capture.tcl
   Send the full result. Repeat after five minutes. Expected:
      scan_state=9, lines_checked increasing, CRC/framing errors near zero
      capture_verified increasing, capture_attempts increasing
      capture_ram_errors=0, capture_protocol_errors=0
      arb_error=0, capture_fifo_fault=0, tx_underruns=0
      playback_active=1, serializer_lock=1, ram_fail=0, tx_fail=0
      pattern visible continuously
   capture_written / capture_checked reach 288000 per successful snapshot,
   but reset on the next attempt; report may see an in-progress frame.
   capture_valid is transient; use the cumulative capture_verified count.
   Some input frames are deliberately skipped during readback. A bad input
   frame is rejected, not a memory verification failure. Sticky RX error
   counts in original phase diagnostics need not be zero forever; frame
   rejection is required on CRC/framing errors. Count each verified frame
   only once after memory readback completes.
7. After stable operation, unplug input optical fibre while watching the
   output. The test pattern should continue unchanged. Reconnect and wait
   for RX relock/recalibration (may require another 2+ minutes). Read status
   again. No output reset is connected to input loss. If RX clock stops
   mid-candidate, WRITE_DATA can wait until RX clock resumes to emit its
   abort marker; no incomplete frame becomes valid. If phase scanner enters
   FAIL with a locked but invalid signal, it retains FAIL until lock loss
   or reprogramming (same as your previous RX test). If no capture success,
   send the full report before changing clocks or timing constraints.

MEMORY MAP (native x8 DDR3 BL8 addresses; 8 bytes per beat)
  0x00000000..0x002327FF  existing test pattern, never overwritten by RX
  0x00400000..0x006327FF  RX scratch candidate, reused after each attempt
Each packed active frame: 1280*720*20 bits = 2,304,000 bytes = 288000
64-bit native bursts. 16 C/Y pairs form one 320-bit FIFO group, 5 bursts.
57,600 groups/frame. First C word LSB-first, followed by Y, interleaved.
Only active pixels are stored; HANC/VANC/audio are not preserved yet.
Both original TX output timing and original V2 DDR frame player remain
unchanged. The new top routes MIG commands through a shared arbiter.

RX VALIDATION
- Existing 720p60 recovered-clock MMCM/IDDR, external LVDS termination,
  descrambler and dual lane-order phase calibration are retained.
- Frame parser waits for line 1 SAV after a valid CRC and legal LN fields.
- Exactly 750 line intervals, 1650 pairs each; EAV/SAV, expected progressive
  F=0, V flag, line numbering, matching C/Y LN fields, both line CRCs.
- Active lines 26..745, 1280 pairs per line. End is GOOD only at next line
  1 SAV AFTER CRC checking line 750; no early completion at last active line.
- One candidate may contain bad data in scratch before CRC is known; it
  is NEVER claimed valid until final marker and readback pass. Errors emit
  an explicit BAD marker and roll on to the next arm/frame. No CRC checker
  can guarantee detection of every possible corrupted pattern.
- FIFO 322 bits x 512 (2 tag bits + 320 pixel bits), prog_full 448. RX
  cannot be backpressured, so reaching watermark rejects candidate and
  emits terminal marker after space becomes available. Overflow/underflow
  are monitored independently. No RX-caused reset of the TX playback path.
- Only one candidate at a time: UI arms RX, consumes START, deasserts arm,
  collects DATA, drains native writes, checks GOOD and length, reads back
  the same address range, compares a 64-bit rotate/XOR diagnostic fingerprint,
  records verified count, then rearms. This is diagnostic equality evidence,
  NOT bit-for-bit comparison or error-correcting memory; XOR collisions
  are possible. Stable input should repeatedly yield matching fingerprints.
- The current capture buffer is volatile and reused. Its last-valid flag
  is invalidated as soon as next candidate starts. This is intentionally
  not the final triple-buffer ownership/swap algorithm.

ARBITRATION
- Separate native producers: existing player at address 0 and capture
  engine at 4 MiB; only one WDF producer enabled at a time (capture begins
  after playback verified). Both write-data and command handshakes observed.
- One elastic command slot, stable on MIG stalls, can accept one command
  per UI clock. Read ownership queued at actual MIG read-command acceptance;
  responses demultiplexed in strict native order. Player up to 32 outstanding,
  capture up to 16, 64-entry tag queue. Response register adds one clock
  to return latency. Priority for playback below 256 FIFO groups, otherwise
  preferred 128-command chunks with short bubble tolerance, reducing DDR
  bus turnarounds. The earlier 727 MB/s stress result was for 128-command
  alternating chunks and does NOT prove this arbitration meets all deadlines.
- This sampled-capture test uses 138.24 MB/s average playback, 138.24 MB/s
  average writes during a full incoming frame, plus later readback instead
  of simultaneous new capture. Real-time rates and margins must be measured.

CONSTRAINTS AND HARDWARE
- Uses proven board pin assignments and original MIG. RX N2/N1 and TX
  reference non-clock-capable routes remain inherited laboratory compromises;
  external timing assumed from previous RX test, not PCB/PVT signoff.
- No internal LVDS termination (external 100 ohms used in existing design).
- Original status->DDR/TX CDC exceptions preserved, status->RX same as
  previous RX phase project. XPM FIFO and XPM CDC constraints retained;
  no blanket DDR/RX or DDR/TX clock group added. If clock names or instance
  names changed, investigate timing report rather than adding false paths.
- FPGA clock loss on RX can violate free-running-clock assumptions of async
  FIFO/PLL; bench loss/relock test is needed. No production guarantee.

REVERT
Use preserved .bit/.ltx to return immediately; or source
  D:/FPGA/sdi_rx_ddr_720p60/revert_playback.tcl
which restores previous top, removes RX XDC, restores original pinout hook.
Reset/run synthesis and implementation again; new unused RTL/IP may remain.

VALIDATION (LOCAL AUTHORING ENVIRONMENT)
- validate_reference.py passed full frame/packing/address and fingerprint
  model, CRC/framing/LN/length admission model and 20 randomized command/tag
  scheduler cases. Not RTL simulation and not DDR performance simulation.
- validate_tcl.tcl passed mocked upgrade (both reset polarities, strict
  ordering, repeat install), VIO/report parsing. Not actual Vivado.
- Optional aligned-pair HDL testbench tb_rx_packets.sv (full good frame
  and final blank-line CRC fault). It was not run locally (no HDL simulator).
  On your Vivado command prompt, from extracted directory:
    xvlog crc18_split.v line_crc20.v rx_frame_packets.v
    xvlog -sv tb_rx_packets.sv
    xelab tb_rx_packets -s tb_rx_packets_sim
    xsim tb_rx_packets_sim -runall
- No bitstream or actual implementation/timing certification supplied.
  Run Vivado and hardware test before extending to live display.
- XPM reset/CDC and FIFO parameter references: AMD UG953 XPM_CDC_SYNC_RST
  and XPM_FIFO_ASYNC. The actual existing Vivado release determines IP
  support; retained the existing FIFO parameter set with same write/read widths.
