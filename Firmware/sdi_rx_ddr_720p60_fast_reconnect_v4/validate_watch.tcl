# Mock the VIO read-only interface and run one short report.
set root [file dirname [file normalize [info script]]]
set fd [open [file join $root watch_reconnect.tcl] r]
set s [read $fd];close $fd
# Keep definitions but remove the final 12-second autostart.
set s [string range $s 0 [expr {[string last "
fr_watch" $s]-1}]]
eval $s
set status {ui_alive tx_alive serializer_lock run_interrupted}
set rx {scan_state selected_index phase_step pass_mask qualified_status}
set capture {capture_verified}
set live {play_bank live_switches repeat_frames}
set tx {played_frames tx_underruns}
array set vals {ui_alive 1 tx_alive 1 serializer_lock 1 run_interrupted 0 scan_state 9 selected_index 2 phase_step 20 pass_mask 4 qualified_status 1 capture_verified 100 play_bank 2 live_switches 10 repeat_frames 20 played_frames 40 tx_underruns 0}
proc get_hw_vios {} {return {status rx capture live tx}}
proc get_hw_probes {args} {return [set ::[lindex $args end]]}
proc get_property {prop probe} {
    if {$prop eq "NAME"} {return $probe}
    if {$prop eq "INPUT_VALUE"} {return $::vals($probe)}
    error "no mock prop"
}
proc set_property {args} {}
proc refresh_hw_vio {args} {}
fr_watch 0.003 1
set vals(ui_alive) 0;set vals(tx_alive) 0
fr_watch 0.003 1
puts "PASS: watcher mock, both live and unavailable clock cases."
