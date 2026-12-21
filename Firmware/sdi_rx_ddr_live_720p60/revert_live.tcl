# Return to the verified RX capture + test-pattern playback project.
set src [get_filesets sources_1]
set top [get_property TOP $src]
if {$top ni {sdi_rx_ddr_live_top sdi_rx_ddr_top}} {error "Unexpected project top."}
set_property TOP sdi_rx_ddr_top $src
update_compile_order -fileset sources_1
puts "Original RX+DDR capture-only top restored. Reset and rebuild synthesis and implementation."
