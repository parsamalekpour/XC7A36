# As-drawn Y3 clock on non-clock-capable Bank 14 pins. Bench experiment only.
# FIRST correct missing DC bias and external termination (see README).
set_property PACKAGE_PIN N17 [get_ports sdi_clk_p]
set_property PACKAGE_PIN P18 [get_ports sdi_clk_n]
set_property IOSTANDARD LVDS_25 [get_ports {sdi_clk_p sdi_clk_n}]
create_clock -name sdi_ref -period 6.7340067 [get_ports sdi_clk_p]
# Non-dedicated input to BUFG: only use for bring-up, never blindly for production.
set_property CLOCK_DEDICATED_ROUTE FALSE [get_nets refclk_ibuf]
