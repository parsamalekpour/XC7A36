# Source after installing V6. Define helper; default is disabled.
proc v6_set_raw_meter {enabled} {
    if {$enabled ni {0 1}} {error "Use v6_set_raw_meter 0 or 1"}
    set src [get_filesets sources_1]
    if {[get_property TOP $src] ne "sdi_rx_ddr_live_mmcm_top"} {error "V6 top required."}
    set list {}
    foreach generic [get_property GENERIC $src] {
        if {![string match RX_DIRECT_METER=* $generic]} {lappend list $generic}
    }
    lappend list RX_DIRECT_METER=$enabled
    set_property GENERIC $list $src
    puts "RX_DIRECT_METER=$enabled; rebuild/review timing. Existing MIG reset generic preserved."
}
puts "Use v6_set_raw_meter 1 to enable optional direct clock frequency measurement; 0 to disable."
