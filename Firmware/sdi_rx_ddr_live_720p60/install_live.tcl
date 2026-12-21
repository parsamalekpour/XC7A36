# Open the confirmed working RX+DDR phase-guard V3 project first.
# Adds new uniquely named source files and one additional observation-only VIO.
# No source file overwritten, no pin/clock/reset, MIG or existing IP changes.
set root [file dirname [file normalize [info script]]]
set project [current_project -quiet]
if {[llength $project]!=1} {error "Open the working RX+DDR project first."}
if {[get_property PART $project] ne "xc7a35tcsg324-2"} {error "Unexpected FPGA."}
set src [get_filesets sources_1]
set top [get_property TOP $src]
if {$top ni {sdi_rx_ddr_top sdi_rx_ddr_live_top}} {error "Expected working combined RX+DDR project with V3 phase guard."}
proc live_find {base filelist} {
    set hits {}
    foreach f $filelist {if {[file tail $f] eq $base} {lappend hits $f}}
    if {[llength $hits]!=1} {error "Expected one source $base; found $hits"}
    return [lindex $hits 0]
}
proc live_read {f} {set fd [open $f r];set s [read $fd];close $fd;return $s}
set files [get_files -quiet -of_objects $src]
foreach n {sdi_rx_ddr_top.v phase_scan.v hd_align20.v crc18_split.v line_crc20.v rx_probe20.v rx_frame_packets.v ddr_capture.v ddr_capture_arbiter.v ddr_frame_player.v ddr_color_pattern.v sdi_hd_ddr_core.v tx_frame_unpack.v} {
    live_find $n $files
}
set phase [live_find phase_scan.v $files]
set s [live_read $phase]
foreach token {EARLY_CLEAN_POINTS lock_loss_seen} {
    if {[string first $token $s]<0} {error "Install and verify phase guard V3 first: $phase"}
}
set prior [live_find ddr_frame_player.v $files]
if {[string first p2_error [live_read $prior]]<0} {error "Expected prior timing-fixed DDR player."}
set constraints [get_files -quiet -of_objects [get_filesets constrs_1]]
foreach n {common_board.xdc memory_board.xdc tx_pins.xdc tx_clock.xdc cdc_playback.xdc rx_capture.xdc} {live_find $n $constraints}
set mig [get_ips -quiet mig_7series_0]
if {[llength $mig]!=1||[get_property IS_LOCKED $mig]} {error "Working MIG unavailable or locked."}
set xml [live_read [file join [get_property IP_DIR $mig] [get_property CONFIG.XML_INPUT_FILE $mig]]]
foreach {tag val} {MemoryDevice {DDR3_SDRAM/Components/MT41K512M8XX-107} SystemClock {No Buffer} ReferenceClock {No Buffer} TimePeriod 2500 InputClkFreq 100 PHYRatio 4:1 DataWidth 8 DataMask 1 ECC Disabled Ordering Strict RowAddress 16 ColAddress 10 BankAddress 3 PortInterface NATIVE} {
    if {![regexp [format {<%s>\s*%s\s*</%s>} $tag $val $tag] $xml]} {error "MIG mismatch: $tag"}
}
if {![regexp {<SysResetPolarity>\s*ACTIVE (LOW|HIGH)\s*</SysResetPolarity>} $xml -> polarity]} {error "MIG reset polarity unknown."}
set low [expr {$polarity eq "LOW"}]
foreach n {sdi_ddr_status_vio sdi_ddr_mem_vio sdi_ddr_tx_vio sdi_rx_scan_vio sdi_rx_capture_vio} {
    if {[llength [get_ips -quiet $n]]!=1} {error "Missing existing VIO $n."}
}
foreach n {live_frame_slots.v ddr_live_player.v ddr_live_capture.v sdi_rx_ddr_live_top.v} {
    set path [file join $root $n]
    if {![file isfile $path]} {error "Missing $path"}
    foreach f $files {
        if {[file tail $f] eq $n && ![string equal -nocase [file normalize $f] [file normalize $path]]} {error "Duplicate source $f"}
    }
}
foreach n {live_frame_slots.v ddr_live_player.v ddr_live_capture.v sdi_rx_ddr_live_top.v} {
    set path [file join $root $n]
    if {[llength [get_files -quiet $path]]==0} {add_files -fileset sources_1 $path}
}
set name sdi_live_slots_vio
set widths {2 2 2 2 1 1 32 32 32 32 32}
set ip [get_ips -quiet $name]
if {[llength $ip]==0} {
    create_ip -name vio -vendor xilinx.com -library ip -module_name $name
    set ip [get_ips $name]
    set spec [list CONFIG.C_NUM_PROBE_IN [llength $widths] CONFIG.C_NUM_PROBE_OUT 0]
    set i 0
    foreach w $widths {lappend spec CONFIG.C_PROBE_IN${i}_WIDTH $w;incr i}
    set_property -dict $spec $ip
} else {
    if {[llength $ip]!=1||[get_property IS_LOCKED $ip]} {error "Live VIO missing or locked."}
    if {[get_property CONFIG.C_NUM_PROBE_IN $ip]!=[llength $widths]||[get_property CONFIG.C_NUM_PROBE_OUT $ip]!=0} {error "Live VIO shape mismatch."}
    set i 0
    foreach w $widths {
        if {[get_property CONFIG.C_PROBE_IN${i}_WIDTH $ip]!=$w} {error "Live VIO width mismatch: $i"}
        incr i
    }
}
generate_target all $ip
# Preserve the existing pinout pre-hook and all constraints.
set_property TOP sdi_rx_ddr_live_top $src
set_property GENERIC "MIG_RESET_ACTIVE_LOW=$low" $src
update_compile_order -fileset sources_1
puts "LIVE INSTALL COMPLETE. Previous combined top, source files and MIG are preserved."
puts "Reset synth_1 / impl_1, build, and review timing + DRC before programming."
