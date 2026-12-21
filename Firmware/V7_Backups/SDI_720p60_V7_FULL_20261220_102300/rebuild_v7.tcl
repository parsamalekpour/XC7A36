# Source in the restored working project. Defines commands only; no
# destructive reset or bitstream generation happens automatically.
proc v7_rebuild_impl {{jobs 4}} {
    set p [current_project -quiet]
    if {[llength $p]!=1 || [get_property PART $p] ne "xc7a35tcsg324-2" || [get_property TOP [get_filesets sources_1]] ne "sdi_rx_ddr_live_mmcm_v7_top"} {
        error "Open the restored V7 project first."
    }
    foreach ip [get_ips] {
        if {[get_property IS_LOCKED $ip]} {error "Locked IP $ip. Use the original Vivado release."}
    }
    catch {close_design}
    reset_run impl_1
    reset_run synth_1
    launch_runs synth_1 -jobs $jobs
    wait_on_run synth_1
    if {![string match -nocase *complete* [get_property STATUS [get_runs synth_1]]] || [get_property PROGRESS [get_runs synth_1]] ne "100%"} {error "Synthesis did not complete."}
    launch_runs impl_1 -jobs $jobs
    wait_on_run impl_1
    puts "Implementation status: [get_property STATUS [get_runs impl_1]]"
    if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} {error "Implementation did not complete."}
    open_run impl_1
    puts "Review all timing, bus skew, CDC and DRC reports before generating a new bitstream."
}
puts "To deliberately reset and rebuild the restored project, run: v7_rebuild_impl 4"
puts "Then run the local v7_backup_tools/check_timing.tcl and report_bus_skew."
