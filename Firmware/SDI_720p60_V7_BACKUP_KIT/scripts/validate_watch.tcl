set root [file dirname [file normalize [info script]]]
set fd [open [file join $root watch_mmcm.tcl] r]
set s [read $fd];close $fd
set s [string range $s 0 [expr {[string last "\nv7_watch" $s]-1}]]
eval $s
set status {ui_alive serializer_lock run_interrupted}
set rx {scan_state phase_step pass_mask qualified_status}
set live {live_switches repeat_frames}
set link {rx_cdr_locked rx_light_present rx_link_ready rx_mmcm_raw_status rx_qualified_lock rx_phys_reset mmcm_reset rx_guard_state rx_cdr_losses rx_light_losses rx_mmcm_losses rx_mmcm_retries rx_mmcm_attempts rx_qualified_entries rx_input_stopped rx_feedback_stopped rx_lock_last_cycles rx_lock_max_cycles rx_lock_current_cycles rx_ps_requests rx_ps_completions rx_scanner_resets rx_input_stop_events rx_feedback_stop_events rx_reset_asserts rx_qualified_drops rx_raw_ticks rx_ref_ticks rx_meter_valid rx_meter_windows}
array set vals {ui_alive 1 serializer_lock 1 run_interrupted 0 scan_state 9 phase_step 20 pass_mask 4 qualified_status 1 live_switches 10 repeat_frames 20}
foreach n $link {set vals($n) 0}
set vals(rx_cdr_locked) 1
set vals(rx_light_present) 1
set vals(rx_mmcm_raw_status) 1
set vals(rx_qualified_lock) 1
set vals(rx_meter_valid) 1
set vals(rx_raw_ticks) 1D00
set vals(rx_ref_ticks) 1388
proc get_hw_vios {} {return {status rx live link}}
proc get_hw_probes {args} {return [set ::[lindex $args end]]}
proc get_property {prop probe} {
    if {$prop eq "NAME"} {return $probe}
    if {$prop eq "INPUT_VALUE"} {return $::vals($probe)}
    error "no mock prop"
}
proc list_property {p} {return {NAME INPUT_VALUE}}
proc set_property {args} {}
proc refresh_hw_vio {args} {}
v7_watch 0.003 1
set vals(ui_alive) 0
set vals(rx_meter_valid) 0
v7_watch 0.003 1
puts "PASS: watcher mock in enabled and disabled meter cases."
