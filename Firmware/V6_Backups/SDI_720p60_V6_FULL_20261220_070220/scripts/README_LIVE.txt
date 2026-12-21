720p60 LIVE VIDEO + LAST VALID FRAME HOLD — FIRST HARDWARE BUILD
===============================================================
This is an additive upgrade of your verified sdi_rx_ddr_top project
with RX Phase Guard V3 installed. No previous source is overwritten.

Preceding hardware results: 6,671 verified capture snapshots, 2 rejected
snapshots, 19,602 played frames, zero memory/protocol/FIFO errors, zero
TX underruns; user confirmed test bars persisted through fiber unplug/
reconnect. The present build is NOT yet hardware tested or timing closed.

WHAT IT DOES
- Power up with the proven DDR-stored test pattern after DDR/TX startup.
- Keep the RX CRC, framing, LN, exact-length, V3 phase and readback
  fingerprint checks. Only the completed, checked frame is published.
- Switch to incoming active video once the first frame passes all checks.
- Continue independent 720p60 SDI timing. If a candidate is rejected or
  incomplete, keep replaying the previous valid frame. No RX-driven TX reset.
- If the fiber is unplugged, keep displaying the most recently queued good
  frame. An older good pending frame may be selected once after unplugging.
- After RX lock and V3 recalibration, resume live bank selection.
- Only active 4:2:2 10-bit C/Y samples are copied. TX regenerates blanking,
  timing reference words and line CRC. Audio/HANC/VANC are not preserved.
- RX candidates are still deliberately sampled (about 30 unique frames/s
  in prior bench results). The output is continuously timed 720p60, not
  yet guaranteed to update the visible image with 60 unique frames/s.
  Retaining readback verification is intentional for the first live test.
- A true DDR, arbiter, TX clock or FIFO failure retains the old protective
  fallback, e.g. black active picture; freeze protects against INPUT faults,
  not every hardware failure. DDR readback hash is a diagnostic fingerprint
  (not ECC, not a proof of bit-for-bit equality). SDI CRC has finite coverage.

MEMORY MAP (4 MiB strides, native byte-addressed x8 BL8 interface)
 Bank 0: 0x00000000..0x002327FF  immutable startup test pattern
 Bank 1: 0x00400000..0x006327FF  live frame slot
 Bank 2: 0x00800000..0x00A327FF  live frame slot
 Bank 3: 0x00C00000..0x00E327FF  live frame slot
 Each payload 2,304,000 bytes = 288000 64-bit bursts = 57600 groups
 of 320 bits (16 C/Y pairs). Three live payloads 6.912 MB, plus startup
 pattern = 9.216 MB total data, first 16 MiB address space reserved.
 All 4 regions fit easily inside the tested 512 MiB DDR3L.

OWNERSHIP (all UI_CLK, no additional data CDC)
- Capture latches a free bank upon START, excluding the currently
  scheduled bank and the pending verified bank. Its bank cannot change
  before terminal marker and completion of DDR readback.
- An explicit publish pulse is generated only by the existing successful
  CHECK condition. A newer verified candidate may supersede an older
  pending (but never the current) bank. No BAD marker publishes.
- Player requests exactly one whole bank then stops issuing requests at N.
  Only after all N responses returned and BOTH checker stages emptied
  does it consume the pending bank. The old bank is then safe to write,
  since all old video samples are already in the TX FIFO.
- The unchanged TX unpacker reads whole groups in sequence; input and
  output clocks retain their independent domains. Changing the DDR
  scheduler's bank is NOT synchronized to the raster counter: the
  queued stream itself consists of EXACT whole active frames, so the
  TX raster reaches the new data naturally at its next frame boundary.
- Current playback bank is never discarded for receiver loss. Ownership
  error is sticky and conservatively inhibits new publications/arms.
- The startup pattern comparison remains enabled for all bank-0 reads.
  Live banks are not incorrectly compared to the generated color pattern.
  Existing native read-end/protocol/underrun/timeout checks remain active.
  Live bank data was fingerprint-verified before publication, not
  checked against a known expected pattern on every later display read.
- Same-cycle take and publish: player selects old pending; new verified
  frame becomes pending. Old active is released only after drain.
- DDR arbiter/Priority, RX parser, V3 phase_scan.v, TX unpacker/raster,
  PHY, clock settings, pinout, terminations, XPM FIFO and CDC unchanged.

INSTALL (Windows Vivado, existing working project)
1. Back up the proven working .xpr, .bit and .ltx in a DIFFERENT directory.
   Leave previous source folders exactly as they are.
2. Extract THIS archive into a NEW folder:
      D:/FPGA/sdi_rx_ddr_live_720p60/
   Do not overwrite or rename the old playback or RX project folders.
