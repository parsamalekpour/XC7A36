# Run in Vivado Hardware Manager with this 720p60 phase-rate bitstream and matching .ltx.
# Reads all phase rows. The only output probe is a READ-INDEX selector;
# it does not change MMCM phase or any board signal.
set vio [get_hw_vios]
if {[llength $vio] != 1} {error "Expected one VIO core from 720p60 phase-rate project; check .bit and .ltx."}
proc rx_hd_probe {vio name} {
    set hits [get_hw_probes $name -of_objects $vio]
    if {[llength $hits] != 1} {error "720p60 phase-rate probe '$name' not found; inspect get_hw_probes."}
    return [lindex $hits 0]
}
proc rx_hd_hex {probe} {
    set val [get_property INPUT_VALUE $probe]
    if {[scan $val %x num] != 1} {error "Cannot decode probe $probe = $val"}
    return $num
}
foreach name {scan_state selected_index valid_mask pass_mask view_lines view_y_errors view_c_errors view_crc_bad view_framing} {
    set P($name) [rx_hd_probe $vio $name]
    set_property INPUT_VALUE_RADIX HEX $P($name)
}
set select [rx_hd_probe $vio view_index]
set_property OUTPUT_VALUE_RADIX HEX $select
refresh_hw_vio $vio
set state [rx_hd_hex $P(scan_state)]
if {$state != 9 && $state != 10} {error "Still scanning; scan_state=$state. Wait and run again."}
set valid [rx_hd_hex $P(valid_mask)]
set clean [rx_hd_hex $P(pass_mask)]
set chosen [rx_hd_hex $P(selected_index)]
puts [format "State %d; selected index %d; completed mask %06X; clean mask %06X" $state $chosen $valid $clean]
puts "phase,step,valid,lines,Y_errors,C_errors,bad_lines,framing,score"
for {set i 0} {$i < 21} {incr i} {
    set_property OUTPUT_VALUE [format %02X $i] $select
    commit_hw_vio $select
    after 100
    refresh_hw_vio $vio
    set lines [rx_hd_hex $P(view_lines)]
    set y [rx_hd_hex $P(view_y_errors)]
    set c [rx_hd_hex $P(view_c_errors)]
    set bad [rx_hd_hex $P(view_crc_bad)]
    set framing [rx_hd_hex $P(view_framing)]
    puts [format "%d,%d,%d,%d,%d,%d,%d,%d,%d" $i [expr {$i*16}] [expr {($valid>>$i)&1}] $lines $y $c $bad $framing [expr {$bad+16*$framing}]]
}
set_property OUTPUT_VALUE [format %02X $chosen] $select
commit_hw_vio $select
