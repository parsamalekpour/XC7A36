720p60 LIVE VIDEO — MMCM RECOVERY V6
==================================
Additive upgrade from the installed V5 project. Preserve V5 bit/ltx and
project backup. Do NOT overwrite old source directories.

WHY V6
V5 log: optical signal and LMH0341 CDR both returned high at host sample
2880ms; CDR/LOS drop counts stayed 3 subsequently. From 2880 to 20022ms
the MMCM retry counter increased 15529 -> 31446: ~929 retries/sec.
Qualified MMCM never seen high in the host samples; no new displayed
frame switches. The TX stays locked and repeat count increases.
The receiver-side lock failure is isolated, not a DDR/TX issue.

V5 directly decoded physical reset from guard_state == HOLD or other
conditions. A multi-bit state transition ACQUIRE (01) to QUALIFIED (10)
can transiently look like HOLD (00) if routing is skewed. Whether that
actually happened in the implemented V5 hardware is NOT established by
JTAG. The original scanner's reset state decode was also combinational.
V6 makes physical RST a dedicated status-clock flip-flop output
(DONT_TOUCH), and separately registers the qualified lock. It samples
scanner reset requests rather than wiring that decode directly to the
MMCM. It requires the same stable-lock period (2^16 cycles) and
increases reset hold after a failed attempt from 2^12 to 2^17 status
cycles (~2ms at nominal 65MHz). The status clock is not precision time.
AMD UG472 requires MMCM reset after loss of LOCKED. We do not bypass it.
The normal final CRC and whole-frame DDR verification are unchanged.
No changes to V4 cached phase, MMCM multiplication or compensation,
RX LVDS termination, DDR, TX, frame ownership, external pin constraints.
The default build adds NO additional path from the RX clock input.

INSTALL
1. Extract into a DIFFERENT new folder:
     D:/FPGA/sdi_rx_ddr_720p60_mmcm_recovery_v6/
2. Open the V5 Vivado project. Tcl console:
     source D:/FPGA/sdi_rx_ddr_720p60_mmcm_recovery_v6/install_mmcm_recovery.tcl
   New top sdi_rx_ddr_live_mmcm_top, based on previously supplied V5 top.
   Source files and new VIO are added, old V5 source/IP preserved.
   If your original V5 top has additional manual customizations, review
   and carry those over into the new top before using V6.
3. Reset synthesis and implementation, rebuild, open implemented design.
     source D:/FPGA/sdi_rx_ddr_720p60_mmcm_recovery_v6/check_timing.tcl
   This checks that physical RST is directly FF-driven in the routed
   implementation, and verifies V5 input pins and generates timing,
   clock interaction, CDC and DRC reports. Check internal setup/hold and
   no new DRC errors. Non-dedicated RX clock pins N2/N1 and previous
   external RX setup violations are not cured. This is bench testing,
   not production timing sign-off. Do not waive new timing violations.
4. Program the fresh .bit with matching .ltx. Wait until live video.
   The first cold V4 scan still needs ~33s or longer. If no live picture
   after initial startup, run the watcher without unplugging first.
5. Disconnect, run:
     source D:/FPGA/sdi_rx_ddr_720p60_mmcm_recovery_v6/watch_mmcm.tcl
   Reconnect during the 20s sampling interval. If needed, a longer watch:
     v6_watch 45 250
   Send the CSV. Test multiple reconnects if successful.

NEW DIAGNOSTICS
  qualified_entries: number of transitions into qualified MMCM lock.
  last_lock_cycles: length of most recent completed raw LOCKED high pulse.
  max_lock_cycles: max since programming, including old stable periods.
  current_lock_cycles: length of currently active raw lock high streak.
    (Cycles in nominal 65MHz status clock; divide by ~65000 for ms.)
  input_stopped, feedback_stopped: MMCME2_ADV dedicated status outputs
    synchronized into status domain.
  input_stop_events, feedback_stop_events: rising edges of those status
    flags; commanded MMCM resets may affect them, so they are not proof
    of physical clock interruption.
  ps_requests, ps_completions: cumulative dynamic phase commands/acks.
  scanner_resets, reset_asserts, qualified_drops: lifetime counters.
  raw_MHz: NA with optional raw meter disabled (default).
  Live switches should resume growing while the TX lock stays high and
  run_interrupted remains 0. JTAG sample times are host-observed.

If retries increase but qualified_entries does not, the raw clock never
stayed locked for the guard threshold. If qualified_entries and
qualified_drops increase with phase requests, investigate possible
lock loss after phase movement. If input/feedback stopped flags appear,
check the relevant clock paths; interpret alongside commanded resets.
The previous V5 saturation counters and V6 counters are lifetime, so
compare changes across reconnect rather than absolute totals.

OPTIONAL INDEPENDENT RX CLOCK FREQUENCY METER (only if still failing)
The primary V6 build avoids an extra route on the non-clock-capable
RXCLK input. Optional meter uses an additional BUFG on the raw IBUFDS
output, independently of RX MMCM, and uses verified Y1=100MHz as the
reference. Source divide-by-32 toggles are synchronized into status
clock; estimate from their counts measured in the same window.
     source D:/FPGA/sdi_rx_ddr_720p60_mmcm_recovery_v6/set_raw_meter.tcl
     v6_set_raw_meter 1
Then rebuild and review implemented timing/DRC again, program matching
.bit/.ltx, and run watch_mmcm.tcl. raw_MHz should be around 148.500 for
720p60 (148.352 for 59.94). It should read ~0 if raw clock stops, although
the LMH may free-run when no input is connected. A good average does
NOT rule out jitter, phase slips or very short interruptions.
Extra BUFG loading may change RX routing; if new timing errors or
placement errors occur, disable it and retain default diagnostic:
     v6_set_raw_meter 0
Rebuild. No additional timing exceptions are supplied for meter.
Do not add an extra dedicated-route waiver.

VIO MANUAL TESTS (optional; normally leave both outputs at zero)
u_rx_mmcm_vio probe_out0 = rx_bypass_external: same diagnostic bypass as
V5, never bypasses raw MMCM lock qualification or CRC.
probe_out1 = rx_force_hold: hold only RX MMCM in reset; TX continues
frozen. Commit 1, wait 100ms, then commit 0 to test manual recovery
while the fiber remains plugged in. Restore both outputs to 0.
Neither output resets DDR, TX or LMH, and neither permits unverified
frames.

ROLLBACK
     source D:/FPGA/sdi_rx_ddr_720p60_mmcm_recovery_v6/revert_mmcm_recovery.tcl
Old V5 top restored, removes optional generic, keeps V5 pin constraints.
Rebuild or program saved V5 bit/ltx.

VALIDATION
Source diff downstream of the RX MMCM is identical to V5. Independent
transition-policy model ran 150,000 randomized steps, structural checks
passed and watcher mock ran with meter enabled/disabled. The included
standalone tb_recovery.sv is NOT executed here (Vivado/HDL simulator
unavailable). No claim of FPGA timing closure or hardware fix yet.
    xvlog rx_link_guard_v6.v
    xvlog -sv tb_recovery.sv
    xelab tb_recovery -s tb_recovery_sim
    xsim tb_recovery_sim -runall
