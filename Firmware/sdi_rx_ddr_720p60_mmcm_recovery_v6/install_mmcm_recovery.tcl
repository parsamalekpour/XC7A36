# Additive installation for V5. No replacement of any existing source or IP.
set root [file dirname [file normalize [info script]]]
set project [current_project -quiet]
if {[llength $project]!=1} {error "Open the working V5 live project first."}
if {[get_property PART $project] ne "xc7a35tcsg324-2"} {error "Unexpected FPGA."}
set src [get_filesets sources_1]
set con [get_filesets constrs_1]
if {[get_property TOP $src] ni {sdi_rx_ddr_live_link_top sdi_rx_ddr_live_mmcm_top}} {error "Expected installed V5 live playback top."}
proc lg_unique {name files} {
    set hits {}
    foreach f $files {if {[file tail $f] eq $name} {lappend hits $f}}
    if {[llength $hits]!=1} {error "Expected one $name; found $hits"}
    return [lindex $hits 0]
}
proc lg_read {p} {set fd [open $p r];set s [read $fd];close $fd;return $s}
set files [get_files -quiet -of_objects $src]
set constraints [get_files -quiet -of_objects $con]
foreach n {sdi_rx_ddr_live_link_top.v rx_link_guard.v phase_scan.v ddr_live_capture.v ddr_live_player.v live_frame_slots.v ddr_capture_arbiter.v} {lg_unique $n $files}
set phase [lg_read [lg_unique phase_scan.v $files]]
foreach n {FAST_VERIFY cache_valid WARM_SCAN_LINES} {
    if {[string first $n $phase]<0} {error "Install V4 phase_scan.v first."}
}
foreach n {common_board.xdc memory_board.xdc tx_pins.xdc tx_clock.xdc cdc_playback.xdc rx_capture.xdc rx_link_inputs.xdc} {lg_unique $n $constraints}
set mig [get_ips -quiet mig_7series_0]
if {[llength $mig]!=1 || [get_property IS_LOCKED $mig]} {error "Working MIG unavailable or locked."}
foreach n {sdi_ddr_status_vio sdi_ddr_mem_vio sdi_ddr_tx_vio sdi_rx_scan_vio sdi_rx_capture_vio sdi_live_slots_vio sdi_rx_link_vio} {
    if {[llength [get_ips -quiet $n]]!=1} {error "Missing existing VIO $n."}
}
# Detect conflicting files before making changes.
foreach n {rx_link_guard_v6.v rx_mmcm_diag.v rx_direct_meter.v sdi_rx_ddr_live_mmcm_top.v} {
    set path [file join $root $n]
    if {![file isfile $path]} {error "Missing $path"}
    foreach f [concat $files $constraints] {
        if {[file tail $f] eq $n && ![string equal -nocase [file normalize $f] [file normalize $path]]} {
            error "Duplicate source: $f (do not mix patch directories)."
        }
    }
}
foreach n {rx_link_guard_v6.v rx_mmcm_diag.v rx_direct_meter.v sdi_rx_ddr_live_mmcm_top.v} {
    set path [file join $root $n]
    if {[llength [get_files -quiet $path]]==0} {add_files -fileset sources_1 $path}
}
# Reuse the V5 input pin constraints. No new clock-route waiver.
set_property IS_ENABLED true [get_files [lg_unique rx_link_inputs.xdc $constraints]]
set name sdi_rx_mmcm_vio
set widths {1 1 1 1 1 1 1 2 32 32 32 32 32 32 1 1 32 32 32 32 32 32 32 32 32 32 16 16 1 32}
set ip [get_ips -quiet $name]
if {[llength $ip]==0} {
    create_ip -name vio -vendor xilinx.com -library ip -module_name $name
    set ip [get_ips $name]
    set spec [list CONFIG.C_NUM_PROBE_IN [llength $widths] CONFIG.C_NUM_PROBE_OUT 2 CONFIG.C_PROBE_OUT0_WIDTH 1 CONFIG.C_PROBE_OUT1_WIDTH 1]
    set i 0
    foreach w $widths {lappend spec CONFIG.C_PROBE_IN${i}_WIDTH $w;incr i}
    set_property -dict $spec $ip
} else {
    if {[llength $ip]!=1 || [get_property IS_LOCKED $ip]} {error "Link VIO unavailable or locked."}
    if {[get_property CONFIG.C_NUM_PROBE_IN $ip]!=[llength $widths] || [get_property CONFIG.C_NUM_PROBE_OUT $ip]!=2 || [get_property CONFIG.C_PROBE_OUT0_WIDTH $ip]!=1 || [get_property CONFIG.C_PROBE_OUT1_WIDTH $ip]!=1} {error "Link VIO shape mismatch."}
    set i 0
    foreach w $widths {
        if {[get_property CONFIG.C_PROBE_IN${i}_WIDTH $ip]!=$w} {error "Link VIO input width mismatch: $i"}
        incr i
    }
}
# VIO output defaults zero; explicitly assign if the installed version exposes this property.
foreach n {0 1} {
    set prop CONFIG.C_PROBE_OUT${n}_INIT_VAL
    if {[lsearch -exact [list_property $ip] $prop]>=0} {set_property $prop 0x0 $ip}
}
generate_target all $ip
# Preserve the previous MIG reset generic and all timing constraints.
set_property TOP sdi_rx_ddr_live_mmcm_top $src
update_compile_order -fileset sources_1
puts "V6 installed. Original V5 top and files preserved. Rebuild and review setup, hold, DRC and CDC before programming."
