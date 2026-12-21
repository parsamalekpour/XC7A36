# Run in Vivado Hardware Manager with a working V6 bit/ltx and 720p60 link.
# Reads only VIO inputs (no flash write or VIO output changes).
set v7_root [file dirname [file normalize [info script]]]
source [file join $v7_root vio_helpers.tcl]
proc v7_export_phase {path {samples 6} {interval_ms 1000}} {
    if {$samples<2 || $interval_ms<100} {error "Use >=2 samples, >=100ms interval."}
    set rn {scan_state selected_index phase_step valid_mask pass_mask lines_checked y_crc_errors c_crc_errors crc_bad_lines framing_errors status_flags qualified_status}
    set gn {rx_cdr_locked rx_light_present rx_link_ready rx_mmcm_raw_status rx_qualified_lock rx_phys_reset mmcm_reset rx_guard_state rx_cdr_losses rx_light_losses rx_mmcm_losses rx_mmcm_retries rx_mmcm_attempts rx_qualified_entries rx_input_stopped rx_feedback_stopped rx_lock_last_cycles rx_lock_max_cycles rx_lock_current_cycles rx_ps_requests rx_ps_completions rx_scanner_resets rx_input_stop_events rx_feedback_stop_events rx_reset_asserts rx_qualified_drops rx_raw_ticks rx_ref_ticks rx_meter_valid rx_meter_windows}
    set ln {play_bank capture_bank free_bank pending_bank pending_valid owner_error published_frames superseded_frames live_switches live_read_frames repeat_frames}
    set sn {core_ref_locked ui_alive calib_ok ui_reset_active ram_verified ram_fail tx_mmcm_ok tx_alive tx_ready_status serializer_lock playback_active tx_fail run_interrupted}
    set Rg [fr_prepare u_rx_scan_vio $rn $rn]
    set Gg [fr_prepare u_rx_mmcm_vio $gn {rx_cdr_locked rx_light_present rx_qualified_lock rx_phys_reset rx_qualified_drops rx_ps_requests rx_ps_completions}]
    set Lg [fr_prepare u_live_vio $ln {owner_error live_switches}]
    set Sg [fr_prepare u_status_vio $sn {ui_alive calib_ok ram_fail serializer_lock tx_fail run_interrupted}]
    set stable {selected_index phase_step y_crc_errors c_crc_errors crc_bad_lines framing_errors rx_qualified_drops rx_ps_requests rx_ps_completions qualified_status}
    set prior {}
    for {set i 0} {$i<$samples} {incr i} {
        set S [fr_sample $Sg]
        if {![dict get $S ui_alive] || ![dict get $S calib_ok] || [dict get $S ram_fail] || ![dict get $S serializer_lock] || [dict get $S tx_fail] || [dict get $S run_interrupted]} {error "DDR/TX not healthy; cannot export."}
        set R [dict merge [fr_sample $Rg] [fr_sample $Gg] [fr_sample $Lg]]
        set idx [dict get $R selected_index]; set step [dict get $R phase_step]
        if {$idx<0 || $idx>20 || $step!=$idx*16 || [dict get $R scan_state]!=9 || [dict get $R qualified_status] ni {1 2} || !([dict get $R pass_mask]&(1<<$idx)) || !([dict get $R valid_mask]&(1<<$idx)) || ([dict get $R status_flags]&7)!=7 || ![dict get $R rx_cdr_locked] || ![dict get $R rx_light_present] || ![dict get $R rx_qualified_lock] || [dict get $R rx_phys_reset] || [dict get $R owner_error]} {error "RX not stably qualified in RUN. Keep 720p60 connected and retry."}
        if {[dict size $prior]} {
            foreach k $stable {if {[dict get $R $k]!=[dict get $prior $k]} {error "Calibration/error counter changed: $k. Fix link/retry."}}
            if {[dict get $R lines_checked]<=[dict get $prior lines_checked] || [dict get $R live_switches]<=[dict get $prior live_switches]} {error "No advancing live lines/frames; cannot export (or counter saturated)."}
        }
        puts [format "Sample %d/%d: index=%d, step=%d, mask=%06X, lines=%d, live=%d" [expr {$i+1}] $samples $idx $step [dict get $R pass_mask] [dict get $R lines_checked] [dict get $R live_switches]]
        if {$i==0} {set start $R}
        set prior $R
        if {$i+1<$samples} {after $interval_ms}
    }
    # Plain data, never sourced as Tcl. A failed sample leaves any old file unchanged.
    set tmp ${path}.tmp
    set fd [open $tmp w]
    puts $fd "format=V6_720P60_PHASE_1"
    foreach k {selected_index phase_step pass_mask valid_mask qualified_status y_crc_errors c_crc_errors crc_bad_lines framing_errors} {puts $fd "$k=[dict get $R $k]"}
    puts $fd "checked_line_delta=[expr {[dict get $R lines_checked]-[dict get $start lines_checked]}]"
    puts $fd "live_switch_delta=[expr {[dict get $R live_switches]-[dict get $start live_switches]}]"
    puts $fd "exported_utc=[clock format [clock seconds] -gmt 1 -format {%Y-%m-%dT%H:%M:%SZ}]"
    close $fd
    file rename -force $tmp $path
    puts "Saved measured phase: index=$idx step=$step -> $path"
    if {[dict get $R y_crc_errors] || [dict get $R c_crc_errors] || [dict get $R framing_errors] || [dict get $R crc_bad_lines]} {puts "NOTE: nonzero historical errors; none advanced during this export. Consider a longer stability test."}
    puts "Keep this file with the V7 source and V6 backup. Export does not modify flash."
    return $idx
}
v7_export_phase [file join $v7_root v6_phase_calibration.txt]
