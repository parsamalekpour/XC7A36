# Test readout with fake Vivado Hardware Manager APIs. Do not source in
# Vivado; run with ordinary tclsh. No simulated HDL/hardware behavior.
set root [file dirname [file normalize [info script]]]
set ::mock_index 0
set ::pending_index 0
set ::captured {}
rename puts real_puts
proc puts {msg} {lappend ::captured $msg}
rename after real_after
proc after {args} {}
proc get_hw_vios {} {return mock_vio}
proc get_hw_probes {name args} {return $name}
proc set_property {prop val probe} {
    if {$prop eq "OUTPUT_VALUE"} {
        if {$probe ne "view_index"} {error "Wrong output probe"}
        scan $val %x ::pending_index
    }
}
proc commit_hw_vio {probe} {set ::mock_index $::pending_index}
proc refresh_hw_vio {args} {}
proc get_property {prop probe} {
    if {$prop ne "INPUT_VALUE" || $probe eq "view_index"} {error "Bad property"}
    switch -- $probe {
        scan_state {return 9}
        selected_index {return 09}
        valid_mask {return 1FFFFF}
        pass_mask {return 000E00}
        phase_step {return 090}
        view_lines {return 0003D090}
        view_y_errors - view_c_errors - view_crc_bad {return [format %X $::mock_index]}
        view_framing {return 00000000}
        lines_checked {return 000F4240}
        status_flags {return F}
        default {return 00000002}
    }
}
source [file join $root read_phase_table.tcl]
if {[lsearch -exact $::captured "20,320,1,250000,20,20,20,0,20"] < 0} {
    error "720p phase row 20 not printed correctly"
}
if {$::mock_index != 9} {error "read index did not restore"}
source [file join $root read_live_counters.tcl]
if {[lsearch -exact $::captured "lines_checked = 1000000 (0xF4240)"] < 0} {
    error "wrong live counter decoding"
}
if {[lsearch -exact $::captured "phase_step = 144 (0x90)"] < 0} {
    error "wrong phase-step decoding"
}
rename puts {}
rename real_puts puts
rename after {}
rename real_after after
puts "PASS: Tcl phase table (all 21 rows, 0..320), row-index restore and live counter decode."
