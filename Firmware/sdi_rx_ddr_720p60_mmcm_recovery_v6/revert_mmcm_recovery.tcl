# V5 input constraints are shared. Keep them enabled.
set src [get_filesets sources_1]
set list {}
foreach generic [get_property GENERIC $src] {
    if {![string match RX_DIRECT_METER=* $generic]} {lappend list $generic}
}
set_property GENERIC $list $src
set_property TOP sdi_rx_ddr_live_link_top $src
update_compile_order -fileset sources_1
puts "V5 top restored. Rebuild, or program your saved V5 bit/ltx."
