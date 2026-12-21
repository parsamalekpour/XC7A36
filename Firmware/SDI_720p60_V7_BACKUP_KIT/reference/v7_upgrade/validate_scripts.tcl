# Tclsh mock; does not exercise actual Vivado/JTAG.
set package [file dirname [file normalize [info script]]]
set sandbox [file join [file dirname $package] v7_test_[pid]]
file mkdir $sandbox
foreach p [glob -directory $package *] {file copy $p $sandbox}
set ::test_files [list [file join $sandbox reference v6_top.txt] [file join $sandbox reference v6_scanner.txt]]
file copy [lindex $::test_files 0] [file join $sandbox sdi_rx_ddr_live_mmcm_top.v]
file copy [lindex $::test_files 1] [file join $sandbox phase_scan.v]
set ::test_files {}
foreach n {sdi_rx_ddr_live_mmcm_top.v phase_scan.v rx_link_guard_v6.v rx_mmcm_diag.v rx_direct_meter.v ddr_live_capture.v ddr_live_player.v live_frame_slots.v} {lappend ::test_files [file join $sandbox $n]}
set ::mock_top sdi_rx_ddr_live_mmcm_top
set ::mock_generics {MIG_RESET_ACTIVE_LOW=1 RX_DIRECT_METER=0}
set ::vals {scan_state 9 selected_index 2 phase_step 32 valid_mask 31 pass_mask 31 lines_checked 100 y_crc_errors 0 c_crc_errors 0 crc_bad_lines 0 framing_errors 0 status_flags 7 qualified_status 1 rx_cdr_locked 1 rx_light_present 1 rx_qualified_lock 1 rx_phys_reset 0 rx_qualified_drops 0 rx_ps_requests 32 rx_ps_completions 32 owner_error 0 live_switches 10 ui_alive 1 calib_ok 1 ram_fail 0 serializer_lock 1 tx_fail 0 run_interrupted 0}
set ::bad 0
set ::groups {u_rx_scan_vio {scan_state selected_index phase_step valid_mask pass_mask lines_checked y_crc_errors c_crc_errors crc_bad_lines framing_errors status_flags qualified_status} u_rx_mmcm_vio {rx_cdr_locked rx_light_present rx_qualified_lock rx_phys_reset rx_qualified_drops rx_ps_requests rx_ps_completions} u_live_vio {owner_error live_switches} u_status_vio {ui_alive calib_ok ram_fail serializer_lock tx_fail run_interrupted}}
proc get_hw_vios {} {return [dict keys $::groups]}
proc get_hw_probes {args} {return [dict get $::groups [lindex $args end]]}
proc list_property {p} {return {NAME INPUT_VALUE}}
proc get_property {n p} {
    switch -- $n {
        NAME {return $p}
        INPUT_VALUE {return [format %X [dict get $::vals $p]]}
        PART {return xc7a35tcsg324-2}
        TOP {return $::mock_top}
        GENERIC {return $::mock_generics}
        IS_LOCKED {return 0}
        default {error "unknown property $n"}
    }
}
proc set_property {n val obj} {
    switch -- $n {
        INPUT_VALUE_RADIX {return}
        TOP {set ::mock_top $val}
        GENERIC {set ::mock_generics $val}
        default {error "unknown set $n"}
    }
}
proc refresh_hw_vio {v} {
    if {$v eq "u_rx_scan_vio"} {dict incr ::vals lines_checked 45000;if {$::bad} {dict incr ::vals crc_bad_lines}}
    if {$v eq "u_live_vio"} {dict incr ::vals live_switches 30}
}
rename after real_after
proc after {args} {return}
proc current_project {args} {return mock_project}
proc get_filesets {args} {return sources_1}
proc get_ips {args} {return [lindex $args end]}
proc get_files {args} {
    if {[lsearch -exact $args -of_objects]>=0} {return $::test_files}
    set p [lindex $args end]
    if {$p in $::test_files} {return $p}
    return {}
}
proc add_files {args} {lappend ::test_files [lindex $args end]}
proc update_compile_order {args} {return}
proc assert {cond msg} {if {![uplevel 1 [list expr $cond]]} {error $msg}}
set code [catch {
    source [file join $sandbox export_v6_phase.tcl]
    set cal [file join $sandbox v6_phase_calibration.txt]
    assert {[file isfile $cal]} "No export"
    set f [open $cal r];set first [read $f];close $f
    assert {[string first {selected_index=2} $first]>=0} "Wrong seed"
    set ::bad 1
    assert {[catch {v7_export_phase $cal 3 100}]} "Error count accepted"
    set f [open $cal r];set afterbad [read $f];close $f
    assert {$first eq $afterbad} "Failed export overwrote previous seed"
    set ::bad 0
    source [file join $sandbox install_saved_phase.tcl]
    assert {$::mock_top eq "sdi_rx_ddr_live_mmcm_v7_top" && "BOOT_PHASE_INDEX=2" in $::mock_generics} "Install wrong"
    assert {"MIG_RESET_ACTIVE_LOW=1" in $::mock_generics && "RX_DIRECT_METER=0" in $::mock_generics} "Lost V6 generics"
    source [file join $sandbox revert_to_v6.tcl]
    assert {$::mock_top eq "sdi_rx_ddr_live_mmcm_top" && "BOOT_PHASE_INDEX=2" ni $::mock_generics} "Rollback wrong"
    set f [open $cal w];puts $f [string map {phase_step=32 phase_step=33} $first];close $f
    assert {[catch {source [file join $sandbox install_saved_phase.tcl]}]} "Bad data accepted"
    assert {$::mock_top eq "sdi_rx_ddr_live_mmcm_top"} "Invalid seed modified project"
    puts "PASS: Tcl export, changing error rejection, preserved seed, install, generics, rollback, bad seed rejection."
} detail opts]
file delete -force $sandbox
if {$code} {return -options $opts $detail}
