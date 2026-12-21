720p60 LIVE VIDEO — LINK GUARD V5
================================
Install on the working live V4 project, with FAST_VERIFY/cached-phase
phase_scan.v. This is additive: the existing V4 top and source files
remain referenced and unmodified. Keep a copy of the working .bit/.ltx.

DIAGNOSIS
The reported 12-second V4 watcher log spent nearly all samples in
RESET or WAIT_LOCK, phase_step=0, pass_mask=0, qualified=0. One WAIT_PS
sample indicates it briefly got far enough to request phase stepping.
capture_verified=347 and live_switches=347 stayed constant, but repeat
and played frame counts advanced, tx_underruns=0, serializer_lock=1,
run_interrupted=0. This locates the problem before sustained RX clock
lock/phase qualification, not in the protected frame buffer or output.
The original serializer_lock is TX lock; it is NOT LMH0341 RX CDR lock.

V5 uses the existing schematic/previous lock-test inputs:
  FPGA T6  LVCMOS25  des_lock_n (LMH0341 LOCK active LOW)
  FPGA P17 LVCMOS33  sfp_los    (optical loss-of-signal active HIGH)
Both are input-only. RX LVDS termination/clock routing/DDR/TX remain
unchanged. No LMH reset is performed on fiber unplug/replug.

Independent status-clock guard:
  1. Hold RX MMCM reset while SFP reports loss or LMH CDR unlocked.
  2. Wait for 2^17 consecutive link-good status clocks (~2ms at
     nominal CFGMCLK 65MHz), then hold reset an additional 2^12 clocks.
  3. Require the raw RX MMCM LOCKED signal high for 2^16 clocks
     (~1ms) before passing lock to existing V4 scanner.
  4. Retry RX MMCM reset if raw lock pulses and disappears or does not
     qualify after 2^21 status clocks (~32ms at nominal frequency).
  5. V4 still restores cached phase, waits for clean CRC evidence, and
     captures/verifies a full frame before switching output at a frame
     boundary. DDR/TX never share the receive reset.

These delays scale with CFGMCLK and are not calibrated milliseconds.
A few extra ms are intentional to avoid repeatedly starting phase
movement with an unstable recovered clock. The patch can help if the
premature attempts are the cause; hardware CDR/LOS/RXCLK trouble may
still take longer or prevent recovery. No instantaneous guarantee.

INSTALL
1. Keep V4 working .bit and .ltx, back up your project.
2. Extract into a DIFFERENT new folder:
     D:/FPGA/sdi_rx_ddr_720p60_link_guard_v5/
   Do not overwrite any V4 folders or project sources.
3. Open CURRENT V4 live Vivado project. Tcl console:
     source D:/FPGA/sdi_rx_ddr_720p60_link_guard_v5/install_link_guard.tcl
   The top changes to sdi_rx_ddr_live_link_top. The new top is derived
   from the previously supplied live top with only RX guard additions.
   Existing V4 phase scanner, DDR capture, TX and MIG are reused.
   A new 13-input/1-output independent-status-clock VIO is generated.
   If your original live top has any manual customizations, compare it
   against the new top and port those changes before using this patch.
4. Reset synthesis and implementation, rebuild. Open implemented
   design and run:
     source D:/FPGA/sdi_rx_ddr_720p60_link_guard_v5/check_link_timing.tcl
   Check pinout, timing summary, hold, DRC and CDC. Previous bench-only
   non-dedicated RX clock route (N2/N1) and unresolved external RX setup
   constraints are UNCHANGED by this patch. Only proceed on the bench
   if internal setup and hold are clean, no new DRC errors, and only
   the same known external RX setup violations remain under the prior
   controlled test policy. This is not production timing sign-off.
5. Program fresh .bit and matching .ltx. Wait until first live image.
   Cold V4 full calibration may still take ~33s or longer.
6. Unplug input, run the watcher, then reconnect while it samples:
     source D:/FPGA/sdi_rx_ddr_720p60_link_guard_v5/watch_link_guard.tcl
   For a longer retry after sourcing:
     fr_watch_link 45 250
   The source performs an initial 20-second watch.
   Send the CSV from unplugged to recovered. Watch moving scene and
   ensure that output freezes and remains locked until the next good
   complete frame. Repeat several times.

WATCHER FIELD INTERPRETATION
  CDR=1: LMH0341 lock pin indicates locked.
  light=1: SFP reports no optical loss.
  gate=1: both external indications have passed debounce.
  raw_mmcm=1: synchronized FPGA RX MMCM LOCKED.
  qualified_mmcm=1: guard accepted stable RX clock.
  physical_reset=1: receive MMCM held reset.
  scanner_reset=1: original V4 scanner requests reset.
  guard_state: 0 HOLD, 1 ACQUIRE, 2 QUALIFIED.
  cdr_drop and los_drop: falling edges of positive-good indications.
  mmcm_drop: all synchronized lock falling edges, INCLUDING deliberate
    resets; not necessarily an independent fault count.
  retries: guard timeout/unstable raw-lock retries.
  attempts: RX reset releases for acquisition.
  scan_state: WAIT_LOCK -> cached move/FAST_VERIFY -> RUN versus fallback.
  live_switches: new verified displays; repeat_frames: frozen playback.
  TX_lock=1 and run_interrupted=0: good independent output operation.

If light remains 0 after reconnect, examine SFP/optical path/LOS input.
If light=1 but CDR=0, investigate LMH0341 input lock/level translator.
If light=1 and CDR=1 but raw_mmcm stays 0 or retries increase, investigate
recovered clock and FPGA MMCM path; note N2/N1 are not dedicated FPGA
clock input pins. If raw and qualified lock are stable but scan never RUN,
investigate phase selection and SDI CRC/hypothesis. If RUN is reached
without live_switches increasing, investigate capture/frame verification.

If the board's status translator or LOS indication is suspected faulty,
there is a diagnostic ONLY bypass: Hardware Manager VIO u_rx_link_vio,
probe_out0 (rx_bypass_external) = 1, commit. It ignores CDR/LOS for guard
release but still requires stable raw MMCM, V4 phase/CRC and full frame
verification. Use this only to compare indications and restore output
to 0 afterward. Default = 0, including after programming. Do not treat
bypass as a hardware fix.

JTAG timestamps are host observation times, not electrical-event times.
No high-speed scope is required for this diagnostic. CDR/LOS/MMCM are
indications, not proof of correct input data.

ROLLBACK
  source D:/FPGA/sdi_rx_ddr_720p60_link_guard_v5/revert_link_guard.tcl
  Original V4 top restored and V5-only pin XDC disabled. Rebuild, or
  simply program your preserved working V4 .bit/.ltx.
  To reinstall, source install_link_guard.tcl again.

VALIDATION
Source diff inspected: unchanged TX, DDR, capture, ownership, CRC and
original LVDS/clock constraints. VIO watcher mocked with both good and
unavailable UI clocks. A standalone scaled-parameter RTL testbench is
included (tb_link_guard.sv). No Vivado or HDL simulator available here;
the testbench has not been run, and no FPGA timing/bitstream/hardware
result is claimed. Optional Vivado shell:
    xvlog rx_link_guard.v
    xvlog -sv tb_link_guard.sv
    xelab tb_link_guard -s tb_link_guard_sim
    xsim tb_link_guard_sim -runall
