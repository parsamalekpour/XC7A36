# ONLY after rerouting Y3 to these unused Bank 34 MRCC pins.
# Use external 100 ohm termination, with DC coupling or correct external bias.
set_property PACKAGE_PIN N5 [get_ports sdi_clk_p]
set_property PACKAGE_PIN P5 [get_ports sdi_clk_n]
set_property IOSTANDARD LVDS_25 [get_ports {sdi_clk_p sdi_clk_n}]
create_clock -name sdi_ref -period 6.7340067 [get_ports sdi_clk_p]
