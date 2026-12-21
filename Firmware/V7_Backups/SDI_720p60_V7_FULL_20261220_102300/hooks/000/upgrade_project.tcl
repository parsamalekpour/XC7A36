# Run ONLY with the timing-passed 720p60 DDR playback .xpr open.
# No modification of prior source files or MIG customization.
set root [file dirname [file normalize [info script]]]
set project [current_project -quiet]
if {[llength $project]!=1} {error "Open the working 720p60 DDR playback project first."}
if {[get_property PART $project] ne "xc7a35tcsg324-2"} {error "Incorrect FPGA part."}
set sources [get_filesets sources_1]
set current_top [get_property TOP $sources]
if {$current_top ni {sdi_ddr_top sdi_rx_ddr_top}} {error "Expected existing playback top sdi_ddr_top (or this upgrade already installed)."}
set mig [get_ips -quiet mig_7series_0]
if {[llength $mig]!=1||[get_property IS_LOCKED $mig]} {error "Working MIG IP missing or locked."}
proc rxddr_unique {base files} {
    set matches {}
    foreach f $files {if {[file tail $f] eq $base} {lappend matches $f}}
    if {[llength $matches]!=1} {error "Expected unique existing $base, found $matches"}
    return [lindex $matches 0]
}
proc rxddr_read {f} {set fd [open $f r];set s [read $fd];close $fd;return $s}
set oldsources [get_files -quiet -of_objects $sources]
set player [rxddr_unique ddr_frame_player.v $oldsources]
if {[string first {p2_error} [rxddr_read $player]]<0} {error "First install and test the V2 timing-fixed DDR player."}
foreach f {ddr_color_pattern.v sdi_hd_ddr_core.v tx_frame_unpack.v sdi_ddr_top.v} {rxddr_unique $f $oldsources}
set oldconstr [get_files -quiet -of_objects [get_filesets constrs_1]]
foreach f {common_board.xdc memory_board.xdc tx_pins.xdc tx_clock.xdc} {rxddr_unique $f $oldconstr}
set cdc [rxddr_unique cdc_playback.xdc $oldconstr]
if {[string first {-datapath_only} [rxddr_read $cdc]]<0} {error "The V2 playback CDC constraint is missing."}
set_property USED_IN_SYNTHESIS false [get_files $cdc]
set_property USED_IN_IMPLEMENTATION true [get_files $cdc]
set_property PROCESSING_ORDER LATE [get_files $cdc]
set xml [rxddr_read [file join [get_property IP_DIR $mig] [get_property CONFIG.XML_INPUT_FILE $mig]]]
foreach {tag val} {MemoryDevice {DDR3_SDRAM/Components/MT41K512M8XX-107} SystemClock {No Buffer} ReferenceClock {No Buffer} TimePeriod 2500 InputClkFreq 100 PHYRatio 4:1 DataWidth 8 DataMask 1 ECC Disabled Ordering Strict RowAddress 16 ColAddress 10 BankAddress 3 PortInterface NATIVE} {
    if {![regexp [format {<%s>\s*%s\s*</%s>} $tag $val $tag] $xml]} {error "MIG preflight mismatch: $tag"}
}
if {![regexp {<SysResetPolarity>\s*ACTIVE (LOW|HIGH)\s*</SysResetPolarity>} $xml -> polarity]} {error "MIG reset polarity unknown."}
set low [expr {$polarity eq "LOW"}]
foreach n {hd_align20.v crc18_split.v line_crc20.v rx_probe20.v phase_scan.v rx_frame_packets.v ddr_capture.v ddr_capture_arbiter.v sdi_rx_ddr_top.v} {
    set path [file join $root $n]
    if {![file isfile $path]} {error "Missing $path"}
    foreach f $oldsources {if {[file tail $f] eq $n && [file normalize $f] ne [file normalize $path]} {error "Duplicate source $f. Do not mix standalone RX source with this upgrade."}}
    if {[llength [get_files -quiet $path]]==0} {add_files -fileset sources_1 $path}
}
set path [file join $root rx_capture.xdc]
foreach f $oldconstr {if {[file tail $f] eq "rx_capture.xdc"&&[file normalize $f] ne [file normalize $path]} {error "Duplicate RX constraint $f"}}
if {[llength [get_files -quiet $path]]==0} {add_files -fileset constrs_1 $path}
set_property IS_ENABLED true [get_files $path]
set libs [get_property XPM_LIBRARIES $project]
foreach l {XPM_FIFO XPM_CDC} {if {[lsearch -exact $libs $l]<0} {lappend libs $l}}
set_property XPM_LIBRARIES $libs $project
proc rxddr_vio {name widths} {
    set ip [get_ips -quiet $name]
    if {[llength $ip]==0} {
        create_ip -name vio -vendor xilinx.com -library ip -module_name $name
        set ip [get_ips $name]
        set props [list CONFIG.C_NUM_PROBE_IN [llength $widths] CONFIG.C_NUM_PROBE_OUT 0]
        set i 0
        foreach w $widths {lappend props CONFIG.C_PROBE_IN${i}_WIDTH $w;incr i}
        set_property -dict $props $ip
    } else {
        if {[get_property CONFIG.C_NUM_PROBE_IN $ip]!=[llength $widths]||[get_property CONFIG.C_NUM_PROBE_OUT $ip]!=0} {error "VIO shape mismatch $name"}
        set i 0
        foreach w $widths {if {[get_property CONFIG.C_PROBE_IN${i}_WIDTH $ip]!=$w} {error "VIO width mismatch $name $i"};incr i}
    }
    generate_target all $ip
}
# Prior playback debug IPs are reused unchanged.
foreach name {sdi_ddr_status_vio sdi_ddr_mem_vio sdi_ddr_tx_vio} {if {[llength [get_ips -quiet $name]]!=1} {error "Missing playback VIO $name"}}
rxddr_vio sdi_rx_scan_vio {4 5 9 21 21 32 32 32 32 32 4 2}
rxddr_vio sdi_rx_capture_vio {4 32 32 32 32 32 4 19 19 64 64 1 10 7 1 1}
set_property top sdi_rx_ddr_top $sources
set_property generic "MIG_RESET_ACTIVE_LOW=$low" $sources
set_property STEPS.WRITE_BITSTREAM.TCL.PRE [file join $root check_all_pinout.tcl] [get_runs impl_1]
update_compile_order -fileset sources_1
puts "UPGRADE COMPLETE: RX + DDR capture/readback + fixed TX playback. Old top/source preserved."
puts "Reset runs and synthesize/implement. Review setup, hold, CDC, DRC and utilization BEFORE bitstream."
