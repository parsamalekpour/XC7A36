SDI RX automatic format detection -- XC7A35T-2CSG324C-2
====================================================
Receiver only. No SDI output generation, no SMBus or hardware changes.
Uses the same five LVDS RX inputs and DDR capture as the earlier successful
LVDS checker. Adds SDI timing transport classification and recovered-clock
rate classification using the board's previously working Y3 148.5 MHz clock.
Y3 remains the as-drawn N17/P18 input, with the same electrical setup and
constraints; its AC-coupling/bias and non-CC routing have not been characterized.

1. Extract and source in Vivado Tcl Console:
       set ::rx_mode auto
       source D:/FPGA/sdi_rx_format_detect/create_project.tcl
   auto targets 297 MHz RXCLK (SD/HD/3G Level A geometry).
2. Synthesize, implement, and check setup/hold timing including RX DDR paths.
   If 297 MHz timing fails, the PCB's RXCLK is on non-clock-capable N2/N1;
   do not consider any 3G decode reliable. For SD/HD, use:
       set ::rx_mode hd
       source D:/FPGA/sdi_rx_format_detect/create_project.tcl
   This uses the earlier 148.5 MHz timing target. 3G geometry is disabled.
   A 3G clock indication in hd mode is tentative (297 MHz counter path
   not signed off). Both modes leave serializer inactive.
3. Connect known optical source, disconnect coaxial source, and program.
   Wait 3 seconds. Count repeated short blinks separated by a long pause.
   A full burst of 15 pulses takes several seconds.
   1  = 576i50 (625 lines, SD-SDI)
   2  = 480i59.94 (525 lines, SD-SDI)
   3  = 720p50
   4  = 720p59.94/60
   5  = 1080i50 (or PsF25 transport)
   6  = 1080i59.94/60 (or PsF29.97/30 transport)
   7  = 1080p23.98/24
   8  = 1080p25 (HD-SDI)
   9  = 1080p29.97/30 (HD-SDI)
   10 = 1080p50 (3G-SDI Level A, auto mode only, subject to timing)
   11 = 1080p59.94/60 (3G-SDI Level A, auto mode only, subject to timing)
   12 = 720p23.98/24
   13 = 720p25
   14 = 720p29.97/30
   15 = 1080i47.95/48 or PsF23.98/24
   OFF: RXCLK not detected
   Continuous rapid blink: RXCLK detected but no validated format (or Y3
        reference clock missing/incorrect). Not a format code.
   Solid ON: 3G clock rate detected but supported Level A format not
        validated; in hd mode this is a tentative 3G rate indication.
   Disconnect/reconnect fiber to verify status changes.
   Timing-only transport identification cannot distinguish matching
   interlaced and PsF formats, nor integer/fractional pairs such as
   59.94 and 60. VPID decoding would add picture-format identification.
   3G Level B, 2K, and other nonstandard formats are not identified here.

Implementation details:
- NRZI and x^9+x^4+1 descramble; search all ten bit phases and both lane orders.
- SD and HD TRS patterns plus XYZ parity, F/V and H bits.
- Count 10-bit words EAV-to-EAV and SAV-to-EAV (active plus TRS),
  then EAVs across F or V frame boundaries; require stable line geometry.
- Y3 reference measures RXCLK/16 transitions in 1 ms; SD/HD/3G bands.
- LED driven by internal config oscillator; no reliance on RXCLK for timeout.
- One-hot frame activity toggles independently synchronized; no multibit
  asynchronous count used for format selection.
- Scoped CLOCK_DEDICATED_ROUTE FALSE on N2/N1 and N17/P18. Both are
  non-clock-capable. This is bench testing only. PCB skew assumed zero
  in starter input timing model; capture timing remains unverified.
- Python reference model passes. A 720p60 geometry RTL testbench is included
  but Vivado/HDL simulation and synthesis were not run here. Hardware
  testing remains necessary. This does not certify stream CRC or BER.

Sources: TI SNLA232 SDI Video Bit Rate Calculation; TI LMH0341 SNLS272;
AMD PG205/PG290 transport format detection and video resolution tables.
