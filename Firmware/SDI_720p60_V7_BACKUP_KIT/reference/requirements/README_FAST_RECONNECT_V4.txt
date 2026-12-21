720p60 LIVE VIDEO — FAST RECONNECT PHASE GUARD V4
================================================
Upgrade for the working sdi_rx_ddr_live_top project with phase guard V3.
Only phase_scan.v is replaced. No new top, MIG, DDR arbiter, TX, frame
capture, ownership algorithm, XDC, termination, or VIO changes.

CAUSE
V3 resets its scan on recovered RX MMCM lock loss, discards the phase
and repeat-scans from zero. Even the shortest successful cold V3 scan
usually requires 5 x 250000 line checks plus 250000 final line checks:
1,500,000 / 45000 lines/sec = 33.333 s, plus lock/settle overhead.
This explains a long warm rejoin delay if RX lock drops. The optical
source or converter may itself also take time to restore valid SDI.

V4 COLD BOOT
Exactly the previous V3 long eye scan: 250000 lines per point, early
five consecutive clean points or full circular >=3 clean-point fallback,
independent final 250000-line check and 8-clock late-error drain. Cache
is empty until the first successfully qualified phase. It is not saved
in flash and does not survive reprogramming/power-off. Cold startup
therefore can still take ~33s or longer.

V4 WARM RECONNECT
1. Keep last independently qualified phase index in a configuration-
   lifetime register. On RX MMCM lock loss, reset only the RX MMCM
   using existing reset path; preserve cached index and all DDR/TX
   state. Do NOT keep stale physical phase_step across MMCM reset.
2. On lock reacquisition, restore cached phase using the existing
   PSEN/PSDONE handshake, one acknowledged fine phase step at a time.
   Reset/relock restores initial phase from MMCM configuration:
   AMD/Xilinx UG472, Dynamic Phase Shift Interface in the MMCM and
   LOCKED port descriptions.
3. Settle and reacquire a single unique lane hypothesis. State 14
   requires 64 fresh consecutive complete CRC-clean line-check events
   with the same qualified hypothesis, followed by 8 status clocks
   to catch delayed independent error toggles. A CRC/framing error
   or ambiguous/lost/changing hypothesis restarts the streak.
   Warm streak time alone = 64/45000 = 1.422 ms.
4. Only then assert existing scan_state=9 RUN. Frame parser still
   waits for a complete legal frame; all 750 line intervals are
   checked, valid length and markers, then DDR readback fingerprint
   comparison before publishing to the protected live bank.
   The TX read scheduler switches at a complete-frame boundary.
   Last verified picture stays frozen during the entire process.
5. Cached phase timeout is a bounded 2^25 status-clock window (not a
   fixed delay; exit immediately when the streak succeeds). If no
   clean streak or PS handshake fails, reset RX MMCM and perform
   SHORT recovery eye scan: 512 checked lines per point with a
   2^22 status-clock timeout per point (status oscillator frequency
   is not precision time), same 5-point early/3-point circular
   selection rule and independent 512-line final measurement.
   A five-point short scan + independent recheck costs about 68.3 ms
   of line checks, plus settle/lock and time spent at invalid points.
   No warm fallback runs the long 250000-line-per-point cold scan.
   If a short scan cannot qualify, retry cached/short scan, keeping
   the last image. Cache updates only after successful admission.
   Short recovery evidence is deliberately less statistical coverage
   than cold qualification; full per-frame integrity is not relaxed.
6. If MMCM lock stays asserted through loss of optical input, the
   original RUN path still lets the frame parser reject and re-align
   as before; no deliberate extra wait on that path.

EXPECTED LATENCY
Warm cached check itself only ~1.42ms of line measurement + settle and
PS/MMCM lock times. A 60Hz frame is 16.67ms. A complete new valid frame
must arrive (wait 0..16.67ms to next frame boundary, then acquire 16.67ms),
memory verification must complete, and TX must begin an entire new frame.
Aim for a few frame periods (roughly 25-70ms after a stable valid input
and recovered clock in the normal cached-phase case), not an exact
guarantee. Source lock / converter time, poor signal, rejected frames or
cached phase fallback may add delay. True instantaneous zero-latency
recovery is incompatible with verifying a whole incoming frame first.
No guarantee for a faulty physical input or timing not signed off.

