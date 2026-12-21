# Previously tested RX status pins on XC7A35 schematic, also used in
# sdi_rx_lock_test. Both are INPUTS. No change to SDI LVDS or DDR pins.
set_property PACKAGE_PIN T6 [get_ports des_lock_n]
set_property IOSTANDARD LVCMOS25 [get_ports des_lock_n]
set_property PACKAGE_PIN P17 [get_ports sfp_los]
set_property IOSTANDARD LVCMOS33 [get_ports sfp_los]
# These two asynchronous status inputs ONLY feed first-stage synchronizers.
set_false_path -from [get_ports {des_lock_n sfp_los}]
