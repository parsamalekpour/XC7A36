# Hardware Manager: only independent status/UI VIOs are read if UI alive.
# This also reads the unchanged TX playback counters.
set root [file dirname [file normalize [info script]]]
source [file join $root read_playback.tcl]
puts "=== RX PHASE / INTEGRITY ==="
set RX [sd_group {scan_state selected_index phase_step valid_mask pass_mask lines_checked y_crc_errors c_crc_errors crc_bad_lines framing_errors status_flags qualified_status} u_rx_scan_vio]
if {[dict get $RX scan_state]==9} {puts "RX phase scan complete"} elseif {[dict get $RX scan_state]==10} {puts "RX scan FAILED; stable 720p60 input needed; reprogram if required"} else {puts "RX still scanning or no recovered clock; V3 ~33 s if first five points pass, longer otherwise"}
if {[dict get $SS ui_alive]} {
    puts "=== RX DDR CAPTURE / READBACK ==="
    set CAP [sd_group {capture_state capture_attempts capture_verified capture_rejected capture_ram_errors capture_protocol_errors capture_last_reject capture_written capture_checked capture_write_digest capture_read_digest capture_valid capture_fifo_level arb_pending arb_error capture_fifo_fault} u_capture_vio]
    set names {WAIT_START WRITE_DATA DRAIN READBACK CHECK COOLDOWN FAULT}
    set state [dict get $CAP capture_state]
    if {$state<[llength $names]} {puts "Capture state: [lindex $names $state]"}
    puts [format "Current candidate written %.0f bytes; read checked %.0f bytes" [expr {8.0*[dict get $CAP capture_written]}] [expr {8.0*[dict get $CAP capture_checked]}]]
    if {[dict get $CAP capture_protocol_errors]||[dict get $CAP capture_ram_errors]||[dict get $CAP arb_error]||[dict get $CAP capture_fifo_fault]||[dict get $SS tx_fail]||[dict get $SS ram_fail]||[dict get $SS run_interrupted]} {
        puts "FAIL: inspect capture / memory / TX counters."
    } elseif {[dict get $CAP capture_verified]>0&&[dict get $SS playback_active]&&[dict get $SS serializer_lock]&&[dict size $ST]>0&&[dict get $ST tx_underruns]==0} {
        puts "PASS SO FAR: at least one CRC-valid input frame written and fingerprint-verified."
    } else {puts "WAIT: no verified input frame yet or TX not ready."}
    puts "Reject reason: 1=RX alignment lost, 2=framing/LN/F/V error, 3=CRC error, 4=group count, 5=FIFO watermark, 6=length, 7=packet sequence, 8=DDR fingerprint/count, 9=native read protocol."
    puts "capture_valid describes the latest candidate only, NOT the currently displayed frame. Capture is intentionally sampled, not every input frame."
}

if {[dict get $SS ui_alive]} {
    puts "=== LIVE FRAME OWNERSHIP (DDR read scheduler) ==="
    set LV [sd_group {play_bank capture_bank free_bank pending_bank pending_valid owner_error published_frames superseded_frames live_switches live_read_frames repeat_frames} u_live_vio]
    if {[dict get $LV owner_error]} {
        puts "FAIL: ownership invariant violated; do not use live mode."
    } elseif {[dict get $LV play_bank]==0} {
        puts "STARTUP: output remains test pattern until a candidate is verified and selected."
    } elseif {[dict get $SS run_interrupted]||[dict get $SS tx_fail]||[dict get $SS ram_fail]||
             [dict get $CAP capture_ram_errors]||[dict get $CAP capture_protocol_errors]||
             [dict get $CAP arb_error]||[dict get $CAP capture_fifo_fault]||
             ![dict size $ST]||[dict get $ST tx_underruns]} {
        puts "FAIL: inspect reported faults; do not claim clean live operation."
    } else {
        puts "LIVE bank scheduled. Confirm moving input picture or frozen last valid image on monitor."
        puts "When input is absent, live_switches should stop and repeat_frames / played_frames should rise."
    }
    puts "play_bank is the bank being read into the TX FIFO, not instantaneous SDI raster position."
    puts "repeat_frames counts same-bank scheduling decisions (normal with sampled RX)."
    puts "capture_bank is reserved only during capture states 1..4; pending_bank valid only if pending_valid=1."
}
