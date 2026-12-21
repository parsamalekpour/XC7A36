set src [get_filesets sources_1]
if {[get_property TOP $src] ne "sdi_rx_ddr_live_mmcm_v7_top"} {error "Expected V7 top."}
set generics {}
foreach g [get_property GENERIC $src] {if {![string match BOOT_PHASE_INDEX=* $g]} {lappend generics $g}}
set_property TOP sdi_rx_ddr_live_mmcm_top $src
set_property GENERIC $generics $src
update_compile_order -fileset sources_1
puts "Restored V6 top and original generics; rebuild or program saved V6 bit/ltx."
