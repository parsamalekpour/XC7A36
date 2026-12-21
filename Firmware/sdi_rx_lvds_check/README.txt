SD/HD SDI receiver LVDS bring-up -- XC7A35T-2CSG324C-2
===================================================
Only receiver FPGA inputs. No SDI output generation or SMBus writes.
1. Start with a known SD-SDI 576i50 source if both optical modules support it;
   otherwise try HD-SDI 720p60. Disconnect coax and use optical RXIN1.
   Do not use 1080p60/3G-SDI for this build; its 297 MHz clock is not constrained.
2. Extract ZIP and source in Vivado Tcl Console:
   source D:/FPGA/sdi_rx_lvds_check/create_project.tcl
3. Generate Bitstream, review timing report (setup AND hold) and program.
4. After roughly 1-3 seconds:
   OFF       No recovered clock activity detected
   Fast blink RXCLK toggles; at least one of five data lanes lacks activity
   Slow blink All five data lanes toggle, but repeated valid SAV/EAV not found
   Solid ON   RXCLK and all five lanes active, repeated valid SAV and EAV detected
   The actual blink speed varies with the internal oscillator.
   Clock and data activity are necessary but not sufficient for valid SDI.
   Solid ON is strong evidence for SD/HD framing, not a complete bit-error,
   line-length, CRC, format or electrical signal-integrity certification.
   No LED state depends on the LOCK, LOS, or MOD_ABS pins.
5. Check pin 12 RX_MUX_SEL is HIGH for RXIN1; DVB_ASI pin 6 LOW; reset pin 30 HIGH
   after startup. Do not drive the GPIO1 output connected to pin 12 directly.
   If necessary repair SMBus level translator and program input selection.

Technical notes:
- RXCLK differential input is N2/N1; both are non-clock-capable. This requires
  a non-dedicated route to BUFG for this bench check. Capture timing may fail,
  even with good SDI input. Use 27 MHz first if possible. No timing waiver
  other than the scoped route exception; review critical path reports.
- IBUFDS external termination; 5 IDDR cells capture both edges.
- NRZI and x^9+x^4+1 descramble per raw bit; searches all 10 offsets and
  both possible within-five-lane bit orders, checks 10-bit XYZ protection
  and both SAV and EAV. SD and HD TRS patterns are accepted.
- Internal config clock provides the independent activity timeout. RXCLK
  frequency is not measured/calibrated here, only presence/activity.
- Constraints assume zero board skew, and 148.5 MHz input clock. Actual
  PCB delay, clock routing and 3G timing must be checked before production.
- No Vivado synthesis or hardware testing in this environment. A pure
  Verilog testbench and a Python reference test are included.
