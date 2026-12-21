# Mocks only: run tclsh validate_tcl.tcl for install/report parsing.
set root [file dirname [file normalize [info script]]]
set temp [file join $root .mock]
file mkdir $temp
set oldsrc {};set oldcon {}
foreach n {sdi_rx_ddr_top.v phase_scan.v hd_align20.v crc18_split.v line_crc20.v rx_probe20.v rx_frame_packets.v ddr_capture.v ddr_capture_arbiter.v ddr_frame_player.v ddr_color_pattern.v sdi_hd_ddr_core.v tx_frame_unpack.v} {
    set path [file join $temp $n];set f [open $path w];puts $f {p2_error EARLY_CLEAN_POINTS lock_loss_seen};close $f;lappend oldsrc $path
}
foreach n {common_board.xdc memory_board.xdc tx_pins.xdc tx_clock.xdc cdc_playback.xdc rx_capture.xdc} {
    set path [file join $temp $n];set f [open $path w];puts $f {-datapath_only};close $f;lappend oldcon $path
}
proc fixture {polarity ordering} {
    set f [open [file join $::temp mig_a.prj] w]
    foreach {tag value} {MemoryDevice {DDR3_SDRAM/Components/MT41K512M8XX-107} SystemClock {No Buffer} ReferenceClock {No Buffer} TimePeriod 2500 InputClkFreq 100 PHYRatio 4:1 DataWidth 8 DataMask 1 ECC Disabled RowAddress 16 ColAddress 10 BankAddress 3 PortInterface NATIVE} {puts $f "<$tag>$value</$tag>"}
    puts $f "<Ordering>$ordering</Ordering>";puts $f "<SysResetPolarity>ACTIVE $polarity</SysResetPolarity>";close $f
}
array set props {PART,project xc7a35tcsg324-2 IS_LOCKED,mig_7series_0 0 CONFIG.XML_INPUT_FILE,mig_7series_0 mig_a.prj XPM_LIBRARIES,project {XPM_FIFO} TOP,sources_1 sdi_rx_ddr_top}
set props(IP_DIR,mig_7series_0) $temp
set ips {mig_7series_0 sdi_ddr_status_vio sdi_ddr_mem_vio sdi_ddr_tx_vio sdi_rx_scan_vio sdi_rx_capture_vio}
proc current_project {args} {return project}
proc get_ips {args} {return [lsearch -all -inline -exact $::ips [lindex $args end]]}
proc get_filesets {x} {return $x}
proc get_runs {x} {return $x}
proc get_files {args} {
    set last [lindex $args end]
    if {$last eq "sources_1"} {return $::oldsrc}
    if {$last eq "constrs_1"} {return $::oldcon}
    return [lsearch -all -inline -exact [concat $::oldsrc $::oldcon] $last]
}
proc add_files {args} {if {[lindex $args 1] eq "sources_1"} {lappend ::oldsrc [lindex $args end]} else {lappend ::oldcon [lindex $args end]}}
proc create_ip {args} {set name [lindex $args end];lappend ::ips $name;set ::props(IS_LOCKED,$name) 0}
proc generate_target {args} {}
proc update_compile_order {args} {}
proc get_property {name obj} {if {$name eq "TOP"&&[info exists ::props(top,$obj)]} {return $::props(top,$obj)};return $::props($name,$obj)}
proc set_property {args} {
    if {[lindex $args 0] eq "-dict"} {foreach {k v} [lindex $args 1] {set ::props($k,[lindex $args 2]) $v}} else {lassign $args k v obj;set ::props($k,$obj) $v}
}
fixture LOW Strict
source [file join $root install_live.tcl]
if {$props(TOP,sources_1) ne "sdi_rx_ddr_live_top"||$props(GENERIC,sources_1) ne "MIG_RESET_ACTIVE_LOW=1"||[llength $oldsrc]!=17||[llength $oldcon]!=6} {error "Live install mismatch"}
if {$props(CONFIG.C_NUM_PROBE_IN,sdi_live_slots_vio)!=11} {error "Live VIO mismatch"}
fixture HIGH Strict
source [file join $root install_live.tcl]
if {$props(GENERIC,sources_1) ne "MIG_RESET_ACTIVE_LOW=0"||[llength $oldsrc]!=17} {error "Repeat install mismatch"}
fixture LOW Normal
if {![catch {source [file join $root install_live.tcl]} err]||![string match *Ordering* $err]} {error "Incorrect ordering accepted"}
fixture LOW Strict
set ph [lsearch -inline -glob $oldsrc */phase_scan.v]
set fd [open $ph w];puts $fd OLD;close $fd
if {![catch {source [file join $root install_live.tcl]} err]||![string match {*phase guard V3*} $err]} {error "Old phase accepted"}
set fd [open $ph w];puts $fd {EARLY_CLEAN_POINTS lock_loss_seen};close $fd
source [file join $root revert_live.tcl]
if {$props(TOP,sources_1) ne "sdi_rx_ddr_top"} {error "Revert mismatch"}
file delete -force $temp
puts "PASS: mocked install/reinstall/revert, V3 preflight, MIG reset polarity, strict ordering, VIO widths."
set a {core_ref_locked ui_alive calib_ok ui_reset_active ram_verified ram_fail tx_mmcm_ok tx_alive tx_ready_status serializer_lock playback_active tx_fail run_interrupted}
set b {mem_state frame_written init_checked ram_read_frames play_bursts mem_error_code bad_address bad_expected bad_actual pending_reads fifo_wr_level}
set c {tx_frames played_frames tx_underruns tx_fault_code fifo_rd_level min_fifo_level played_words}
set d {scan_state selected_index phase_step valid_mask pass_mask lines_checked y_crc_errors c_crc_errors crc_bad_lines framing_errors status_flags qualified_status}
set e {capture_state capture_attempts capture_verified capture_rejected capture_ram_errors capture_protocol_errors capture_last_reject capture_written capture_checked capture_write_digest capture_read_digest capture_valid capture_fifo_level arb_pending arb_error capture_fifo_fault}
set f {play_bank capture_bank free_bank pending_bank pending_valid owner_error published_frames superseded_frames live_switches live_read_frames repeat_frames}
proc get_hw_vios {} {return {a b c d e f}}
proc get_hw_probes {args} {return [set ::[lindex $args end]]}
proc refresh_hw_vio {v} {}
foreach n [concat $a $b $c $d $e $f] {set props(NAME,$n) $n;set props(INPUT_VALUE,$n) 0}
foreach n {core_ref_locked ui_alive calib_ok ram_verified tx_mmcm_ok tx_alive tx_ready_status serializer_lock playback_active capture_verified capture_valid} {set props(INPUT_VALUE,$n) 1}
foreach {n val} {mem_state 3 frame_written 46500 init_checked 46500 played_frames 10 scan_state 9 capture_attempts A capture_written 46500 capture_checked 46500 capture_write_digest abcdef1234567890 capture_read_digest abcdef1234567890 play_bank 2 capture_bank 1 free_bank 1 published_frames 1 live_switches 1 live_read_frames 1} {set props(INPUT_VALUE,$n) $val}
source [file join $root read_live_status.tcl]
if {[dict get $CAP capture_written]!=288000||[dict get $CAP capture_verified]!=1||[dict get $RX scan_state]!=9||[dict get $LV play_bank]!=2||[dict get $LV live_switches]!=1} {error "Capture decoding mismatch"}
puts "PASS: mocked live status report."
