SDI optical receiver bring-up, XC7A35T-2CSG324C
================================================
Receiver-only project, no test pattern or transmitter LVDS outputs.

1. Unzip. In Vivado Tcl Console: source D:/FPGA/sdi_rx_lock_test/create_project.tcl
2. Generate Bitstream, open Hardware Manager and program the FPGA via JTAG.
3. Disconnect the coaxial SDI input (RXIN0). Insert an optical SDI-capable SFP.
4. Observe USER LED without fiber, then connect a known valid optical SDI source.
   Prefer 720p60 (1.485 Gb/s) if optical modules support HD-SDI, otherwise use
   the rate specifically supported by the optical TX and RX modules.

After roughly 1-3 s of initialization:
  Fast blink: SFP MOD_ABS high: no module detected.
  OFF: module present, RX_LOS high: optical input absent or below threshold.
  Slow blink: module present, RX_LOS low, LMH0341 LOCK high: light detected,
              but receiver CDR not locked.
  Solid ON: module present, RX_LOS low, LMH0341 LOCK low: CDR reports lock.
  Blink rates vary because the FPGA internal configuration clock is uncalibrated.
  Lock alone is not proof of valid SDI; coax must be disconnected for this test.

Important board detail: schematic p12 wires LMH0341 GPIO1 (pin 4) to
RX_MUX_SEL (pin 12). RXIN1 is optical; RX_MUX_SEL must be high (3.3 V logic).
Check the voltage safely with a multimeter if light is detected but no lock.
GPIO1 defaults to a power-on-reset output; do not assume the mux selects RXIN1.
Do not jumper 3.3 V onto a GPIO output. If low, repair the SMBus translator and
configure the mux override via register 0x22 bit 4 and register 0x21 bit 4
(read/modify/write to preserve other bits), or isolate GPIO1 and add a pull-up
on the selector input as a hardware rework. No SMBus transactions are in this build.
DVB_ASI pin 6 should be low (SB2 open per schematic). DES RESET pin 30 must be
high after startup. DES CS and SER CS are held low (SMBus inactive).

SFP_TX_DIS signal controls an inverting transistor Q4; FPGA drives 0 to disable
optical transmission with SB4 open. SB4 bridged overrides this; remove bridge
if you need laser disabled. SFP RS0/RS1 are left at board straps; check the
module's rate-select requirements. Never look into an energized fiber.

The project uses STARTUPE2/CFGMCLK for LED timing so it does not rely on the
148.5 MHz oscillator, LVDS RXCLK, or SMBus. Pins are from the supplied PDF.
Next step: measure recovered RXCLK using a calibrated FPGA reference clock;
then deserialize and test SDI timing-reference words. No data capture yet.

Validation: source/XDC reviewed against schematic; pure RTL testbench included
for Vivado behavioral simulation. Vivado is not available in this environment;
no synthesis, implementation, bitstream or hardware testing was performed.
