# Vivado 2019.1 Hardware Manager. No output probes, no VIO modification.
# An entire sweep is timed in UI cycles; nominal UI=100 MHz (400MHz/4).
# Result uses decimal MB/s; memory capacity is reported in binary MiB.
set bw_status_names {core_ref_locked ui_alive calib_ok ram_pass ram_fail run_interrupted sys_reset_released ui_reset_active}
set bw_data_names {test_state mixed_sweeps fill_cycles verify_cycles mixed_cycles worst_mixed_cycles written_bursts checked_bursts error_code bad_address bad_expected bad_actual region_bursts mixed_read_half pending_reads}
proc bw_find {name} {
    set matches {}
    set fallback {}
    set index [lsearch -exact $::bw_status_names $name]
    if {$index>=0} {set core u_status_vio} else {
        set core u_bw_vio
        set index [lsearch -exact $::bw_data_names $name]
    }
    foreach v [get_hw_vios] {
        foreach p [get_hw_probes -quiet -of_objects $v] {
            set base [get_property NAME $p]
            regsub {\[[0-9]+(:[0-9]+)?\]$} $base "" base
            if {$base eq $name || [file tail $base] eq $name} {
                lappend matches [list $v $p]
            }
        }
    }
    if {[llength $matches]==1} {return [lindex $matches 0]}
    # Net names can change during optimization. If this version exposes
    # PROBE_PORT, only fall back to the known instance and input index.
    foreach v [get_hw_vios] {
        set inst ""
        catch {set inst [file tail [get_property INSTANCE_NAME $v]]}
        if {$index<0 || $inst ne $core} {continue}
        foreach p [get_hw_probes -quiet -of_objects $v] {
            set port -1
            if {![catch {set port [get_property PROBE_PORT $p]}] && $port eq $index} {
                lappend fallback [list $v $p]
            }
        }
    }
    if {[llength $fallback]==1} {return [lindex $fallback 0]}
    error "Probe '$name' missing or ambiguous; program matching bandwidth .bit and .ltx."
}
proc bw_group {names} {
    set probes {}
    set vio ""
    foreach n $names {
        lassign [bw_find $n] v p
        if {$vio eq ""} {set vio $v}
        if {$v ne $vio} {error "Probe $n is on an unexpected VIO core."}
        set_property INPUT_VALUE_RADIX HEX $p
        dict set probes $n $p
    }
    refresh_hw_vio $vio
    set vals {}
    foreach n $names {
        set h [string trim [get_property INPUT_VALUE [dict get $probes $n]]]
        regsub -nocase {^0x} $h "" h
        if {![regexp {^[0-9A-Fa-f]+$} $h]} {error "Invalid probe value $n=$h"}
        set d [expr "0x$h"]
        dict set vals $n $d
        if {$n in {bad_address bad_expected bad_actual}} {
            puts "$n = 0x$h"
        } else {
            puts [format "%s = %s (0x%s)" $n $d $h]
        }
    }
    return $vals
}
proc bw_rate {bursts cycles} {
    if {$cycles<=0} {return 0.0}
    # burstdatabytes=8, fUI=100MHz, /1e6 gives decimal MB/s.
    return [expr {800.0*$bursts/$cycles}]
}
puts "=== DDR3L BANDWIDTH STATUS ==="
set BS [bw_group $bw_status_names]
if {![dict get $BS ui_alive]} {
    puts "UI clock not detected; cannot read traffic counters."
} else {
    set BD [bw_group $bw_data_names]
    set n [dict get $BD region_bursts]
    set sweeps [dict get $BD mixed_sweeps]
    set st [dict get $BD test_state]
    set fc [dict get $BD fill_cycles]
    set vc [dict get $BD verify_cycles]
    set mc [dict get $BD mixed_cycles]
    set wc [dict get $BD worst_mixed_cycles]
    puts "=== RESULTS (nominal 100MHz UI; decimal MB/s) ==="
    puts [format "Initially written region %.3f MiB; completed mixed sweeps %s" [expr {$n*8.0/1048576}] $sweeps]
    set names {WAIT_CAL FILL VERIFY MIX DRAIN ERROR}
    if {$st<[llength $names]} {puts "State: [lindex $names $st]"}
    if {$fc>0} {puts [format "Initial write-only: %.2f MB/s" [bw_rate $n $fc]]}
    if {$vc>0} {puts [format "Initial read-only (compared): %.2f MB/s" [bw_rate $n $vc]]}
    set worst 0.0
    if {$mc>0 && $wc>0} {
        set each [bw_rate [expr {$n/2}] $mc]
        set combined [bw_rate $n $mc]
        set worst [bw_rate $n $wc]
        puts [format "Mixed LAST write: %.2f MB/s" $each]
        puts [format "Mixed LAST read : %.2f MB/s" $each]
        puts [format "Mixed LAST total: %.2f MB/s" $combined]
        puts [format "Mixed WORST total since programming: %.2f MB/s" $worst]
        puts [format "Mixed WORST each direction: %.2f MB/s (balanced traffic)" [expr {$worst/2.0}]]
        puts [format "Last sweep time: %.3f s" [expr {$mc/100000000.0}]]
    }
    if {[dict get $BS run_interrupted]} {
        puts "FAIL: a previously calibrated UI/clock was lost. Results may have restarted."
    } elseif {[dict get $BS ram_fail] || [dict get $BD error_code]!=0} {
        puts "FAIL: first error captured. Do not use RAM for video yet."
        puts "error_code: 1=data mismatch, 2=missing end, 3=unsolicited read, 4=no progress, 5=invalid state."
    } elseif {![dict get $BS calib_ok] || $sweeps<3 || ![dict get $BS ram_pass]} {
        puts "TEST RUNNING: wait for calibration, full verification and at least three mixed sweeps."
    } elseif {$wc<=0} {
        puts "TEST RUNNING: no completed mixed measurement."
    } else {
        puts "PASS: initial region checked and repeating mixed traffic has no detected errors."
        if {$worst>=350.0} {puts "720p60 bandwidth target (350 MB/s): PASS for this access pattern."} else {puts "720p60 bandwidth target (350 MB/s): BELOW TARGET; tune chunk size / investigate."}
        if {$worst>=622.08} {puts "1080p60 packed raw traffic requirement (622.08 MB/s): met in this test; headroom and real FIFO deadlines remain untested."} else {puts "1080p60 packed raw requirement (622.08 MB/s): not met in this test."}
    }
}
