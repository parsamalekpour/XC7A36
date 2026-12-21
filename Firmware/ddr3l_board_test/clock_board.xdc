# Y3 uses the same as-drawn clock input as the working SDI TX project.
set_property PACKAGE_PIN N17 [get_ports y3_clk_p]
set_property PACKAGE_PIN P18 [get_ports y3_clk_n]
set_property IOSTANDARD LVDS_25 [get_ports {y3_clk_p y3_clk_n}]
# Only the inherited bench-only Y3 non-clock-capable path needs this.
# Y1 is on MRCC F4 and has NO dedicated-routing override.
set_property CLOCK_DEDICATED_ROUTE FALSE [get_nets y3_ibuf]
create_clock -name y3_in -period 6.7340067 [get_ports y3_clk_p]
set_clock_groups -asynchronous -group [get_clocks status_clk] -group [get_clocks y1_in] -group [get_clocks y3_in]
