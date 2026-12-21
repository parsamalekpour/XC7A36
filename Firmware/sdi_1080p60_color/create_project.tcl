# In Vivado Tcl Console: source /your/path/create_project.tcl
set root [file dirname [file normalize [info script]]]
if {![info exists ::clock_mode]} {set ::clock_mode as_drawn}
if {$::clock_mode ni {as_drawn reworked}} {error "Invalid clock_mode"}
create_project sdi_1080p60_color [file join $root vivado_project] -part xc7a35tcsg324-2 -force
add_files [list [file join $root sdi_3g_pattern_core.v] [file join $root sdi_scrambler20.v] [file join $root sdi_test_top.v]]
add_files -fileset constrs_1 [list [file join $root clock_$::clock_mode.xdc] [file join $root board_common.xdc]]
set_property top sdi_test_top [current_fileset]
add_files -fileset sim_1 [file join $root tb_3g_pattern.sv]
set_property top tb_3g_pattern [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
