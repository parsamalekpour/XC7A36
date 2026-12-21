# Stage 2 only: run after confirming Y1 is electrically in-spec.
# GUI configuration of the MIG IP is intentionally required.
if {![info exists ::full_memory]} {set ::full_memory 0}
if {$::full_memory ni {0 1}} {error "full_memory must be 0 or 1"}
set root [file dirname [file normalize [info script]]]
create_project ddr3l_ram_test [file join $root memory_project] -part xc7a35tcsg324-2 -force
add_files [list [file join $root ddr_ram_top.v] [file join $root ram_test_engine.v]]
add_files -fileset constrs_1 [list [file join $root common_board.xdc] [file join $root memory_board.xdc]]
create_ip -name vio -vendor xilinx.com -library ip -module_name ram_status_vio
set_property -dict [list CONFIG.C_NUM_PROBE_IN {5} CONFIG.C_NUM_PROBE_OUT {0} CONFIG.C_PROBE_IN0_WIDTH {1} CONFIG.C_PROBE_IN1_WIDTH {1} CONFIG.C_PROBE_IN2_WIDTH {1} CONFIG.C_PROBE_IN3_WIDTH {1} CONFIG.C_PROBE_IN4_WIDTH {1}] [get_ips ram_status_vio]
generate_target all [get_ips ram_status_vio]
create_ip -name vio -vendor xilinx.com -library ip -module_name ram_data_vio
set_property -dict [list CONFIG.C_NUM_PROBE_IN {8} CONFIG.C_NUM_PROBE_OUT {0} \
    CONFIG.C_PROBE_IN0_WIDTH {3} CONFIG.C_PROBE_IN1_WIDTH {2} \
    CONFIG.C_PROBE_IN2_WIDTH {27} CONFIG.C_PROBE_IN3_WIDTH {27} \
    CONFIG.C_PROBE_IN4_WIDTH {29} CONFIG.C_PROBE_IN5_WIDTH {64} \
    CONFIG.C_PROBE_IN6_WIDTH {64} CONFIG.C_PROBE_IN7_WIDTH {2}] [get_ips ram_data_vio]
generate_target all [get_ips ram_data_vio]
create_ip -name mig_7series -vendor xilinx.com -library ip -module_name mig_7series_0
set_property top ddr_ram_top [current_fileset]
set_property generic "BURST_BITS=[expr {$::full_memory?26:21}]" [current_fileset]
# Validate actual post-route pin choices before letting Vivado write a bitstream.
set_property STEPS.WRITE_BITSTREAM.TCL.PRE [file join $root check_memory_pinout.tcl] [get_runs impl_1]
add_files -fileset sim_1 [file join $root tb_ram_test_engine.sv]
set_property top tb_ram_test_engine [get_filesets sim_1]
update_compile_order -fileset sources_1
puts "STOP: customize mig_7series_0 in IP Sources using MIG_SETUP.txt and mig_pin_map.csv."
puts "Generate IP only after fixed pinout validation. Do not generate bitstream yet."
