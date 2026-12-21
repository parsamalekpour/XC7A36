# Reuse original playback source and IPs. Remove only new RX-specific XDC.
set root [file dirname [file normalize [info script]]]
set f [get_files -quiet [file join $root rx_capture.xdc]]
if {[llength $f]} {remove_files $f}
set_property top sdi_ddr_top [get_filesets sources_1]
set oldtop [get_files -quiet *sdi_ddr_top.v]
if {[llength $oldtop]!=1} {error "Find original playback folder and restore its pre-bitstream hook manually."}
set_property STEPS.WRITE_BITSTREAM.TCL.PRE [file join [file dirname [lindex $oldtop 0]] check_all_pinout.tcl] [get_runs impl_1]
update_compile_order -fileset sources_1
puts "Original playback top restored. Reset and rebuild, or program backed-up .bit/.ltx."
