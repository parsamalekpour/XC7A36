# Run in Vivado Tcl Console: source /path/to/create_project.tcl
set root [file dirname [file normalize [info script]]]
create_project sdi_rx_lock_test [file join $root vivado_project] -part xc7a35tcsg324-2 -force
add_files [list [file join $root rx_status.v] [file join $root sdi_rx_top.v]]
add_files -fileset constrs_1 [file join $root board.xdc]
set_property top sdi_rx_top [current_fileset]
add_files -fileset sim_1 [file join $root tb_rx_status.sv]
set_property top tb_rx_status [get_filesets sim_1]
update_compile_order -fileset sources_1
