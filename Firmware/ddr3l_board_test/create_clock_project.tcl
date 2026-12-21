set root [file dirname [file normalize [info script]]]
create_project ddr3l_clock_test [file join $root clock_project] -part xc7a35tcsg324-2 -force
add_files [list [file join $root ddr_clock_top.v] [file join $root clock_measure.v]]
add_files -fileset constrs_1 [list [file join $root common_board.xdc] [file join $root clock_board.xdc]]
create_ip -name vio -vendor xilinx.com -library ip -module_name clock_vio
set_property -dict [list CONFIG.C_NUM_PROBE_IN {4} CONFIG.C_NUM_PROBE_OUT {0} \
    CONFIG.C_PROBE_IN0_WIDTH {24} CONFIG.C_PROBE_IN1_WIDTH {24} \
    CONFIG.C_PROBE_IN2_WIDTH {1} CONFIG.C_PROBE_IN3_WIDTH {1}] [get_ips clock_vio]
generate_target all [get_ips clock_vio]
set_property top ddr_clock_top [current_fileset]
update_compile_order -fileset sources_1
puts "Clock-only project ready. Review timing before programming."
