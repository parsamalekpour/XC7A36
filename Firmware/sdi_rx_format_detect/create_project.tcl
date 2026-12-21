set root [file dirname [file normalize [info script]]]
if {![info exists ::rx_mode]} {set ::rx_mode auto}
if {$::rx_mode ni {auto hd}} {error "rx_mode must be auto or hd"}
set enable3g [expr {$::rx_mode eq "auto" ? 1 : 0}]
create_project sdi_rx_format_detect [file join $root vivado_project] -part xc7a35tcsg324-2 -force
add_files [list [file join $root trs_scan.v] [file join $root format_geometry.v] [file join $root rx_probe.v] [file join $root rate_meter.v] [file join $root status_monitor.v] [file join $root sdi_rx_format_top.v]]
add_files -fileset constrs_1 [list [file join $root board.xdc] [file join $root rx_timing_$::rx_mode.xdc]]
set_property top sdi_rx_format_top [current_fileset]
set_property generic "ENABLE_3G=$enable3g" [current_fileset]
add_files -fileset sim_1 [file join $root tb_format_geometry.sv]
set_property top tb_format_geometry [get_filesets sim_1]
update_compile_order -fileset sources_1
puts "Clock timing mode: $::rx_mode"
