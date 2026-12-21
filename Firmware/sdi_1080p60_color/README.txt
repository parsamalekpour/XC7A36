XC7A35 / LMH0340 1080p60 3G-SDI Level A color bars diagnostic generator
==========================================================
This is a new independent Vivado project. It reuses the board mapping
from your hardware-tested 720p60_v2 and 576i50 projects.

Target: xc7a35tcsg324-2 (XC7A35T-2CSG324C).
Video: integer 60 Hz (not 59.94 Hz), progressive 1920x1080,
10-bit narrow-range YCbCr 4:2:2, SDR BT.709, 3G-SDI Level A,
2.970 Gb/s serial output. Eight full-amplitude BT.709 color bars.

QUICK START
-----------
1. Extract the entire folder, e.g. D:/FPGA/sdi_1080p60_color.
2. Open Vivado and enter in Tcl Console:

   set ::clock_mode as_drawn
   source {D:/FPGA/sdi_1080p60_color/create_project.tcl}

   The default as_drawn uses the working Y3 pins N17/P18 on Bank 14.
   Use reworked ONLY after physical rerouting to N5/P5, not simply as a
   software alternative. Keep the known-good 720p60 bitstream.

3. Run Synthesis, Implementation and review DRC, clocking and timing
   reports BEFORE Generate Bitstream. Do not waive new DRCs. The
   inherited non-clock-capable-input routing override is for this board
   bring-up only. Check both MMCM output clocks and the OSERDES paths.
4. Program the FPGA by JTAG. Connect J2 to a monitor accepting
   1080p60 3G-SDI LEVEL A, using a short 75-ohm 3G-SDI cable.
5. Expect a stable picture of eight equal color bars: white, yellow, cyan,
   green, magenta, red, blue, black (left to right), and the lock-qualified USER LED blinking
   at about 1.11 Hz (approximately 0.45 s on/off). DONE LED should be on.

ARCHITECTURE
------------
Y3 (148.5 MHz) -> existing input / MMCM; VCO 891 MHz:
  MMCM CLKOUT0 /3 = 297 MHz     high-speed OSERDES clock
  MMCM CLKOUT1 /6 = 148.5 MHz   pixel-pair/CLKDIV clock
Both phase-aligned MMCM outputs are buffered by BUFGs as in UG471.

The fabric generates a 20-bit pair {Y,C} at 148.5 MHz and applies
two consecutive 10-bit SDI words to the continuous scrambler and NRZI
encoder, C first and least significant bit first. Parallel XOR masks
are algebraically equivalent to the successful SD/HD recurrence.
All five output lanes and the forwarded clock use identical 4:1 DDR
OSERDESE2 primitives. The high-speed fabric is limited to the I/O
serializers; video and CRC logic remain at 148.5 MHz.
For each encoded pair, the four chronological groups are:
  D1=bits 4:0, D2=9:5, D3=14:10, D4=19:15.
Clock D1..D4 = 1,0,1,0 -> 297 MHz forwarded, 594 Mb/s on each lane.
The LMH0340 serializes the 5-bit DDR bus to 2.970 Gb/s.
Clock and data remain edge aligned, as in TI AN-1988. No additional
90-degree phase shift is inserted. TXCLK starts before LMH reset release.
No SMBus/I2C writes are used. The LMH0341 is held in reset.

VIDEO FORMAT
------------
2200 sample-pair cycles/line, 1125 lines/frame, 2,475,000 pairs/frame.
EAV x=0..3, LN x=4..5, CRC x=6..7, HANC x=8..275, SAV x=276..279,
nominal active samples x=280..2199. Active lines 42..1121.
F=0 for all lines, V=0 only on active lines.
Luma and chroma line CRCs run from the previous nominal active interval
through EAV and LN1, excluding horizontal blanking, SAV and ANC.
ST 352 VPID 89 CB 80 01 on both virtual streams, line 10 HANC.
Active pixels contain 8 equal 240-pixel bars. The 10-bit Y/Cb/Cr
values are derived from ITU-R BT.709 full-amplitude R'G'B' using
studio-range quantization. Cb accompanies even pixels, Cr odd pixels.
Color bar edges align with even pixel boundaries. Blanking is unchanged.
No audio or additional ANC packets are included.
This is a diagnostic raster, not a certified broadcast implementation.

VERIFICATION
------------
The standalone C++ model passed 2,475,008 pair cycles (full frame and
next EAV/LN/CRC), including 2,073,600 active pixels, both VPID packets,
both CRCs, actual RTL color constants against BT.709 conversion,
chroma phase, and actual Verilog XOR-mask comparison with the proven
serial recurrence. This is a mathematical model, not HDL simulation.
For actual behavioral simulation of the fabric core, launch Vivado
simulation with tb_3g_pattern selected, then run all (~16.67 ms).
For timing closure review post-route timing; the project does not
claim verified input bias, external PCB skew, or full electrical
compliance. Vivado is not available in the creation environment, so
synthesis, implementation, OSERDESE2 primitive simulation and
on-hardware 3G-SDI have not been independently tested.

IF VIDEO IS MISSING
-------------------
* USER LED off, DONE on: check MMCM/LMH0340 lock and TXCLK/reset.
* USER LED blinking, monitor no picture: confirm monitor supports
  1080p60 Level A, try a short known-good 3G cable, inspect implementation
  timing/clock reports. PLL lock doesn't prove correct data at 594 Mb/s.
* If 720p60 still works, focus on 3G output timing/skew. LMH0340's
  SMBus register 0x30[7:5] adjusts sampling delay; correct the U16
  200k reference bias resistor circuit before trying SMBus adjustments.
* Even if 720p60 works, clock AC coupling/bias and non-dedicated input
  route have not been electrically characterized. No blind hardware
  changes are recommended.

References:
SMPTE ST 274 / ST 424 / ST 425-1 / ST 292-1 / ST 352 / ST 291-1;
TI LMH0340 datasheet and AN-1988; AMD/Xilinx UG471 and UG953.
https://pub.smpte.org/doc/st425-1/20110330-pub/st0425-1-2011.pdf
https://tech.ebu.ch/docs/tech/tech3375.pdf
https://www.ti.com/lit/an/snla122a/snla122a.pdf

BT.709 reference: https://www.itu.int/rec/R-REC-BT.709/en
