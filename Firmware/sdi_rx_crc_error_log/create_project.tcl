# Optional: set ::with_vio 0 before sourcing for LED-only build.
if {![info exists ::with_vio]} {set ::with_vio 1}
if {$::with_vio ni {0 1}} {error "with_vio must be 0 or 1"}
set root [file dirname [file normalize [info script]]]
create_project sdi_rx_crc_error_log [file join $root vivado_project] -part xc7a35tcsg324-2 -force
add_files [list [file join $root hd_align20.v] [file join $root crc18_split.v] [file join $root line_crc20.v] [file join $root rx_probe20.v] [file join $root phase_scan.v] [file join $root error_log.v] [file join $root sdi_rx_crc_top.v]]
add_files -fileset constrs_1 [file join $root board.xdc]
if {$::with_vio} {
    create_ip -name vio -vendor xilinx.com -library ip -module_name crc_vio
    set_property -dict [list CONFIG.C_NUM_PROBE_IN {19} CONFIG.C_NUM_PROBE_OUT {3} \
        CONFIG.C_PROBE_IN0_WIDTH {32} CONFIG.C_PROBE_IN1_WIDTH {32} CONFIG.C_PROBE_IN2_WIDTH {32} \
        CONFIG.C_PROBE_IN3_WIDTH {32} CONFIG.C_PROBE_IN4_WIDTH {32} CONFIG.C_PROBE_IN5_WIDTH {4} \
        CONFIG.C_PROBE_IN6_WIDTH {21} CONFIG.C_PROBE_IN7_WIDTH {8} CONFIG.C_PROBE_IN8_WIDTH {4} CONFIG.C_PROBE_IN9_WIDTH {5} \
        CONFIG.C_PROBE_IN10_WIDTH {21} CONFIG.C_PROBE_IN11_WIDTH {32} \
        CONFIG.C_PROBE_IN12_WIDTH {32} CONFIG.C_PROBE_IN13_WIDTH {32} CONFIG.C_PROBE_IN14_WIDTH {32} CONFIG.C_PROBE_IN15_WIDTH {32} \
        CONFIG.C_PROBE_IN16_WIDTH {128} CONFIG.C_PROBE_IN17_WIDTH {7} CONFIG.C_PROBE_IN18_WIDTH {1} \
        CONFIG.C_PROBE_OUT0_WIDTH {5} CONFIG.C_PROBE_OUT1_WIDTH {6} CONFIG.C_PROBE_OUT2_WIDTH {1}] [get_ips crc_vio]
    generate_target all [get_ips crc_vio]
}
set_property top sdi_rx_crc_top [current_fileset]
set_property generic "WITH_VIO=$::with_vio" [current_fileset]
add_files -fileset sim_1 [file join $root tb_line_crc20.sv]
add_files -fileset sim_1 [file join $root tb_phase_rate.sv]
add_files -fileset sim_1 [file join $root tb_error_log.sv]
set_property top tb_line_crc20 [get_filesets sim_1]
update_compile_order -fileset sources_1
