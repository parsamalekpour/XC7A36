set root [file dirname [file normalize [info script]]]
set fd [open [file join $root watch_link_guard.tcl] r]
set s [read $fd];close $fd
set s [string range $s 0 [expr {[string last "\nfr_watch_link" $s]-1}]]
eval $s
set status {ui_alive serializer_lock run_interrupted}
set rx {scan_state phase_step pass_mask qualified_status}
set live {live_switches repeat_frames}
set link {rx_cdr_locked rx_light_present rx_link_ready rx_mmcm_raw_status rx_qualified_lock rx_phys_reset mmcm_reset rx_guard_state rx_cdr_losses rx_light_losses rx_mmcm_losses rx_mmcm_retries rx_mmcm_attempts bypass_output}
array set vals {ui_alive 1 serializer_lock 1 run_interrupted 0 scan_state 9 phase_step 20 pass_mask 4 qualified_status 1 live_switches 10 repeat_frames 20 rx_cdr_locked 1 rx_light_present 1 rx_link_ready 1 rx_mmcm_raw_status 1 rx_qualified_lock 1 rx_phys_reset 0 mmcm_reset 0 rx_guard_state 2 rx_cdr_losses 0 rx_light_losses 0 rx_mmcm_losses 0 rx_mmcm_retries 0 rx_mmcm_attempts 1}
proc get_hw_vios {} {return {status rx live link}}
proc get_hw_probes {args} {return [set ::[lindex $args end]]}
proc get_property {prop probe} {
    if {$prop eq "NAME"} {return $probe}
    if {$prop eq "INPUT_VALUE"} {return $::vals($probe)}
    error "no mock prop"
}
proc list_property {p} {if {$p eq "bypass_output"} {return {NAME OUTPUT_VALUE}};return {NAME INPUT_VALUE}}
proc set_property {args} {}
proc refresh_hw_vio {args} {}
fr_watch_link 0.003 1
set vals(ui_alive) 0
set vals(scan_state) 1
set vals(rx_light_present) 0
set vals(rx_cdr_locked) 0
set vals(rx_link_ready) 0
set vals(rx_phys_reset) 1
set vals(rx_qualified_lock) 0
fr_watch_link 0.003 1
puts "PASS: watcher mock, both live and unavailable clock cases."
