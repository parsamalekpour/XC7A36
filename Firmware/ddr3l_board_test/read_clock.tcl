set vio [get_hw_vios]
if {[llength $vio]!=1} {error "Expected the clock-test VIO. Check .bit and .ltx."}
proc clk_probe {vio name} {
    set hits [get_hw_probes $name -of_objects $vio]
    if {[llength $hits]!=1} {error "Missing/ambiguous probe $name"}
    return [lindex $hits 0]
}
foreach name {y1_edges y3_edges measurement_valid clock_good} {
    set P($name) [clk_probe $vio $name]
    set_property INPUT_VALUE_RADIX HEX $P($name)
}
refresh_hw_vio $vio
foreach name {y1_edges y3_edges measurement_valid clock_good} {
    set s [get_property INPUT_VALUE $P($name)]
    if {[scan $s %x n]!=1} {error "Cannot read $name"}
    set V($name) $n
    puts "$name = $n"
}
if {$V(measurement_valid) && $V(y3_edges)>0} {
    puts [format "Estimated Y1 = %.4f MHz (assuming Y3 = 148.5 MHz)" [expr {148.5*$V(y1_edges)/$V(y3_edges)}]]
} else {puts "No usable Y3 reference or measurement not finished."}
