set root [file dirname [file normalize [info script]]]
create_project sdi_rx_lvds_check [file join $root vivado_project] -part xc7a35tcsg324-2 -force
add_files [list [file join $root trs_scan.v] [file join $root rx_probe.v] [file join $root status_monitor.v] [file join $root sdi_rx_lvds_top.v]]
add_files -fileset constrs_1 [file join $root board.xdc]
set_property top sdi_rx_lvds_top [current_fileset]
add_files -fileset sim_1 [file join $root tb_trs_scan.sv]
set_property top tb_trs_scan [get_filesets sim_1]
update_compile_order -fileset sources_1
