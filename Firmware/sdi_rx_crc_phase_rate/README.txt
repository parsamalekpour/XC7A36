SDI RX CRC V4 -- LAB-ONLY measured phase error-rate comparison
XC7A35T-2CSG324C-2 / LMH0341 / 1080p59.94/60 3G Level A
=============================================================
V3 hardware results established real reception and MMCM calibration,
but new checked-line interval had 1,536 CRC-bad lines / 13,662,439
checked lines (~0.01124%, ~7.6/s at 60Hz) and 54 framing events.
Almost all CRC-bad lines showed both Y and C mismatches. Root cause
is not established: clock/data capture, source, framing/decoder or
other receive-chain disturbance may contribute.

Why V4:
- A brief binary pass/fail test can miss low-rate errors. Use the same
  250,000 checked lines at every sampled phase (~3.7s/phase when fully
  aligned; ~78s for 21 successful measurements, plus settling).
- The same dynamic 297MHz/148.5MHz phase stepping as working V3.
  21 settings: 0,8,...160 fine steps at nominal ~20.04ps per step.
- Store Y/C CRC errors, unique CRC-bad lines, framing failures and the
  actual checked-line count for every phase. Timeout after 2^29
  configuration-clock cycles if 250,000 checked lines cannot be
  reached. Simultaneous qualified alignments invalidate that phase.
  A timeout/invalid row is never ranked as a clean phase.
- Choose center of longest consecutive circular run of zero-error
  completed samples, when possible. Otherwise define a diagnostic
  score = CRC-bad lines + 16 * framing events. The factor 16 is an
  engineering preference for robust framing, not a standardized BER.
  Prefer lowest weighted neighbor score: 2 * center + previous + next,
  all three phases completed; ties prefer lower center score.
  Fall back to the lowest individual score if no triplet is valid.
- Once selected, start fresh continuous counters (VIO probes 0..5).
  Selection does NOT mean error-free reception. The scan table is
  retained for readout. A detected lock loss restarts scan and counts;
  reprogram to repeat with the same or a different optical source.

1. Extract and source in Vivado Tcl Console:
       set ::with_vio 1
       source D:/FPGA/sdi_rx_crc_phase_rate/create_project.tcl

2. Run Synthesis, Implementation and Timing Summary. Compare all
   internal 297MHz, 148.5MHz, clock-crossing and status-control timing.
   Also inspect all DRCs. Input timing constraints are not removed.
   N2/N1 still are not clock-capable. This is a laboratory diagnostic;
   do not use as a timing-certified receiver. An initial static input
   timing warning may persist during variable-phase testing, but do
   not ignore DRC or failing internal logic timing. Do not waive DRCs.

3. Connect known 1080p60 source BEFORE programming. Program the .bit
   with its matching .ltx. Wait ~90-120s, longer if some phases time
   out. Do not unplug the source during scan. The LED fast blinks
   during scan; after selection, slow blink indicates error recorded
   OR scan failed, and solid means actively checking without errors.
   VIO scan_state 9=RUN,10=FAIL; all other states are intermediate.

4. In Hardware Manager Tcl Console execute:
       source D:/FPGA/sdi_rx_crc_phase_rate/read_phase_table.tcl
   It reads all 21 stored rows; copy the printed table for analysis.
   The script sets the input probe radix to HEX, converts display
   values to decimal, and updates ONLY the VIO row-read index output.
   It does not change MMCM phase or any board-control signal.
   If scan still ongoing, wait and rerun. If timed out before all
   phases, unmeasured/invalid rows are marked valid=0. Do not compare
   such rows as if they were complete.

5. VIO probes:
       0 lines_checked, 1 y_crc_errors, 2 c_crc_errors,
       3 crc_bad_lines, 4 framing_errors (32-bit; continuous run)
       5 status_flags (4-bit; ideal 0111)
       6 pass_mask (21-bit, only fully clean completed phase)
       7 phase_step, 8 scan_state, 9 selected_index
       10 valid_mask (21-bit, completed 250,000 checked lines, no
          simultaneous qualified alignments; may contain CRC errors)
       11 view_lines, 12 view_y_errors, 13 view_c_errors,
       14 view_crc_bad, 15 view_framing (32-bit phase table row)
       output 0 view_index (5-bit row selector; 0..20)
   If a mask bit is zero, the phase is either uncompleted/invalid
   or (for pass_mask only) contained at least one error.
   In RUN read the main counters twice over 30s to assess improvement.

Interpretation:
- Pronounced phase-dependent error rate => sampling timing likely
  plays a role. Narrow good window => need per-lane calibration/PCB
  improvement. Similar rates throughout => sampling phase alone is
  unlikely to solve the issue; check optical source and upstream
  CRC generation, compare known-good input, investigate error
  locations and receiver chain. Neither result proves exact root cause.
- Line CRC checks active video through EAV/LN, not HANC/physical BER.
  Good results at one temperature/voltage do not certify PVT timing.
- The V4 HDL/bitstream must be built and tested locally: Vivado is not
  available here. The Python CRC/alignment and phase-ranking reference
  tests passed; the HDL testbenches are included but not executed.
  The Tcl table-reading script was checked with mock commands only.
