XC7A35 / LMH0340 720p60 HD-SDI bring-up (v2)
============================================
A separate Vivado project derived from the exact 576i50 project that
displayed a picture on your board. The 576i50 ZIP remains unchanged.

Target: xc7a35tcsg324-2 (XC7A35T-2CSG324C).
Video: 1280x720 progressive at integer 60 Hz (not 59.94 Hz), YCbCr 4:2:2,
10-bit samples, nominal 1.485 Gb/s HD-SDI. Eight vertical grayscale bars.

QUICK START
-----------
1. Extract the entire folder, e.g. D:/FPGA/sdi_720p60_v2.
2. Open Vivado and enter in Tcl Console:

   set ::clock_mode as_drawn
   source {D:/FPGA/sdi_720p60_v2/create_project.tcl}

   Use only as_drawn for the unmodified board (N17/P18). The alternate
   reworked clock XDC is ONLY for a physically rerouted clock to N5/P5.
3. Run Synthesis, Implementation, review DRC and timing reports
   (especially the 148.5 MHz domain), and Generate Bitstream.
   Do not waive new DRC failures. The same non-clock-capable-input
   routing override is inherited from the working SD project.
4. Open Hardware Manager and program the FPGA over JTAG with the new
   vivado_project/.../sdi_test_top.bit file.
5. Connect J2 to an HD-SDI-capable monitor using a short 75-ohm SDI cable.
   Expected monitor format: 720p60. Expected picture: eight gray bars,
   darkest on left, white on right. USER LED should blink approximately
   1.11 Hz (about 0.45 s ON / 0.45 s OFF) only while both the MMCM and
   LMH0340 PLL are locked; DONE should be on.

HARDWARE / CLOCKING
-------------------
The successful SD board pin mapping is used unchanged, including all
five LVDS TX data lanes, TXCLK and serializer LOCK. No I2C/SMBus writes
or deserializer input are required. The LMH0341 is held in reset.
148.5 MHz Y3 -> same FPGA input and MMCM, x6 /6 -> 148.5 MHz word clock.
Each TXCLK sends one 10-bit word over 5 DDR lanes (297 Mb/s per lane).
The pixel/sample-pair rate is 74.25 MHz, NOT the serializer TXCLK rate.
Clock/data are edge aligned as in the SD project and TI AN-1988.
C36/C38 and the existing clock bias/termination arrangement should be
reviewed for electrical margins; the as-drawn clock route is a bench
workaround, not a production-ready solution. Do not short the coupling
capacitors blindly. Correct the missing U16 200k reference bias resistor
and check power rails if VREF2 was directly tied to 3.3 V.

VIDEO GENERATION
----------------
3300 interleaved 10-bit words per line; 750 lines; 2,475,000 words/frame.
EAV x=0..7, LN x=8..11, CRC x=12..15, blanking x=16..731,
SAV x=732..739, nominal active samples x=740..3299.
F=0, V=0 for lines 26..745; all other lines use V=1 and black.
CRC uses the preceding nominal active sample interval through the current
EAV and LN1, independently for C and Y. CRC state is seeded at reset with
black line 750 samples so startup CRC has a consistent previous interval.
The VPID ANC packet (84 4B 00 01) sits on Y-channel line 10 immediately
following the YCRC1 word. No audio or other ANC is included.
The working SD scrambler recurrence (history[4], history[8]) and NRZI
are retained; an extra register separates raster generation from encoding.
DDR bits 0..4 on rising edge and bits 5..9 on falling edge, as before.

VERIFICATION
------------
The standalone C++ arithmetic model was compiled and run successfully
over 2,475,016 words (one frame plus next EAV/LN/CRC). It checks CRC with
two equivalent polynomial orientations, raster size, TRS, VPID parity/
checksum, and scrambler/descrambler round-trip plus lane ordering model.
This is NOT RTL simulation or a substitute for Vivado timing results.
For HDL verification select tb_hd_pattern and run behavioral simulation:
  launch_simulation
  run all
The testbench spans a full frame and the next EAV/CRC (~16.67 ms).
Vivado synthesis, RTL simulation, timing closure and physical HD-SDI
operation have not been verified here. External timing is NOT signed
off: PCB delays and clock/data skew must be checked for deployment.

IF THE MONITOR DOES NOT SHOW VIDEO
---------------------------------
1. DONE off: bitstream/configuration issue.
2. DONE on but USER LED off: MMCM or LMH0340 PLL not locked; investigate
   TX clock/reset and power first.
3. USER LED blinking but monitor no signal: PLL is locked, but that
   doesn't prove correct 1.485 Gb/s data. Check monitor supports integer
   720p60, cable, Vivado timing and clock/data skew before changing HDL.
   Fix the I2C translator if serializer phase adjustment is required.
4. Reprogram the known-good 576i50 bitstream to verify the hardware again.

References used:
SMPTE ST 296 (720p raster), ST 292-1 (HD SDI transport and CRC),
ST 352 (VPID), ST 291-1 (ANC), TI LMH0340 datasheet and AN-1988.
https://pub.smpte.org/doc/st296/20120418-pub/st0296-2012.pdf
https://pub.smpte.org/pub/st292-1/st292-1-2018.pdf
https://pub.smpte.org/pub/st352/st0352-2013.pdf
https://www.ti.com/lit/an/snla122a/snla122a.pdf
