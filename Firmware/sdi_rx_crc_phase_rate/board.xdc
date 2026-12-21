# XC7A35 schematic p1, p5, p12; RX = LVDS1, 2.5V Bank 34.
set_property PACKAGE_PIN M3 [get_ports {rx_p[0]}]
set_property PACKAGE_PIN M2 [get_ports {rx_n[0]}]
set_property PACKAGE_PIN L6 [get_ports {rx_p[1]}]
set_property PACKAGE_PIN L5 [get_ports {rx_n[1]}]
set_property PACKAGE_PIN L1 [get_ports {rx_p[2]}]
set_property PACKAGE_PIN M1 [get_ports {rx_n[2]}]
set_property PACKAGE_PIN K3 [get_ports {rx_p[3]}]
set_property PACKAGE_PIN L3 [get_ports {rx_n[3]}]
set_property PACKAGE_PIN K5 [get_ports {rx_p[4]}]
set_property PACKAGE_PIN L4 [get_ports {rx_n[4]}]
set_property PACKAGE_PIN N2 [get_ports rx_clk_p]
set_property PACKAGE_PIN N1 [get_ports rx_clk_n]
set_property IOSTANDARD LVDS_25 [get_ports {rx_p[*] rx_n[*] rx_clk_p rx_clk_n}]
# External 100-ohm termination installed on board per schematic.
# RXCLK on N2/N1 is not an SRCC or MRCC pair. For bench testing only,
# allow a fabric route to the MMCM; review input setup AND hold timing.
set_property CLOCK_DEDICATED_ROUTE FALSE [get_nets rxclk_ibuf]
# This project targets 3G Level A 1080p59.94/60, recovered clock 297 MHz.
create_clock -name rxclk -period 3.367003 [get_ports rx_clk_p]
# Source-synchronous DDR delay model at the LMH0341 pins, 650ps minimum
# before/after clock transitions. Assume zero PCB skew here; replace
# with actual PCB propagation/skew for timing sign-off.
set_input_delay -clock rxclk -max 1.0335 [get_ports {rx_p[*] rx_n[*]}]
set_input_delay -clock rxclk -min 0.650 [get_ports {rx_p[*] rx_n[*]}]
set_input_delay -clock rxclk -clock_fall -max 1.0335 -add_delay [get_ports {rx_p[*] rx_n[*]}]
set_input_delay -clock rxclk -clock_fall -min 0.650 -add_delay [get_ports {rx_p[*] rx_n[*]}]
set_property PACKAGE_PIN V6 [get_ports des_reset_n]
set_property PACKAGE_PIN U7 [get_ports ser_reset_n]
set_property PACKAGE_PIN T1 [get_ports des_cs]
set_property PACKAGE_PIN U6 [get_ports ser_cs]
set_property IOSTANDARD LVCMOS25 [get_ports {des_reset_n ser_reset_n des_cs ser_cs}]
set_property PACKAGE_PIN T11 [get_ports sfp_tx_dis_ctrl]
set_property PACKAGE_PIN L15 [get_ports user_led]
set_property IOSTANDARD LVCMOS33 [get_ports {sfp_tx_dis_ctrl user_led}]
create_clock -name status_clk -period 10.000 [get_pins u_startup/CFGMCLK]
set_clock_groups -asynchronous -group [get_clocks status_clk] -group [get_clocks -include_generated_clocks rxclk]
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
