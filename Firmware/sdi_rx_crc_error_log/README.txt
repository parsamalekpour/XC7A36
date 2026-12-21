SDI RX CRC V5 -- LAB-ONLY error-event logging
XC7A35T-2CSG324C-2 / LMH0341 / 1080p59.94/60 3G Level A
=======================================================
V4 hardware result: 3,283 CRC-bad lines out of 35,704,584
(~0.00919%, ~6.2/s at 60Hz), all Y and C mismatches on the same
lines; 73 framing failures. The 250,000-line scan at phase 9
showed no errors, yet continuous monitoring still sees errors.
Root cause not proved.

V5 preserves V4 calibration, original CRC/framing event predicates,
the pin assignments and the input capture clocks/constraints. It
adds a block RAM event log in the recovered core clock domain:
- First 64 qualified CRC-bad lines or framing-failure events after
  calibration completes. Automatic freeze when full; an optional
  VIO freeze can capture fewer events. Continuous CRC counters
  keep running even after freeze.
- Two received line numbers (Y and C), decoded from LN0/LN1.
  LN valid flags check reserved bits, inverted bit 8 and legal
  line number range 1..1125 (SMPTE ST 292-1 table 1).
- CRC syndrome per channel (computed CRC XOR received 18 CRC bits).
  A zero syndrome with a CRC bad flag may mean a CRC complement
  formatting error, which is recorded separately.
- Approximate timestamp in increments of 1024 recovered core cycles
  (~6.90us at 148.5MHz), with interval between records in microseconds.
- Framing-failure position (expected C/Y-pair counter), EAV/CRC-word
  presence flags, alignment orientation and dual event indication.

These diagnostics do not identify a physical lane by themselves.
A line number is reliable only if it was captured and format-valid;
even a format-valid number may be erroneous on a CRC/framing-failed
line. Framing records can be incomplete: do not interpret CRC
syndrome unless CRC_words_seen=1. A fixed failure on the same line
may suggest a shared upstream or content-linked issue, and random
bursts may suggest input/clock disturbances, but neither proves cause.

1. Extract and source in Vivado Tcl Console:
       set ::with_vio 1
       source D:/FPGA/sdi_rx_crc_error_log/create_project.tcl

2. Run Synthesis, Implementation and inspect Timing Summary and DRC.
   Added core-domain logging may change FPGA placement/routing and
   timing even though the original receive datapath is unchanged.
   If any internal path fails or any DRC blocks implementation,
   send the report; do not disable timing/DRC. Like V4, initial
   LVDS input setup/hold may remain unclosed at some sampling phases,
   so this is strictly a laboratory diagnostic, not timing sign-off.
   N2/N1 still are not clock-capable. No termination changes:
   DIFF_TERM=FALSE assumes installed external 100-ohm termination
   on all 5 data pairs and RXCLK. Verify population.

3. Connect the known optical 1080p60 source BEFORE programming.
   Program .bit and matching .ltx with the source stable.
   Wait ~90-120s or longer for V4-equivalent calibration, then allow
   ~30-60s for log to fill at previous observed error rates.

4. In Hardware Manager Tcl Console:
       source D:/FPGA/sdi_rx_crc_error_log/read_live_counters.tcl
   It reads only input probes and prints decimal plus hex, avoiding the
   prior error from querying INPUT_VALUE on an output probe.
   Wait for scan_state=9, ideally log_count=64, log_frozen=1.
   Then execute:
       source D:/FPGA/sdi_rx_crc_error_log/read_error_log.tcl
   This freezes ONLY the log (if not already full), reads each
   saved row and prints CSV-like output. Send all of that output.
   If no errors logged yet, script does not freeze and requests retry.
   If partial log is frozen, reprogram to collect another. VIO
   freeze_req defaults to zero on reprogramming; if MMCM lock loss
   restarts calibration without reprogramming, user may need to
   clear log_freeze before the new RUN if it had been set manually.

5. Existing phase table can still be read:
       source D:/FPGA/sdi_rx_crc_error_log/read_phase_table.tcl
   Original V4 VIO inputs 0..15 and output0 retain their mapping.
   V5 inputs: 16 log_data (128 bits), 17 log_count (7 bits),
   18 log_frozen (1 bit). Outputs: 1 log_index (6 bits),
   2 log_freeze (1 bit). Output probes are not INPUT_VALUE objects.

Interpretation:
   - type=CRC: qualified, framed line with CRC data/complement mismatch.
   - type=FRAME: qualified framing loss, possibly missing/shifted TRS.
   - pos nominal 2199 for CRC event at next SAV; different values
     can locate some framing losses.
   - Y_line/C_line interpreted when respective LN_ok=1. CRC protects
     line data and LN, not horizontal ANC. Do not equate errors per
     checked line with physical serial BER.
   - Y_syndrome/C_syndrome are hex 18-bit XOR differences, not counts.
   - delta_us time spacing is approximate, 0 for first event.
   - hypothesis=0 forward lane order; 1 reversed 5-bit group order;
     dual_event=1 means both checker candidates fired same core cycle,
     only candidate0 stored.
   - Logs stop at 64; continuous run counters include later failures.

References: SMPTE ST 292-1:2018 clauses 5.3/5.4 and Tables 1/2.
Testing: Python reference tests passed for CRC/alignment, phase ranking,
line number packing, log field packing and Gray counter transitions.
Tcl record decoding checked with a synthetic 128-bit record. Included
three Verilog/SystemVerilog testbenches for checker, phase rank and log.
Vivado/HDL simulation, actual synthesis/implementation, routing timing
and hardware behavior were NOT tested here (Vivado unavailable).
