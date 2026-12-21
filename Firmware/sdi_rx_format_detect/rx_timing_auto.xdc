# Worst-case clock rate for detecting SD, HD and 3G Level A.
# Non-clock-capable routing can cause substantial setup/hold violations.
create_clock -name rxclk -period 3.367003 [get_ports rx_clk_p]
# LMH0341 datasheet: 650ps minimum valid window on either side of DDR edge.
# Initial, zero PCB skew model only. Replace with actual skew for signoff.
set_input_delay -clock rxclk -max 1.0335 [get_ports {rx_p[*] rx_n[*]}]
set_input_delay -clock rxclk -min 0.650 [get_ports {rx_p[*] rx_n[*]}]
set_input_delay -clock rxclk -clock_fall -max 1.0335 -add_delay [get_ports {rx_p[*] rx_n[*]}]
set_input_delay -clock rxclk -clock_fall -min 0.650 -add_delay [get_ports {rx_p[*] rx_n[*]}]
set_clock_groups -asynchronous -group [get_clocks status_clk] -group [get_clocks rxclk] -group [get_clocks refclk]
