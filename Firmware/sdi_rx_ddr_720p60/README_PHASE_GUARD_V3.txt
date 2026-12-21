720p60 RX+DDR+TX — RX PHASE GUARD V3
===================================
This updates ONLY phase_scan.v from the previous V2 combined-project patch.
The DDR3L, TX, frame capture logic, IP, XDC and VIO ports stay unchanged.

WHY
Two status snapshots showed scan masks 0xFFF then 0xFF and phase step
192 then 128 while playback counts increased continuously. The RX scan
restarted, consistent with a synchronized RX MMCM lock loss. The precise
source of that loss is not established by the old VIO interface. No
candidate input frames had been attempted. The DDR playback was healthy.

POLICY
- Each test point still requires 250000 line checks with zero CRC/framing
  errors and no ambiguous alignment. Five consecutive clean samples permit
  early selection of their center. A clean first five samples (steps
  0,16,32,48,64) selects index 2 / step 32. The two measured neighboring
  points on each side provide empirical margin, not verified analog timing.
- The selected phase is revisited and independently qualified for another
  250000 zero-error lines, requiring unique alignment and the existing
  eight-status-clock drain for late error toggles BEFORE state 9.
- If no five consecutive clean samples are found in the linear sweep,
  finish the full 21-point scan; keep V2's circular >=3 clean-point fallback
  and independent final validation. No minimum-error phase is accepted.
- First-five-clean case takes approximately 33.3 seconds of line checking
  plus lock/settle/phase movement overhead (720p60, 45000 lines/second).
  Full sweep is still approximately 122 seconds if all phases finish.
- On actual synchronized RX MMCM lock loss the scanner still clears the
  masks, resets MMCM and starts over. status_flags bit 3 now preserves
  lock_loss_seen OR the existing error flag until reprogrammed. During
  SETTLE/TEST after a restart, bit 3 indicates past synchronized lock loss.
  In RUN, bit 3 may mean past lock loss OR current CRC/framing errors.
  It is diagnostic only and does not relax admission or TX operation.
- Capture remains inhibited until sufficient phase evidence and independent
  recheck. Output still uses the verified DDR test pattern, not live input.

INSTALL
1. Keep the 720p60 fiber input stable. Back up
   D:/FPGA/sdi_rx_ddr_720p60/phase_scan.v.
2. Extract into D:/FPGA/sdi_rx_ddr_720p60 and replace ONLY phase_scan.v.
   Do not add the testbench or Python script as synthesis sources.
3. Make sure the actual open project top is sdi_rx_ddr_top.
   get_files *phase_scan.v
   must show just the updated file, not a copy in the old playback folder.
4. Close any open implemented design, reset synthesis and implementation,
   run Generate Bitstream, and check timing with implemented design open:
   source D:/FPGA/sdi_rx_ddr_720p60/check_timing.tcl
   Review setup, hold, CDC and DRC. No timing exceptions are added.
   The prior input setup failures (RX pin to IDDR, non-clock-capable RXCLK)
   remain unresolved by this digital patch. If only those same RX input
   setup paths fail, internal timing/hold pass, and there are no new DRC
   errors, a controlled bench diagnostic can continue (user-approved).
   This is not a timing-closed or production-ready design.
5. Program matching new bit/ltx in Hardware Manager.
   Wait about 45-60 seconds if the first five points are clean. Run:
   source D:/FPGA/sdi_rx_ddr_720p60/read_capture.tcl
   The older script's "wait 2+ minutes" message is generic; it can remain.
   If scan_state=3 and masks progress, allow the full sweep if required.

EXPECTED (first-five-clean case)
scan_state           = 9
selected_index       = 2
phase_step           = 32
valid_mask           = 0x00001f (31 decimal)
pass_mask            = 0x00001f (31 decimal)
qualified_status     = 1 or 2 (one unique alignment)
lines_checked        = increasing
y_crc_errors         = 0
c_crc_errors         = 0
framing_errors       = 0
capture_attempts     = increasing
capture_verified     = increasing
capture_ram_errors   = 0
capture_protocol_errors = 0
arb_error            = 0
capture_fifo_fault   = 0
tx_underruns         = 0
run_interrupted      = 0
Other valid clean windows may select different indices and masks.
A partial mask is now intentional. If state 10, repeated mask clears,
or status_flags bit 3 appears during a fresh scan, send the complete
status report. If capture verifies frames, run again after five minutes.

VALIDATION
Independent model passed 20,011 masks and final admission cases, with
unchanged module port list. HDL testbench included, not executed here
(no HDL simulator or Vivado available); this is not a bitstream.
Optional in Vivado command prompt, in the extracted patch directory:
  xvlog phase_scan.v
  xvlog -sv tb_phase_guard.sv
  xelab tb_phase_guard -s tb_phase_guard_sim
  xsim tb_phase_guard_sim -runall
