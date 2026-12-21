# HW Manager VIO report. Read each independent clock domain only if alive.
set sd_status_names {core_ref_locked ui_alive calib_ok ui_reset_active ram_verified ram_fail tx_mmcm_ok tx_alive tx_ready_status serializer_lock playback_active tx_fail run_interrupted}
set sd_mem_names {mem_state frame_written init_checked ram_read_frames play_bursts mem_error_code bad_address bad_expected bad_actual pending_reads fifo_wr_level}
set sd_tx_names {tx_frames played_frames tx_underruns tx_fault_code fifo_rd_level min_fifo_level played_words}
proc sd_find {name names core} {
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
proc sd_group {names core} {
    set probes {};set vcore ""
    foreach n $names {
        lassign [sd_find $n $names $core] v p
        if {$vcore eq ""} {set vcore $v}
        if {$v ne $vcore} {error "Probe $n on unexpected VIO core."}
        set_property INPUT_VALUE_RADIX HEX $p
        dict set probes $n $p
    }
    refresh_hw_vio $vcore
    set vals {}
    foreach n $names {
        set h [string trim [get_property INPUT_VALUE [dict get $probes $n]]]
        regsub -nocase {^0x} $h "" h
        if {![regexp {^[0-9A-Fa-f]+$} $h]} {error "Invalid probe value $n=$h"}
        set d [expr "0x$h"]
        dict set vals $n $d
        if {$n in {bad_address bad_expected bad_actual}} {puts "$n = 0x$h"} else {
            puts [format "%s = %s (0x%s)" $n $d $h]
        }
    }
    return $vals
}
puts "=== DDR 720p60 PLAYBACK STATUS ==="
set SS [sd_group $sd_status_names u_status_vio]
set SM {};set ST {}
if {[dict get $SS ui_alive]} {
    puts "=== DDR UI ==="
    set SM [sd_group $sd_mem_names u_mem_vio]
    set st [dict get $SM mem_state]
    set names {WAIT_READY FILL VERIFY STREAM ERROR}
    if {$st<[llength $names]} {puts "Memory state: [lindex $names $st]"}
    puts [format "Startup pattern stored payload: %.0f bytes of 2304000" [expr {8.0*[dict get $SM frame_written]}]]
    puts [format "Startup pattern checked payload: %.0f bytes of 2304000" [expr {8.0*[dict get $SM init_checked]}]]
} else {puts "UI clock not detected; DDR VIO skipped."}
if {[dict get $SS tx_alive]} {
    puts "=== TX VIDEO ==="
    set ST [sd_group $sd_tx_names u_tx_vio]
    set lvl [dict get $ST min_fifo_level]
    if {$lvl<=514} {
        puts [format "Minimum observed read FIFO level: %d groups (~%.2f us active-video reserve)" $lvl [expr {$lvl*32.0/148.5}]]
    }
    puts "FIFO levels are in 320-bit (32 SDI sample) groups; nominal depth 512."
} else {puts "TX clock not detected; TX VIO skipped."}
puts "=== RESULT ==="
if {[dict get $SS run_interrupted]} {
    puts "FAIL: a previously established UI/TX clock or calibration was interrupted. Reprogram to restart playback."
} elseif {[dict get $SS ram_fail]||[dict get $SS tx_fail]} {
    puts "FAIL: inspect memory/TX error code and first bad data. Active video falls back to black."
} elseif {[dict get $SS ram_verified]&&[dict get $SS playback_active]&&[dict get $SS serializer_lock]&&
          [dict size $SM]>0&&[dict size $ST]>0&&[dict get $SM frame_written]==288000&&
          [dict get $SM init_checked]==288000&&[dict get $SM mem_error_code]==0&&
          [dict get $ST tx_fault_code]==0&&[dict get $ST tx_underruns]==0&&[dict get $ST played_frames]>0} {
    puts "PASS: DDR frame verified; complete HD-SDI 720p60 frames read and fed to the transmitter without detected FIFO underrun."
    puts "Startup bars or live video should be visible. Check live-slot status below."
} else {
    puts "NOT READY: check status, wait for initialization/first complete frame and retry."
}
puts "Memory errors: 1=data mismatch, 2=missing end, 3=unsolicited read, 4=no progress, 5=FIFO full/busy, 6=invalid state."
puts "TX errors: 1=missing FIFO group during active video; 2=memory/FIFO readiness lost after playback began."