3. Open the existing project currently using sdi_rx_ddr_top and phase V3.
   Close any open synthesized/implemented design. In Tcl console:
      source D:/FPGA/sdi_rx_ddr_live_720p60/install_live.tcl
   Script preflights the existing sources, MIG configuration and phase V3,
   adds four new RTL source files with unique module names and creates ONE
   observation-only VIO, then selects sdi_rx_ddr_live_top. It does NOT run
   the old upgrade_project.tcl, does NOT recreate MIG or change constraints.
   No testbench or Python file is added to synthesis.
4. Reset synthesis and implementation (not the IP customization).
   Run synthesis and implementation. Open implemented design and run:
      source D:/FPGA/sdi_rx_ddr_live_720p60/check_timing.tcl
   Review timing_reports/timing_summary.txt, drc.txt, cdc.txt, utilization.txt
   and clock_interaction.txt. Do not waive new timing violations.
   Prior RX pin-to-IDDR setup timing failures due to non-clock-capable RXCLK
   are NOT repaired here. All internal synchronous paths, hold and DRC
   must pass. If only the exact prior external RX setup violations remain,
   a controlled bench test may be considered (same experimental RX
   calibration as before, not STA closure or production qualification).
   Otherwise send reports for correction before programming.
5. Generate bitstream after review. Program matching new bit and ltx.
   Keep the Raspberry Pi showing a MOVING 720p60 picture. Startup color
   bars should transition to input video after V3 and the first verified
   candidate, typically ~35-60s if first five phase points are clean.

TEST
At 60 seconds (longer if V3 still scanning):
    source D:/FPGA/sdi_rx_ddr_live_720p60/read_live_status.tcl
Expected:
    play_bank           1, 2 or 3 (0 means startup pattern)
    live_switches       increasing with verified new frames
    live_read_frames    increasing
    published_frames    increasing, approximately capture_verified
    owner_error         0
    capture_ram_errors  0
    capture_protocol_errors 0
    arb_error           0
    capture_fifo_fault  0
    tx_underruns        0
    run_interrupted     0
    repeat_frames       may increase normally (sampled capture).
    capture_rejected    may increase on bad input; not a TX fault.
Monitor: moving input picture, correct color/order, no visible tearing.
The VIO play_bank refers to the DDR scheduler/FIFO writer, not the
instantaneous on-screen pixel; a small FIFO delay is expected.

FREEZE / RECOVERY TEST
1. Read status with moving input. Record live_switches and played_frames.
2. Disconnect ONLY the optical input. The output must freeze on the last
   good scene, not go black or lose SDI lock. Allow a final queued good
   frame to appear from the pipeline.
3. After a few seconds read status, then again 10 seconds later. Expect
   live_switches unchanged after settling; repeat_frames and played_frames
   increasing; TX lock=1 and tx_underruns=0. RX counters may reset.
4. Reconnect input, wait 60s or until V3 qualifies. Confirm moving input
   resumes automatically and live_switches increases. The old valid image
   should remain visible during RX requalification. V3 timeout/fail may
   need relock; it cannot guarantee recovery on all physical link faults.
5. Repeat and run a five-minute stable input test. Send BOTH live status
   output and any changed timing reports. Check visually for color channel
   swaps, tearing and stale frames. This test is necessary before optimizing
   toward every incoming frame / full-rate unique updates.
6. Rollback: program the preserved previous .bit/.ltx, or source:
      source D:/FPGA/sdi_rx_ddr_live_720p60/revert_live.tcl
   Then rebuild the original sdi_rx_ddr_top. Unused added sources and VIO
   remain in project, but the prior selection, MIG and constraints are intact.

VALIDATION PERFORMED HERE
- Independent Python model: 3,000,000 randomized cycles, 58,581 complete
  model output frames, 19,166 switches, 39,220 repeats, 50,083 rejected
  model attempts, 28 simultaneous take+publish events, 813,737 request
  stalls; no mixed frame, bank overlap, or unverified publication in model.
  Full production payload/address geometry and source-port integration
  checked; identical physical top-level ports.
- tclsh mocked install/repeat/revert, V3 preflight, correct MIG polarity
  and strict ordering, VIO shape and read_live_status parsing passed.
- A SystemVerilog testbench (tb_live.sv) is provided for actual shortened
  frame RTL simulation, including native arbiter, capture, data packing,
  valid switch, incomplete/BAD candidate hold, readback mismatch rejection
  and recovery. No Vivado or HDL simulator available here, so NOT run.
  Optional Vivado command prompt, extracted new folder (adjust source path
  to your working project if necessary):
    xvlog D:/FPGA/sdi_ddr_720p60/ddr_color_pattern.v
    xvlog D:/FPGA/sdi_rx_ddr_720p60/ddr_capture_arbiter.v
    xvlog live_frame_slots.v ddr_live_capture.v ddr_live_player.v
    xvlog -sv tb_live.sv
    xelab tb_live -s tb_live_sim
    xsim tb_live_sim -runall
  This is a reduced-size transaction test, not a physical DDR simulation.
  No bitstream is provided. Build and verify actual implementation.