INSTALL
1. Keep your working live .bit and .ltx, and back up phase_scan.v.
2. Extract into a separate folder:
       D:/FPGA/sdi_rx_ddr_720p60_fast_reconnect_v4/
3. In the CURRENT WORKING Vivado live project's Tcl console:
       get_property TOP [get_filesets sources_1]
       get_files *phase_scan.v
   Expected top sdi_rx_ddr_live_top. There must be exactly ONE referenced
   phase_scan.v; typically D:/FPGA/sdi_rx_ddr_720p60/phase_scan.v.
   Copy the extracted V4 phase_scan.v over THAT referenced file ONLY.
   Do not add a second module or replace the live top. No install/
   upgrade_project Tcl needed. No MIG or other source edits.
4. Close the open implemented design, reset synthesis and implementation,
   and rebuild. Open the implemented design and run:
       source D:/FPGA/sdi_rx_ddr_live_720p60/check_timing.tcl
   Review setup, hold, DRC and CDC. Previous external RX pin-to-IDDR
   timing violations on non-clock-capable RXCLK are still unresolved
   by this patch. A bench test is appropriate only with internal
   timing and hold clean, no new DRC errors, and only the same known
   external RX setup violations under the prior controlled test policy.
   Do not claim production timing closure or add false paths.
5. Generate/program new bitstream and matching .ltx after review.
   Wait for initial live picture (cold calibration still long).
6. Disconnect the optical input for 5-10 seconds. Output should retain
   the scene. Reconnect and verify moving input resumes promptly.
   Test multiple times and with different disconnect lengths.
   Run:
       source D:/FPGA/sdi_rx_ddr_live_720p60/read_live_status.tcl
   At warm cached success: scan_state=9, selected_index same as before
   (previously 2), phase_step same as before (previously 32), valid_mask
   and pass_mask ONLY one selected bit (previously index 2 => 0x4).
   This single-bit mask is intentional: it describes a short recheck
   of a remembered point, not a fully measured eye. Short fallback
   may use another selected index and a multi-bit mask. Existing
   read_live_status text mentioning V3 is generic and can be ignored
   for V4. Runtime RX counters may reset on RX-only restart.
   capture_verified/live_switches/played_frames increase again,
   owner_error=0, capture_ram_errors=0, capture_protocol_errors=0,
   arb_error=0, capture_fifo_fault=0, tx_underruns=0, run_interrupted=0.
7. For a persistent delay, unplug input, run the watcher and reconnect
   while it is sampling (12 seconds):
       source D:/FPGA/sdi_rx_ddr_720p60_fast_reconnect_v4/watch_reconnect.tcl
   It prints RX state, phase, mask, verified captures, live bank switches,
   repeat/played counts and underruns. JTAG polling cannot measure
   sub-frame latency; use the screen to judge visual recovery.
   If state remains WAIT_LOCK, input recovery has not completed.
   If state 14 persists, cached phase has not produced a clean streak.
   If state 3 appears after warm timeout, a SHORT sweep is underway.
   If state 9 is already reached but capture_verified/live_switches
   do not advance, inspect RX frame/parser/capture/DDR diagnostics.
8. To revert, restore backed-up V3 phase_scan.v and rebuild, or program
   preserved working live .bit/.ltx.

VALIDATION
Independent model checked 20,011 eye masks, 2,500 randomized warm
qualification traces, late error rejection, loss of lock, bounded
fallback, retry and changed eye cases. Port list unchanged; existing
capture permission still only RUN. Read-only watcher tested using
mock Tcl VIOs with clocks running and absent.
Included actual RTL testbench tb_fast_reconnect.sv, not executed here
(no HDL simulator or Vivado available). Optional Vivado command prompt:
    xvlog phase_scan.v
    xvlog -sv tb_fast_reconnect.sv
    xelab tb_fast_reconnect -s tb_fast_reconnect_sim
    xsim tb_fast_reconnect_sim -runall
No bitstream or hardware timing guarantee. Bench recovery test required.
