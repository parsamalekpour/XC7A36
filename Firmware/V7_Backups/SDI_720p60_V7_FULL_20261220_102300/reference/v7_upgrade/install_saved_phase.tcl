# Additive installation into the existing, working V6 Vivado project.
set root [file dirname [file normalize [info script]]]
proc v7_read {path} {set f [open $path r];set s [read $f];close $f;return $s}
proc v7_unique {name files} {
    set hits {}
    foreach f $files {if {[file tail $f] eq $name} {lappend hits $f}}
    if {[llength $hits]!=1} {error "Expected exactly one $name; found $hits"}
    return [lindex $hits 0]
}
proc v7_parse_seed {path} {
    if {![file isfile $path]} {error "No calibration file $path. Export the live V6 phase first."}
    set d {}
    foreach line [split [v7_read $path] \n] {
        set line [string trim $line]
        if {$line eq ""} {continue}
        if {![regexp {^([a-z_]+)=(.+)$} $line -> k val] || [dict exists $d $k]} {error "Invalid/duplicate calibration field: $line"}
        dict set d $k $val
    }
    if {![dict exists $d format] || [dict get $d format] ne "V6_720P60_PHASE_1"} {error "Invalid calibration format."}
    foreach k {selected_index phase_step pass_mask valid_mask qualified_status checked_line_delta live_switch_delta} {
        if {![dict exists $d $k] || ![regexp {^(0|[1-9][0-9]*)$} [dict get $d $k]]} {error "Invalid calibration field $k"}
    }
    set idx [dict get $d selected_index]
    if {$idx>20 || [dict get $d phase_step]!=$idx*16 || !([dict get $d pass_mask]&(1<<$idx)) || !([dict get $d valid_mask]&(1<<$idx)) || [dict get $d qualified_status] ni {1 2} || ![dict get $d checked_line_delta] || ![dict get $d live_switch_delta]} {error "Calibration values are inconsistent."}
    return $idx
}
set idx [v7_parse_seed [file join $root v6_phase_calibration.txt]]
set pr [current_project -quiet]
if {[llength $pr]!=1 || [get_property PART $pr] ne "xc7a35tcsg324-2"} {error "Open the working XC7A35T V6 project."}
set src [get_filesets sources_1]
if {[get_property TOP $src] ni {sdi_rx_ddr_live_mmcm_top sdi_rx_ddr_live_mmcm_v7_top}} {error "Expected V6 or previously installed V7 top."}
set files [get_files -quiet -of_objects $src]
foreach {base ref} {sdi_rx_ddr_live_mmcm_top.v v6_top.txt phase_scan.v v6_scanner.txt} {
    set orig [v7_unique $base $files]
    if {[string trim [v7_read $orig]] ne [string trim [v7_read [file join $root reference $ref]]]} {error "Existing $base differs from supplied V6 baseline. Do not overwrite custom RTL; send a copy for merging."}
}
foreach base {rx_link_guard_v6.v rx_mmcm_diag.v rx_direct_meter.v ddr_live_capture.v ddr_live_player.v live_frame_slots.v} {v7_unique $base $files}
foreach ipname {mig_7series_0 sdi_rx_scan_vio sdi_rx_mmcm_vio} {
    set ip [get_ips -quiet $ipname]
    if {[llength $ip]!=1 || [get_property IS_LOCKED $ip]} {error "Existing IP unavailable/locked: $ipname"}
}
foreach base {phase_scan_v7.v sdi_rx_ddr_live_mmcm_v7_top.v} {
    set path [file join $root $base]
    if {![file isfile $path]} {error "Missing $path"}
    foreach f $files {if {[file tail $f] eq $base && ![string equal -nocase [file normalize $f] [file normalize $path]]} {error "Duplicate V7 file $f"}}
}
foreach base {phase_scan_v7.v sdi_rx_ddr_live_mmcm_v7_top.v} {
    set path [file join $root $base]
    if {[llength [get_files -quiet $path]]==0} {add_files -fileset sources_1 $path}
}
set generics {}
foreach g [get_property GENERIC $src] {if {![string match BOOT_PHASE_INDEX=* $g]} {lappend generics $g}}
lappend generics BOOT_PHASE_INDEX=$idx
set_property TOP sdi_rx_ddr_live_mmcm_v7_top $src
set_property GENERIC $generics $src
update_compile_order -fileset sources_1
puts "V7 installed: BOOT_PHASE_INDEX=$idx (phase_step=[expr {$idx*16}]). Existing MIG/DDR/TX, VIO and XDC unchanged."
puts "Reset runs and rebuild. Review implemented timing before programming. Keep original V6 bit/ltx."
