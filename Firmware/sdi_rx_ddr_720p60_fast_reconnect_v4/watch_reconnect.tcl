# Read-only 12-second reconnect watcher. Reconnect fiber while it runs.
# The displayed time is HOST elapsed time, not measured link recovery latency.
# All RX phase diagnostics use the independent status clock.
proc fr_find {name names core} {
    set matches {};set fallback {}
    set index [lsearch -exact $names $name]
    foreach v [get_hw_vios] {
        foreach p [get_hw_probes -quiet -of_objects $v] {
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
proc fr_watch {{seconds 12} {pause_ms 150}} {
    set st {core_ref_locked ui_alive calib_ok ui_reset_active ram_verified ram_fail tx_mmcm_ok tx_alive tx_ready_status serializer_lock playback_active tx_fail run_interrupted}
    set rx {scan_state selected_index phase_step valid_mask pass_mask lines_checked y_crc_errors c_crc_errors crc_bad_lines framing_errors status_flags qualified_status}
    set cap {capture_state capture_attempts capture_verified capture_rejected capture_ram_errors capture_protocol_errors capture_last_reject capture_written capture_checked capture_write_digest capture_read_digest capture_valid capture_fifo_level arb_pending arb_error capture_fifo_fault}
    set lv {play_bank capture_bank free_bank pending_bank pending_valid owner_error published_frames superseded_frames live_switches live_read_frames repeat_frames}
    set tx {tx_frames played_frames tx_underruns tx_fault_code fifo_rd_level min_fifo_level played_words}
    set Gs [fr_prepare u_status_vio $st {ui_alive tx_alive serializer_lock run_interrupted}]
    set Gr [fr_prepare u_rx_scan_vio $rx {scan_state selected_index phase_step pass_mask qualified_status}]
    set Gc [fr_prepare u_capture_vio $cap {capture_verified}]
    set Gl [fr_prepare u_live_vio $lv {play_bank live_switches repeat_frames}]
    set Gt [fr_prepare u_tx_vio $tx {played_frames tx_underruns}]
    set names {RESET WAIT_LOCK SETTLE TEST MOVE WAIT_PS SEARCH CHOOSE FINAL_SETTLE RUN FAIL FINAL_VERIFY FINAL_DRAIN TEST_DRAIN FAST_VERIFY STORE}
    puts "Reconnect fiber now. CSV read-only host samples; state 14=fast verify, state 9=RUN."
    puts "elapsed_ms,state,phase_step,pass_mask,qualified,capture_verified,play_bank,live_switches,repeat_frames,played_frames,tx_underruns,serializer_lock,run_interrupted"
    set t0 [clock milliseconds]
    while {[clock milliseconds]-$t0<$seconds*1000} {
        set S [fr_sample $Gs]
        set R [fr_sample $Gr]
        set elapsed [expr {[clock milliseconds]-$t0}]
        set C [dict create capture_verified -1]
        set L [dict create play_bank -1 live_switches -1 repeat_frames -1]
        set T [dict create played_frames -1 tx_underruns -1]
        if {[dict get $S ui_alive]} {
            set C [fr_sample $Gc];set L [fr_sample $Gl]
        }
        if {[dict get $S tx_alive]} {set T [fr_sample $Gt]}
        puts [format "%d,%s,%d,%06X,%d,%s,%s,%s,%s,%s,%s,%d,%d" $elapsed \
            [lindex $names [dict get $R scan_state]] [dict get $R phase_step] [dict get $R pass_mask] [dict get $R qualified_status] \
            [dict get $C capture_verified] [dict get $L play_bank] [dict get $L live_switches] [dict get $L repeat_frames] \
            [dict get $T played_frames] [dict get $T tx_underruns] [dict get $S serializer_lock] [dict get $S run_interrupted]]
        after $pause_ms
    }
    puts "Done. -1 = clock unavailable. Polling over JTAG cannot resolve sub-frame delays."
}
fr_watch
