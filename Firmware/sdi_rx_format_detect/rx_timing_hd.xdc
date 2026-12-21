# Alternative timing target for SD/HD only (matches previous receiver demo).
# Does NOT verify 3G sampling or a 297 MHz counter path.
create_clock -name rxclk -period 6.7340067 [get_ports rx_clk_p]
set_input_delay -clock rxclk -max 2.717 [get_ports {rx_p[*] rx_n[*]}]
set_input_delay -clock rxclk -min 0.650 [get_ports {rx_p[*] rx_n[*]}]
set_input_delay -clock rxclk -clock_fall -max 2.717 -add_delay [get_ports {rx_p[*] rx_n[*]}]
set_input_delay -clock rxclk -clock_fall -min 0.650 -add_delay [get_ports {rx_p[*] rx_n[*]}]
set_clock_groups -asynchronous -group [get_clocks status_clk] -group [get_clocks rxclk] -group [get_clocks refclk]
