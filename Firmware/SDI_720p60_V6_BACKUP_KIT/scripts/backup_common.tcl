# Helpers shared by the backup and restore scripts.
namespace eval v6bk {
    variable hdl {
        sdi_rx_ddr_live_mmcm_top.v rx_link_guard_v6.v rx_mmcm_diag.v rx_direct_meter.v
        ddr_live_capture.v ddr_live_player.v live_frame_slots.v crc18_split.v
        ddr_capture_arbiter.v hd_align20.v line_crc20.v rx_frame_packets.v rx_probe20.v
        phase_scan.v ddr_color_pattern.v sdi_hd_ddr_core.v tx_frame_unpack.v
    }
    variable xdc {
        common_board.xdc memory_board.xdc tx_clock.xdc tx_pins.xdc cdc_playback.xdc
        rx_capture.xdc rx_link_inputs.xdc
    }
    variable ips {
        mig_7series_0 sdi_ddr_status_vio sdi_ddr_mem_vio sdi_ddr_tx_vio
        sdi_rx_scan_vio sdi_rx_capture_vio sdi_live_slots_vio sdi_rx_mmcm_vio
    }
}
proc v6bk::unique {name files} {
    set hits {}
    foreach f $files {if {[string equal -nocase [file tail $f] $name]} {lappend hits $f}}
    if {[llength $hits]!=1} {error "Expected one $name; found $hits"}
    return [lindex $hits 0]
}
proc v6bk::copy {src dest} {
    if {![file isfile $src]} {error "Missing required file: $src"}
    file mkdir [file dirname $dest]
    file copy -force $src $dest
    if {[file size $src]!=[file size $dest]} {error "Copy size mismatch: $src"}
}
proc v6bk::read {path} {
    set fd [open $path r];set value [::read $fd];close $fd;return $value
}
proc v6bk::write {path value} {
    file mkdir [file dirname $path]
    set fd [open $path w];puts $fd $value;close $fd
}
proc v6bk::ip_file {ip} {
    set name [get_property NAME $ip]
    set dir [get_property IP_DIR $ip]
    set candidates {}
    if {![catch {set f [get_property IP_FILE $ip]}] && [file isfile $f]} {return [file normalize $f]}
    foreach ext {xci xcix} {
        set f [file join $dir ${name}.$ext]
        if {[file isfile $f]} {lappend candidates $f}
    }
    if {[llength $candidates]!=1} {error "Cannot identify customization file of $name in $dir"}
    return [file normalize [lindex $candidates 0]]
}
proc v6bk::mig_prj {ip} {
    set dir [get_property IP_DIR $ip]
    set path [get_property CONFIG.XML_INPUT_FILE $ip]
    if {[file pathtype $path] ne "absolute"} {set path [file join $dir $path]}
    if {![file isfile $path]} {error "Cannot find MIG configuration XML: $path"}
    return [file normalize $path]
}
proc v6bk::inside {base path} {
    set base [string tolower [file normalize $base]]
    set path [string tolower [file normalize $path]]
    return [expr {$path eq $base || [string first "${base}/" $path]==0}]
}
proc v6bk::write_manifest {path varval} {
    set fd [open $path w]
    puts $fd "# Generated project metadata. Restore script reads this file."
    foreach {var val} $varval {puts $fd [list set $var $val]}
    close $fd
}
proc v6bk::find_named {base name} {
    set found {}
    foreach p [glob -nocomplain -directory $base *] {
        if {[file isdirectory $p]} {
            foreach item [v6bk::find_named $p $name] {lappend found $item}
        } elseif {[string equal -nocase [file tail $p] $name]} {lappend found $p}
    }
    return $found
}
