720p60 LIVE VIDEO — SAVED PHASE / FAST COLD BOOT V7
===================================================
UPGRADE to the working V6 Vivado project. Not a complete standalone project.
Keep your V6 backup, .bit and .ltx, and all old directories. No board pin,
MIG, DDR, frame integrity, TX or MMCM guard changes. No runtime SPI writes.

1. Extract this folder separately, e.g.
   D:/FPGA/sdi_rx_ddr_720p60_saved_phase_v7/
2. With the CURRENT V6 bit and matching .ltx running, connect stable 720p60
   input. Wait until live video (scan_state=9). Let it run a few minutes.
   Hardware Manager Tcl console:
       source D:/FPGA/sdi_rx_ddr_720p60_saved_phase_v7/export_v6_phase.tcl
   Six read-only VIO samples, one second apart; checks RUN, selected phase,
   clean mask, uniquely aligned stream, progressing checked lines/live
   frame switches, stable phase/error counts, optical/CDR/MMCM lock and
   DDR/TX health. Writes v6_phase_calibration.txt next to the script.
   Old error totals can be nonzero; they must not increase. For a longer
   check (after sourcing):
       v7_export_phase D:/FPGA/sdi_rx_ddr_720p60_saved_phase_v7/v6_phase_calibration.txt 61 1000
   If export fails, do not install using a stale file: diagnose/retry.
   This is per-board, per-input-format, per-build empirical calibration.
   A previous result was step 32/index 2; the exporter uses the CURRENT
   actual phase on your board, never assumes 32.

3. Open the working V6 project's Project Manager. Tcl console:
       source D:/FPGA/sdi_rx_ddr_720p60_saved_phase_v7/install_saved_phase.tcl
   New top sdi_rx_ddr_live_mmcm_v7_top; unique instance u_status now uses
   phase_scan_v7. Existing top/scanner sources remain in project. The
   installer checks baseline exactness and refuses unexpected variants,
   checks IP and imports only validated data (not executable Tcl).
   Sets top generic BOOT_PHASE_INDEX, preserves MIG_RESET_ACTIVE_LOW and
   RX_DIRECT_METER. Index 0..20 = phase step index * 16.
4. Reset/re-run synthesis and implementation, generate bitstream.
   Open implemented design and run:
       source D:/FPGA/sdi_rx_ddr_720p60_saved_phase_v7/check_timing.tcl
   Review setup/hold, bus-skew, CDC, DRC. No new waivers; RX external
   timing remains a board limitation. Preserve matching .bit/.ltx.
5. Program fresh V7 .bit over JTAG first (do NOT overwrite working V6
   flash image until confirmed). Input connected; should get live video
   much faster. Verify repeated actual power cycles after flash too.
   The V6 cfg tool and MMCM watcher probe names are unchanged. In JTAG:
       source D:/FPGA/sdi_rx_ddr_720p60_saved_phase_v7/watch_mmcm.tcl
   Optional: while V7 installed, test a deliberately stale valid index
   by changing the BOOT_PHASE_INDEX generic (keep all other generics),
   rebuild and expect full fallback if the phase is actually invalid.
   Never force RUN or bypass CRC. Use the original exported phase again
   for normal operation. You can manually set generic -1 for no seed.
6. Test input unplug/replug (last good frame retained and switch to new
   good frame). Check DDR/serializer lock, CRC, no TX underruns and all
   V6 frame rejection/readback gates. Only after passing, generate MCS
   using V7 .bit and the same known-good SPI flash settings as V6.

WHAT V7 DOES
On cold configuration, the boot phase is initialized from the measured
index saved in the bitstream. It is not marked as an independently
qualified cached phase. After the V6 RX clock guard locks, use acknowledged
MMCM dynamic phase steps, settle, and check 512 fresh consecutive clean
lines with stable UNIQUE lane hypothesis, including the existing 8-cycle
late-event drain. At 45k lines/s the 512-line streak is ~11.38ms.
Only after success does scan_state become RUN and the ordinary V6 frame
parser, whole-frame CRC/structure checks, DDR readback verification and
TX frame boundary switching take over. Before a good input frame is
available, V6's normal startup/test-pattern behavior remains intact.
No previous image is retained across power loss (DDR is volatile).

If the seed is wrong (routing, temperature, another board, invalid
stream), no CRC bypass: after the existing ~0.5s bounded verification
window or a missing phase acknowledgement, retire the seed and fall back
to the original V6 long cold scan (250000 lines per point and final
qualification). The fallback requires 5 early clean points or at least
3 contiguous clean points on a full sweep. Original cold FAIL behavior
is unchanged; if cold calibration fails, reconnect/power cycle after
restoring valid 720p60 input. If signal/clock drops before seed attempt
is completed, the seed can be attempted again after relock. Once a phase
has been independently qualified, V6's existing fast warm reconnect
(64 clean lines, short sweep fallback) remains unchanged.

EXPECTED TIMING
Old cold scan: minimum ~33.33s of line checks alone.
V7 normal saved phase: ~11.4ms of line checking, plus V6 original reset
(~129ms nominal), clock lock, DDR initialization/test pattern verification,
frame alignment/capture/verification and switching. Aim for live video in
well under a second or around one second after configuration and available
stable input, not a measured promise. Power-on flash load time is extra.
Actual cold scan fallback still lasts 33s or longer. Implementing a new
bitstream may move RX routes and change the best phase. Retest; if needed,
re-export the successful phase after a new scan, then rebuild. A saved
phase is not a permanent replacement for signal/timing margin.

ROLLBACK
    source D:/FPGA/sdi_rx_ddr_720p60_saved_phase_v7/revert_to_v6.tcl
Rebuild or program the previously saved V6 .bit/.ltx. Originals unmodified.

VALIDATION
This is a source-level upgrade. Tcl mock tests exercise export acceptance,
rejection, installer data checks, preservation of generics, rollback.
The included SystemVerilog testbench covers seed qualification, a stale
seed fallback, late CRC, disabled seed, interruption and warm reconnect.
Vivado/XSIM and hardware are not available here; testbench not executed.
    xvlog phase_scan_v7.v
    xvlog -sv tb_saved_phase.sv
    xelab tb_saved_phase -s tb_saved_phase_sim
    xsim tb_saved_phase_sim -runall
No claim of achieved V7 timing closure, hardware verification or latency.
