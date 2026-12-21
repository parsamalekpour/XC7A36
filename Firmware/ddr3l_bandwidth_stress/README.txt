XC7A35 / 3G-SDI FPGA - DDR3L BANDWIDTH STRESS TEST
=================================================
Revision 1 | Vivado 2019.1 | Upgrade of your VERIFIED DDR3L project.

PURPOSE
Measure sustained read and write throughput independently and together;
stress the x8 DDR3L at DDR3-800 and verify address-derived data continuously.
No SDI input or output is required. Both LMH chips remain in reset, like
the working RAM test. This test overwrites DDR contents (volatile RAM only).

1. EXTRACT AND USE YOUR WORKING MIG
- Extract this ZIP into D:/FPGA/ddr3l_bandwidth_stress so the Tcl files
  are immediately inside that directory.
- Before changing the project, preserve a copy of the previous working
  .bit/.ltx and optionally archive the project. Open your existing:
  D:/FPGA/ddr3l_board_test/memory_project/ddr3l_ram_test.xpr
- Do NOT create or customize a new MIG. Do not modify its pinout,
  clock, termination, voltage or memory speed.
- In the Vivado Tcl Console (project open, not Hardware Manager only):
      source D:/FPGA/ddr3l_bandwidth_stress/upgrade_project.tcl

The script checks your MIG XML (XC7A35T-2, MT41K512M8XX-107, native,
x8, 4:1, BL8, 100 MHz system clock, DDR3-800, no-buffer sys/ref, strict
ordering, external VREF, 512 MiB geometry, 1.35V and address map).
It matches the wrapper's reset polarity to the actual XML. It adds
new source files and two new VIO IPs; the old MIG IP is unchanged.
It selects ddr_bw_top as top and installs the known pinout pre-bitstream
check. Do not delete the new folder while the project references it.
You can revert to the old test by selecting old top ddr_ram_top and
restoring its original BURST_BITS=21 generic (or restoring your backup).

2. BUILD AND PROGRAM
- If Vivado has old runs, reset the synthesis/implementation runs.
- Run synthesis then implementation. Review all DRCs and timing summary.
  Do not program if design timing fails or DDR pin check fails.
- Generate bitstream. Use the actual new .bit AND its matching .ltx.
- Program FPGA. Wait about 20-30 seconds initially.
- Same active-low USER LED as before:
     OFF = reference MMCM not locked.
     Slow blink = calibration, fill/verify, or first mixed sweeps not done.
     Solid ON = initial region verification + >=3 mixed sweeps passed;
                stress traffic continues even with solid LED.
     Fast blink = data/protocol/timeout failure or observed clock/UI loss.
  For reliable diagnosis, use VIO values rather than LED only.

3. READ RESULTS IN HARDWARE MANAGER TCL
      source D:/FPGA/ddr3l_bandwidth_stress/read_bandwidth.tcl

Send the COMPLETE result, including the numeric "Mixed WORST total".
Run again after at least 2-5 minutes. The test continues indefinitely
until a mismatch, timeout, UI reset or reprogramming. An independent
status-domain sticky run_interrupted flag reports an observed clock/UI/
calibration loss after valid startup, even if the UI engine restarted.

EXPECTED healthy status (not measured on your hardware):
  core_ref_locked=1, ui_alive=1, calib_ok=1, sys_reset_released=1
  ui_reset_active=0, ram_pass=1, ram_fail=0, run_interrupted=0
  error_code=0, mixed_sweeps>=3 and increasing,
  region_bursts=67108864 (0x04000000) at full region.
  State 3 (MIX) or 4 (DRAIN) is normal; it is not supposed to stop.

State codes: 0 wait-cal, 1 full sequential fill, 2 full read-verify,
3 repeating mixed groups, 4 drain read responses, 5 error.
Error codes: 1 compare mismatch, 2 missing read end, 3 unexpected response,
4 no progress for 2^26 UI cycles (~0.67s), 5 invalid state.
On first error the traffic engine stops and retains error_code,
bad_address (MIG native byte/word location for this x8 device; 8 aligned),
bad_expected and bad_actual. On timeout data fields are zero, not a
meaningful comparison. If calibration resets, those UI-domain registers
may clear; run_interrupted is independent and sticky until reprogrammed.

