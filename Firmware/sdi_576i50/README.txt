XC7A35 / LMH0340 576i50 SD-SDI diagnostic pattern
================================================
This is a new, independent Vivado project for your existing board.
270 Mb/s SDI, 27 MHz TXCLK, 54 Mb/s per LVDS lane, 720x576 interlaced.
The LMH0341 stays in reset. No SMBus transactions are required for this test.

1. Extract the entire folder. In Vivado Tcl Console:
   source {D:/FPGA/sdi_576i50/create_project.tcl}
   If you physically moved the reference oscillator to N5/P5, first run:
   set ::clock_mode reworked
   Otherwise use: set ::clock_mode as_drawn
   Default: N17/P18, same as previous project. Keep the actual input clock
   circuit and pin constraints that worked on your board.
2. Run behavioral simulation of tb_sd_pattern (run all); simulates 40 ms.
3. Run synthesis, implementation, review all timing and DRC reports,
   generate bitstream, program FPGA by JTAG. Do not waive new DRC failures.
4. USER LED should blink only if the MMCM and LMH0340 report lock, about
   0.805 Hz (0.621 s ON, 0.621 s OFF). DONE LED should be ON.
5. Connect J2 to an SD-SDI-capable monitor (625/50 or 576i50).
   Expect eight vertical grayscale bars.

Clocking: existing 148.5 MHz input -> BUFG -> MMCME2_BASE with 6x feedback,
891 MHz VCO, /33 output -> BUFG -> 27 MHz data and forwarded clock.
Clocking on the non-clock-capable as-drawn pins is a bench workaround only.
This project preserves your previous corrected explicit TX pin assignments.
No external source-synchronous timing signoff has been performed.

SD raster: 1728 words/line, 625 lines/frame, 1440 active words/line,
active lines 23..310 and 336..623. EAV/SAV, F/V/H protection bits, legal
10-bit grayscale, continuous scrambling and NRZI. No optional EDH/ANC
packets; this is a basic bring-up raster, not certified broadcast output.

Limitations: Vivado synthesis, simulation and hardware testing have not
been run here. Verify the MMCM routing and timing reports. The testbench
is provided for Vivado Simulator. Lock does not prove valid video output.

Scrambler correction: the original HD project used history[3] with history[8].
For this shift direction the SDI reference circuit uses history[4] and
history[8] (five- and nine-bit delays). This SD project corrects that issue.
