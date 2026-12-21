# Optional: set ::with_vio 0 before sourcing for LED-only build.
if {![info exists ::with_vio]} {set ::with_vio 1}
if {$::with_vio ni {0 1}} {error "with_vio must be 0 or 1"}
if {![info exists ::phase_deg]} {set ::phase_deg 0}
if {![string is integer -strict $::phase_deg] || $::phase_deg < -360 || $::phase_deg > 360 || $::phase_deg % 15 != 0} {error "phase_deg must be a multiple of 15 in -360..360"}
set root [file dirname [file normalize [info script]]]
create_project sdi_rx_crc_v2 [file join $root vivado_project] -part xc7a35tcsg324-2 -force
add_files [list [file join $root hd_align20.v] [file join $root crc18_split.v] [file join $root line_crc20.v] [file join $root rx_probe20.v] [file join $root status_monitor.v] [file join $root sdi_rx_crc_top.v]]
add_files -fileset constrs_1 [file join $root board.xdc]
if {$::with_vio} {
    create_ip -name vio -vendor xilinx.com -library ip -module_name crc_vio
    set_property -dict [list CONFIG.C_NUM_PROBE_IN {6} CONFIG.C_NUM_PROBE_OUT {0} \
        CONFIG.C_PROBE_IN0_WIDTH {32} CONFIG.C_PROBE_IN1_WIDTH {32} CONFIG.C_PROBE_IN2_WIDTH {32} \
        CONFIG.C_PROBE_IN3_WIDTH {32} CONFIG.C_PROBE_IN4_WIDTH {32} CONFIG.C_PROBE_IN5_WIDTH {4}] [get_ips crc_vio]
    generate_target all [get_ips crc_vio]
}
set_property top sdi_rx_crc_top [current_fileset]
set_property generic "WITH_VIO=$::with_vio PHASE_DEG=$::phase_deg" [current_fileset]
add_files -fileset sim_1 [file join $root tb_line_crc20.sv]
set_property top tb_line_crc20 [get_filesets sim_1]
update_compile_order -fileset sources_1
