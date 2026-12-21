# Run in Vivado Tcl Console: source /path/to/create_project.tcl
# Default clock mode = as-drawn; inspect README before programming.
# Set ::clock_mode to reworked before sourcing if PCB has been modified.
set root [file dirname [file normalize [info script]]]
if {![info exists ::clock_mode]} {set ::clock_mode as_drawn}
if {$::clock_mode ni {as_drawn reworked}} {error "Invalid clock_mode"}
create_project sdi_720p60_v2 [file join $root vivado_project] -part xc7a35tcsg324-2 -force
add_files [list [file join $root sdi_hd_pattern_core.v] [file join $root sdi_test_top.v]]
add_files -fileset constrs_1 [list [file join $root clock_$::clock_mode.xdc] [file join $root board_common.xdc]]
set_property top sdi_test_top [current_fileset]
add_files -fileset sim_1 [file join $root tb_hd_pattern.sv]
set_property top tb_hd_pattern [get_filesets sim_1]
update_compile_order -fileset sources_1
