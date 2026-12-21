# Disable V5-only pin constraints before returning to the earlier top.
set src [get_filesets sources_1]
foreach f [get_files -quiet -of_objects [get_filesets constrs_1]] {
    if {[file tail $f] eq "rx_link_inputs.xdc"} {set_property IS_ENABLED false $f}
}
set_property TOP sdi_rx_ddr_live_top $src
update_compile_order -fileset sources_1
puts "V4 top restored. Rebuild, or program your preserved V4 bit/ltx."
