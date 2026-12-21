# Mock Vivado calls, not actual hardware.
set root [file dirname [file normalize [info script]]]
set ::mode clock
set ::counts {y1_edges 1F40 y3_edges 2E68 measurement_valid 1 clock_good 1}
proc get_hw_vios {} {
    if {$::mode eq "clock"} {return {mock_clock}}
    return {mock_status mock_data}
}
proc get_hw_probes {name args} {
    if {[dict exists $::counts $name]} {return $name}
    return {}
}
proc set_property {args} {}
proc refresh_hw_vio {args} {}
proc get_property {prop probe} {
    if {$prop eq "INPUT_VALUE"} {return [dict get $::counts $probe]}
    if {$prop eq "PACKAGE_PIN"} {return [dict get $::pins [lindex $probe 0]]}
    if {$prop eq "IOSTANDARD"} {return SSTL135}
    error "unknown property $prop"
}
proc get_ports {args} {return [list [lindex $args end]]}
source [file join $root read_clock.tcl]
# Mock get_hw_probes scopes correctly for RAM status and RAM data.
rename get_hw_probes {}
proc get_hw_probes {name args} {
    set v [lindex $args end]
    if {$v eq "mock_status" && $name ni {core_ref_locked ui_alive calib_ok ram_pass ram_fail}} {return {}}
    if {$v eq "mock_data" && $name in {core_ref_locked ui_alive calib_ok ram_pass ram_fail}} {return {}}
    if {[dict exists $::counts $name]} {return $name}
    return {}
}
set ::mode ram
set ::counts {core_ref_locked 1 ui_alive 1 calib_ok 1 ram_pass 1 ram_fail 0 test_state 5 passes 2 written_bursts 200000 checked_bursts 200000 bad_address 0 error_code 0 bad_expected 0000000000000000 bad_actual 0000000000000000}
source [file join $root read_ram_status.tcl]
# Read pin list from independently-generated CSV and compare with verifier.
set f [open [file join $root mig_pin_map.csv] r]
gets $f
set ::pins {y1_clk F4}
while {[gets $f line]>=0} {
    lassign [split $line ,] port pin net ball
    dict set ::pins $port $pin
}
close $f
source [file join $root check_memory_pinout.tcl]
dict set ::pins {ddr3_dq[0]} C5
if {![catch {source [file join $root check_memory_pinout.tcl]} err]} {error "failed to detect wrong pin"}
puts "PASS: clock and RAM VIO scripts, expected pinout, deliberate wrong-pin rejection."