4. TEST WORKLOAD AND UNITS
Default (REGION_BURST_BITS=26, CHUNK_BITS=7):
- Fill the complete 512 MiB (2^26 aligned BL8 bursts, 8 bytes each)
  with a unique address-dependent pattern. Record accepted-write rate.
- Read/verify the entire region, with up to 32 ordered reads pending.
- Split into two disjoint 256 MiB halves. Alternate 128 write bursts
  and 128 read requests (1 KiB each); read responses can still return
  during subsequent write command groups. Each write always has prior
  accepted WDF and at most two WDF beats are queued ahead.
- Drain all read responses at sweep end, swap halves, complement the
  rewritten half's data generation. Repeat forever; every written half
  is compared in the following sweep. Three sweeps after initial fill/
  verify ensure both halves have been rewritten and checked.
- One mixed sweep = 256 MiB written + 256 MiB read = 512 MiB transferred.
  Rates use real FPGA UI cycles at nominal 100MHz, not JTAG time.
  Initial write = accepted data/commands (short final queue drain not
  counted); initial read counts actual good responses. Mixed rate
  includes turnaround, stalls, refresh and read drain, not prefill.
  "Worst" is slowest completed mixed sweep since programming (not the
  worst instant service latency). Per-direction mixed rates are equal by
  construction. Decimal MB/s, binary MiB capacity.
- A PASS here is statistical for this memory pattern/workload, not a
  guarantee of every possible data pattern, DDR signal margin, nor of
  real-time SDI FIFO deadlines. Full stream integration is still needed.

720p60 (packed 20 bit/pixel 4:2:2):
  138.24 MB/s per direction; 276.48 MB/s total.
  Engineering acceptance target: >=350 MB/s worst combined (175 each)
  and no observed errors/interrupts throughout the bench run.
1080p60 (packed): 311.04 MB/s each, 622.08 MB/s combined without headroom.
  Sustained bandwidth alone does not establish real-time suitability.

5. IF NEEDED, RUN SHORT REGION OR LARGER BURSTS
Do the full default test first. For quick iteration in a project:
      set ::bw_region_bits 21
      set ::bw_chunk_bits 7
      source D:/FPGA/ddr3l_bandwidth_stress/upgrade_project.tcl
  21 = 16 MiB, 26 = entire 512 MiB. Never claim full capacity from 21.
For low mixed bandwidth, report the first results before tuning. We can
compare 128/256/512-burst chunk sizes using bw_chunk_bits=7/8/9.
Rebuild/reprogram each time and restore bits=26 for full range.
The test is not a continuous DDR physical read AND write at the same
time: DDR has one bidirectional bus. Mixed request chunks model the
shared bus serving queued read and write workloads.

6. VALIDATION / LIMITATIONS
- validate_model.py: passed 30 randomized reference runs, data-error
  injection, starvation, address boundary and counter arithmetic checks.
  This models protocol logic independently; it is not RTL simulation.
- validate_tcl.tcl: passed mock project upgrade with active-low/high
  reset, wrong-ordering rejection, VIO decode and known bandwidth math.
  It does not invoke Vivado.
- tb_ddr_bw_engine.sv: included RTL testbench for randomized command
  and WDF stalls, ordered read responses, injected data mismatch and
  timeout. With Vivado installed, optionally run in a Vivado Command
  Prompt from this extracted folder:
      xvlog ddr_bw_engine.v
      xvlog -sv tb_ddr_bw_engine.sv
      xelab tb_ddr_bw_engine -s ddr_bw_tb
      xsim ddr_bw_tb -runall
  Vivado/HDL simulator unavailable in authoring environment; RTL testbench
  has NOT been executed, and the design has NOT been synthesized/routed.
- No DRC/timing bypass added. Existing DDR clocks, pins and I/O standards
  are unchanged. Clock frequency alone still does not establish Y1's
  oscillator voltage rating or signal quality; verify fitted hardware.
- Source reference for MIG command/write/ordered responses: AMD UG586:
  https://docs.amd.com/r/en-US/ug586_7Series_MIS/Command-Path
  https://docs.amd.com/r/en-US/ug586_7Series_MIS/Reordering
