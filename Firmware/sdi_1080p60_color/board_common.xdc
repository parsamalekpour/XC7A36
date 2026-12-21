# XC7A35.pdf pages 1, 2, 5, 15. FPGA xc7a35tcsg324-2.
# LMH0340 TX0
set_property PACKAGE_PIN V5 [get_ports {tx_p[0]}]
set_property PACKAGE_PIN V4 [get_ports {tx_n[0]}]
# LMH0340 TX1
set_property PACKAGE_PIN T5 [get_ports {tx_p[1]}]
set_property PACKAGE_PIN T4 [get_ports {tx_n[1]}]
# LMH0340 TX2
set_property PACKAGE_PIN U4 [get_ports {tx_p[2]}]
set_property PACKAGE_PIN U3 [get_ports {tx_n[2]}]
# LMH0340 TX3
set_property PACKAGE_PIN R3 [get_ports {tx_p[3]}]
set_property PACKAGE_PIN T3 [get_ports {tx_n[3]}]
# LMH0340 TX4
set_property PACKAGE_PIN U1 [get_ports {tx_p[4]}]
set_property PACKAGE_PIN V1 [get_ports {tx_n[4]}]
set_property PACKAGE_PIN U2 [get_ports tx_clk_p]
set_property PACKAGE_PIN V2 [get_ports tx_clk_n]
set_property IOSTANDARD LVDS_25 [get_ports {tx_p[*] tx_n[*] tx_clk_p tx_clk_n}]
set_property PACKAGE_PIN U7 [get_ports ser_reset_n]
set_property PACKAGE_PIN V6 [get_ports des_reset_n]
set_property PACKAGE_PIN U6 [get_ports ser_cs]
set_property PACKAGE_PIN T1 [get_ports des_cs]
set_property PACKAGE_PIN V7 [get_ports ser_lock_n]
set_property IOSTANDARD LVCMOS25 [get_ports {ser_reset_n des_reset_n ser_cs des_cs ser_lock_n}]
set_property PACKAGE_PIN L15 [get_ports user_led]
set_property IOSTANDARD LVCMOS33 [get_ports user_led]
# Serializer input clock is forwarded edge-aligned; check data-vs-clock skew
# against LMH0340 timing and actual PCB trace delays before signoff.
create_generated_clock -name tx_fwd -source [get_pins u_forward/CLK] -divide_by 1 [get_ports tx_clk_p]
# No fabricated external delays: derive output constraints using TI AN-1988,
# actual LMH0340 sampling delay, and measured/routed PCB skew. External timing
# is NOT signed off by this starter project.
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
