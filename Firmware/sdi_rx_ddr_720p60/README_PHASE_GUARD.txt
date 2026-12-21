720p60 RX+DDR+TX — RX PHASE GUARD V2 (BENCH DIAGNOSTIC)
====================================================
This is a small patch to the combined project, not a standalone Vivado
project and NOT a claim of external LVDS timing closure.

Observed Vivado 2019.1 routed timing report:
  WNS -1.903 ns, TNS -9.449 ns, 5 setup endpoints; WHS +0.042 ns,
  THS 0, no hold failures. All failed paths are rx_n[0..4] to their
  physical IDDR.D pins (rxclk -> mmcm_hi). The internal clocks pass:
  RX pair core +3.766 ns, DDR UI +2.660 ns, TX +0.855 ns, status +2.958 ns.
  Worst RX input setup -1.903 ns; worst RX input hold +1.428 ns.
  PVT worst-case setup+hold margin -0.475 ns in this route/model. A simple
  fixed phase adjustment cannot satisfy both reported worst margins;
  the MMCM dynamic phase scan is the existing experimental sampling method.
  RX clock N2/N1 and TX reference N17/P18 remain non-dedicated fabric clock
  routes. 33 DRC warnings, no DRC errors in supplied report; CDC flags
  include debug IP but also reset/ready crossings that need review for
  production. PCB delay skew is assumed zero in existing input constraints;
  measured/validated board timing is required for external signoff.

PATCH INSTALL (do not mix with old playback folder)
1. Back up D:/FPGA/sdi_rx_ddr_720p60/phase_scan.v.
2. Extract into D:/FPGA/sdi_rx_ddr_720p60, replacing ONLY phase_scan.v;
   README and test files may be kept but must not be added as RTL sources.
3. Close open implemented design, ensure project top is sdi_rx_ddr_top;
   get_files *phase_scan.v should show one referenced file from this folder.
   No upgrade/MIG recreation or XDC changes required.
4. Reset and rerun synth_1 and impl_1. Optional try placement and routing
   Explore directives (not guaranteed to improve input clock route):
      set_property STEPS.PLACE_DESIGN.ARGS.DIRECTIVE Explore [get_runs impl_1]
      set_property STEPS.ROUTE_DESIGN.ARGS.DIRECTIVE Explore [get_runs impl_1]
   Then open impl_1 and source:
      source D:/FPGA/sdi_rx_ddr_720p60/check_timing.tcl
   Send timing summary, DRC and CDC if changed. Do NOT disable RX timing
   paths or add false paths. External timing may still fail; this patch
   changes the calibration admission logic, not the physical clock path.
5. Full timing closure requires all setup/hold paths passing. If the ONLY
   remaining violations are the same RX input pin-to-IDDR setup paths and
   internal timing/hold are still clean, a user-approved laboratory test
   can use the calibrated receiver without claiming STA signoff. Keep the
   failing external timing report visible; use only the test-pattern TX
   output. Do not treat this implementation as a production build. For a
   production board, redesign the RX reference onto an appropriate clock-
   capable pin and validate the external timing including board skew and
   voltage/temperature corners. A re-route may improve this board but is
   not guaranteed. Do not waive new DRCs or internal timing failures.
6. For lab operation, wait >=2-3 minutes (longer if invalid scan points).
   source D:/FPGA/sdi_rx_ddr_720p60/read_capture.tcl
   scan_state=9 means a >=3-point clean span AND independent final measure
   succeeded. scan_state=10 means no sufficiently clean span or final
   validation failed (or PS handshake timeout). Capture remains inhibited.
   Original LED tracks TX playback, not RX eye. TX should remain test bars.

GUARD POLICY
- Require >=3 consecutive phase points with zero CRC/framing errors and
  full 250000 line checks each; circular eye boundaries supported. Adjacent
  points are 16 fine steps, ~320.7ps; three clean points span ~641ps.
  These are empirical sampled points, not proof of continuous eye width.
- Register the scan enable decoder before its existing two-flop crossing.
- Remove previous minimum-error fallback. Re-test selected center for
  250000 clean lines with unique alignment continuously qualified.
- Wait eight status clocks after final line event to admit independently
  synchronized late CRC/framing flags. Also drain at each eye test point.
- The existing top's scan_state==9 permission prevents RX capture in
  all other states. Output remains independent of RX calibration. Runtime
  errors after RUN still cause per-frame rejection, not global TX reset.
- State IDs added: 11 final verification, 12 final drain, 13 test drain;
  9 RUN, 10 FAIL unchanged. No VIO or top interface change.
- Final recheck is ~5.56 s on a 60 Hz 750-line signal; complete scan is
  at least another 116.7 s for 21 valid points. No guaranteed operation
  across PVT; CRC can miss certain corruptions. No phase margin on the
  TX output or DDR clock is changed by this patch.

VALIDATION
Independent Python model passed 20,009 phase masks, center/width/wrap
rules and final-validation admission/rejection checks. Module ports
unchanged. Included HDL testbench for clean window, narrow window and
late final CRC; not executed here, no HDL simulator/Vivado available.
Optional from Vivado command prompt, extracted patch directory:
    xvlog phase_scan.v
    xvlog -sv tb_phase_guard.sv
    xelab tb_phase_guard -s tb_phase_guard_sim
    xsim tb_phase_guard_sim -runall
No change to the actual I/O delay model, no false path, no bitstream.
