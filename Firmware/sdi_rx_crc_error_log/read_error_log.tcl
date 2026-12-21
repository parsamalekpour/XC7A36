# Hardware Manager, with V5 bitstream and matching .ltx.
# Freezes ONLY the diagnostic log; receiver and CRC counters keep running.
# Wait until log_count reaches 64, or run this to freeze a partial log.
set vio [get_hw_vios]
if {[llength $vio]!=1} {error "Expected one V5 VIO core. Check .bit and .ltx."}
proc rx_v5_probe {vio name} {
    set hits [get_hw_probes $name -of_objects $vio]
    if {[llength $hits]==1} {return [lindex $hits 0]}
    set hits {}
    foreach probe [get_hw_probes -of_objects $vio] {
        set base [get_property NAME $probe]
        regsub {\[[0-9]+(:[0-9]+)?\]$} $base "" base
        if {$base eq $name || [file tail $base] eq $name} {lappend hits $probe}
    }
    if {[llength $hits]!=1} {error "Probe '$name' missing or ambiguous."}
    return [lindex $hits 0]
}
proc rx_v5_hex {probe} {
    set val [string trim [get_property INPUT_VALUE $probe]]
    regsub -nocase {^0x} $val "" val
    if {![regexp {^[0-9a-fA-F]+$} $val]} {error "Cannot read hex from $probe: $val"}
    return [expr "0x$val"]
}
proc rx_v5_field {value low width} {
    return [expr {($value >> $low) & ((1 << $width)-1)}]
}
foreach name {scan_state log_count log_frozen log_data} {
    set P($name) [rx_v5_probe $vio $name]
    set_property INPUT_VALUE_RADIX HEX $P($name)
}
set idx [rx_v5_probe $vio log_index]
set freeze [rx_v5_probe $vio log_freeze]
set_property OUTPUT_VALUE_RADIX HEX $idx
set_property OUTPUT_VALUE_RADIX HEX $freeze
refresh_hw_vio $vio
if {[rx_v5_hex $P(scan_state)]!=9} {error "Still calibrating or failed; wait for scan_state=9."}
set count [rx_v5_hex $P(log_count)]
if {$count==0} {error "No errors have been logged yet. Leave receiver running and retry."}
set_property OUTPUT_VALUE 1 $freeze
commit_hw_vio $freeze
after 100
refresh_hw_vio $vio
if {[rx_v5_hex $P(log_frozen)]!=1} {error "Log did not freeze. Wait/retry."}
set count [rx_v5_hex $P(log_count)]
if {$count>64} {error "Invalid log_count=$count"}
puts "Captured $count error records. CRC counters continue running."
puts "row,tick,delta_us,type,pos,Y_line,Y_LN_ok,C_line,C_LN_ok,Y_bad,C_bad,Y_syndrome,C_syndrome,Y_format_bad,C_format_bad,CRC_words_seen,EAV_seen,unexpected_EAV,hypothesis,dual_event"
set last 0
for {set i 0} {$i<$count} {incr i} {
    set_property OUTPUT_VALUE [format %02X $i] $idx
    commit_hw_vio $idx
    after 100
    refresh_hw_vio $vio
    set v [rx_v5_hex $P(log_data)]
    set tick [rx_v5_field $v 88 32]
    set delta [expr {$i==0 ? 0.0 : (($tick-$last)&0xffffffff)*1024.0/148.5}]
    set last $tick
    set type [expr {[rx_v5_field $v 38 1] ? "FRAME" : ([rx_v5_field $v 39 1] ? "CRC" : "UNKNOWN")}]
    puts [format "%d,%u,%.1f,%s,%d,%d,%d,%d,%d,%d,%d,%05X,%05X,%d,%d,%d,%d,%d,%d,%d" \
        $i $tick $delta $type [rx_v5_field $v 0 12] \
        [rx_v5_field $v 12 11] [rx_v5_field $v 34 1] \
        [rx_v5_field $v 23 11] [rx_v5_field $v 35 1] \
        [rx_v5_field $v 36 1] [rx_v5_field $v 37 1] \
        [rx_v5_field $v 40 18] [rx_v5_field $v 58 18] \
        [rx_v5_field $v 76 1] [rx_v5_field $v 77 1] [rx_v5_field $v 80 1] \
        [rx_v5_field $v 78 1] [rx_v5_field $v 79 1] \
        [rx_v5_field $v 120 1] [rx_v5_field $v 121 1]]
}
puts "Log remains frozen until reprogrammed. Main error counters continue."
