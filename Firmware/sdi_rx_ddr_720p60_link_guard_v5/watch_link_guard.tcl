# Read-only host samples. Reconnect fiber while running.
proc fr_find {name names core} {
    set matches {};set fallback {}
    set index [lsearch -exact $names $name]
    foreach v [get_hw_vios] {
        foreach p [get_hw_probes -quiet -of_objects $v] {
            if {[lsearch -exact [list_property $p] INPUT_VALUE]<0} {continue}
            set base [get_property NAME $p]
            regsub {\[[0-9]+(:[0-9]+)?\]$} $base "" base
            if {$base eq $name || [file tail $base] eq $name} {lappend matches [list $v $p]}
        }
    }
    if {[llength $matches]==1} {return [lindex $matches 0]}
    foreach v [get_hw_vios] {
        set inst ""
        catch {set inst [file tail [get_property INSTANCE_NAME $v]]}
        if {$index<0||$inst ne $core} {continue}
        foreach p [get_hw_probes -quiet -of_objects $v] {
            if {[lsearch -exact [list_property $p] INPUT_VALUE]<0} {continue}
            set port -1
            if {![catch {set port [get_property PROBE_PORT $p]}]&&$port eq $index} {
                lappend fallback [list $v $p]
            }
        }
    }
    if {[llength $fallback]==1} {return [lindex $fallback 0]}
    error "Probe '$name' missing or ambiguous; program matching playback .bit and .ltx."
}

proc fr_prepare {core all names} {
    set vio "";set probes {}
    foreach n $names {
        lassign [fr_find $n $all $core] v p
        if {$vio eq ""} {set vio $v}
        if {$v ne $vio} {error "Unexpected VIO core for $n"}
        set_property INPUT_VALUE_RADIX HEX $p
        dict set probes $n $p
    }
    return [list $vio $probes]
}
proc fr_sample {pair} {
    lassign $pair vio probes
    refresh_hw_vio $vio
    set vals {}
    dict for {n p} $probes {
        set h [string trim [get_property INPUT_VALUE $p]]
        regsub -nocase {^0x} $h "" h
        if {![regexp {^[0-9A-Fa-f]+$} $h]} {error "Invalid value $n=$h"}
        dict set vals $n [expr "0x$h"]
    }
    return $vals
}
proc fr_watch_link {{seconds 20} {pause_ms 150}} {
    set st {core_ref_locked ui_alive calib_ok ui_reset_active ram_verified ram_fail tx_mmcm_ok tx_alive tx_ready_status serializer_lock playback_active tx_fail run_interrupted}
    set rx {scan_state selected_index phase_step valid_mask pass_mask lines_checked y_crc_errors c_crc_errors crc_bad_lines framing_errors status_flags qualified_status}
    set lv {play_bank capture_bank free_bank pending_bank pending_valid owner_error published_frames superseded_frames live_switches live_read_frames repeat_frames}
    set lg {rx_cdr_locked rx_light_present rx_link_ready rx_mmcm_raw_status rx_qualified_lock rx_phys_reset mmcm_reset rx_guard_state rx_cdr_losses rx_light_losses rx_mmcm_losses rx_mmcm_retries rx_mmcm_attempts}
    set Gs [fr_prepare u_status_vio $st {ui_alive serializer_lock run_interrupted}]
    set Gr [fr_prepare u_rx_scan_vio $rx {scan_state phase_step pass_mask qualified_status}]
    set Gl [fr_prepare u_live_vio $lv {live_switches repeat_frames}]
    set Gg [fr_prepare u_rx_link_vio $lg $lg]
    set names {RESET WAIT_LOCK SETTLE TEST MOVE WAIT_PS SEARCH CHOOSE FINAL_SETTLE RUN FAIL FINAL_VERIFY FINAL_DRAIN TEST_DRAIN FAST_VERIFY STORE}
    puts "Reconnect fiber now. CDR=1 and light=1 mean physical link indications are good."
    puts "elapsed_ms,CDR,light,gate,raw_mmcm,qualified_mmcm,physical_reset,scanner_reset,guard_state,cdr_drop,los_drop,mmcm_drop,retries,attempts,scan_state,phase,pass_mask,RX_qualified,live_switches,repeat_frames,TX_lock,run_interrupted"
    set t0 [clock milliseconds]
    while {[clock milliseconds]-$t0<$seconds*1000} {
        set G [fr_sample $Gg]
        set R [fr_sample $Gr]
        set S [fr_sample $Gs]
        set elapsed [expr {[clock milliseconds]-$t0}]
        set L [dict create live_switches -1 repeat_frames -1]
        if {[dict get $S ui_alive]} {set L [fr_sample $Gl]}
        set out [list $elapsed]
        foreach n $lg {lappend out [dict get $G $n]}
        lappend out [lindex $names [dict get $R scan_state]] [dict get $R phase_step] [format %06X [dict get $R pass_mask]] [dict get $R qualified_status] [dict get $L live_switches] [dict get $L repeat_frames] [dict get $S serializer_lock] [dict get $S run_interrupted]
        puts [join $out ,]
        after $pause_ms
    }
    puts "Done. -1 = UI clock unavailable. Host polling cannot measure sub-frame recovery."
}
fr_watch_link
