# XC7A35 schematic, board control pins inherited from known SDI tests.
set_property PACKAGE_PIN U7 [get_ports ser_reset_n]
set_property PACKAGE_PIN V6 [get_ports des_reset_n]
set_property PACKAGE_PIN U6 [get_ports ser_cs]
set_property PACKAGE_PIN T1 [get_ports des_cs]
set_property IOSTANDARD LVCMOS25 [get_ports {ser_reset_n des_reset_n ser_cs des_cs}]
set_property PACKAGE_PIN T11 [get_ports sfp_tx_dis_ctrl]
set_property PACKAGE_PIN L15 [get_ports user_led]
set_property IOSTANDARD LVCMOS33 [get_ports {sfp_tx_dis_ctrl user_led}]
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
# In particular, leave unused Bank35 pins high-impedance. DDR3 RESET
# is pulled low by the PCB's R18 during the clock-only test.
set_property BITSTREAM.CONFIG.UNUSEDPIN PULLNONE [current_design]
create_clock -name status_clk -period 10.000 [get_pins u_startup/CFGMCLK]
set_property PACKAGE_PIN F4 [get_ports y1_clk]
set_property IOSTANDARD SSTL135 [get_ports y1_clk]
create_clock -name y1_in -period 10.000 [get_ports y1_clk]
