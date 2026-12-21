# XC7A35.pdf pages 2, 5, 12, 14; FPGA xc7a35tcsg324-2.
# Bank 14 = 3.3 V. SFP_MOD is module-absent, SFP_LOS is loss-of-signal.
set_property PACKAGE_PIN V17 [get_ports sfp_mod_abs]
set_property PACKAGE_PIN P17 [get_ports sfp_los]
set_property PACKAGE_PIN T11 [get_ports sfp_tx_dis_ctrl]
set_property PACKAGE_PIN L15 [get_ports user_led]
set_property IOSTANDARD LVCMOS33 [get_ports {sfp_mod_abs sfp_los sfp_tx_dis_ctrl user_led}]
# Bank 34 = 2.5 V; U10 FXLA108 performs level translation.
set_property PACKAGE_PIN T6 [get_ports des_lock_n]
set_property PACKAGE_PIN V6 [get_ports des_reset_n]
set_property PACKAGE_PIN U7 [get_ports ser_reset_n]
set_property PACKAGE_PIN T1 [get_ports des_cs]
set_property PACKAGE_PIN U6 [get_ports ser_cs]
set_property IOSTANDARD LVCMOS25 [get_ports {des_lock_n des_reset_n ser_reset_n des_cs ser_cs}]
# Internal ring oscillator: 65 MHz typical, +/-50%. 10 ns conservatively
# covers the specified upper frequency bound for timing analysis.
create_clock -name status_clk -period 10.000 [get_pins u_startup/CFGMCLK]
set_false_path -from [get_ports {sfp_mod_abs sfp_los des_lock_n}]
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
