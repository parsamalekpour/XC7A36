# Hardware Manager, with matching V5 bitstream and .ltx.
# Explicitly select INPUT probes to avoid trying INPUT_VALUE on outputs.
set vio [get_hw_vios]
if {[llength $vio]!=1} {error "Expected one VIO core"}
set names {c_crc_errors y_crc_errors crc_bad_lines framing_errors lines_checked pass_mask valid_mask phase_step scan_state selected_index status_flags log_count log_frozen}
refresh_hw_vio $vio
foreach name $names {
    set p [get_hw_probes $name -of_objects $vio]
    if {[llength $p]!=1} {error "Probe '$name' missing or ambiguous"}
    set_property INPUT_VALUE_RADIX HEX $p
}
refresh_hw_vio $vio
foreach name $names {
    set p [get_hw_probes $name -of_objects $vio]
    set hex [get_property INPUT_VALUE $p]
    if {[scan $hex %x number]!=1} {error "Cannot read $name"}
    puts [format "%s = %u (0x%X)" $name $number $number]
}
