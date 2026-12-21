# Mock Vivado Tcl commands to test the upgrade and read scripts.
set root [file dirname [file normalize [info script]]]
set temp [file join $root .mock_mig]
file mkdir $temp
set project_file [file join $temp mig_a.prj]
proc fixture {polarity ordering} {
    set f [open $::project_file w]
    puts $f "<Project>"
    foreach {tag value} {
        ModuleName mig_7series_0 SystemClock {No Buffer}
        ReferenceClock {No Buffer} MemoryDevice DDR3_SDRAM/Components/MT41K512M8XX-107
        TimePeriod 2500 InputClkFreq 100 PHYRatio 4:1 DataWidth 8 DeepMemory 1
        DataMask 1 ECC Disabled RowAddress 16 ColAddress 10 BankAddress 3
        UserMemoryAddressMap BANK_ROW_COLUMN MemoryVoltage 1.35V InternalVref 0 PortInterface NATIVE
    } {puts $f "<$tag>$value</$tag>"}
    puts $f "<Ordering>$ordering</Ordering>"
    puts $f "<SysResetPolarity>ACTIVE $polarity</SysResetPolarity>"
    puts $f {<emrCSSelection name="Controller Chip Select Pin">Enable</emrCSSelection>}
    puts $f {<mrBurstLength name="Burst Length">8 - Fixed</mrBurstLength>}
    puts $f "</Project>";close $f
}
array set props {PART,project xc7a35tcsg324-2 IS_LOCKED,mig_7series_0 0 CONFIG.XML_INPUT_FILE,mig_7series_0 mig_a.prj XPM_LIBRARIES,project {XPM_CDC XPM_MEMORY}}
set props(IP_DIR,mig_7series_0) $temp
set ips {mig_7series_0};set files {}
proc current_project {args} {return project}
proc get_ips {args} {set n [lindex $args end];return [lsearch -all -inline -exact $::ips $n]}
proc get_filesets {x} {return $x}
proc get_runs {x} {return $x}
proc get_files {args} {
    if {[lindex $args end] eq "constrs_1"} {return {C:/old/common_board.xdc C:/old/memory_board.xdc}}
    return [lsearch -all -inline -exact $::files [lindex $args end]]
}
proc add_files {args} {lappend ::files [lindex $args end]}
proc create_ip {args} {lappend ::ips [lindex $args end]}
proc generate_target {args} {}
proc update_compile_order {args} {}
proc get_property {name obj} {return $::props($name,$obj)}
proc set_property {args} {
    if {[lindex $args 0] eq "-dict"} {
        foreach {k v} [lindex $args 1] {set ::props($k,[lindex $args 2]) $v}
    } else {lassign $args k v obj;set ::props($k,$obj) $v}
}
fixture LOW Strict
source [file join $root upgrade_project.tcl]
if {$props(generic,sources_1) ne "MIG_RESET_ACTIVE_LOW=1"||$props(top,sources_1) ne "sdi_ddr_top"} {error "Wrong top/reset"}
if {$props(XPM_LIBRARIES,project) ne "XPM_CDC XPM_MEMORY XPM_FIFO"} {error "XPM libs not preserved"}
foreach {ip width} {sdi_ddr_status_vio 13 sdi_ddr_mem_vio 11 sdi_ddr_tx_vio 7} {
    if {$props(CONFIG.C_NUM_PROBE_IN,$ip)!=$width} {error "Probe-count mismatch"}
}
fixture HIGH Strict
source [file join $root upgrade_project.tcl]
if {$props(generic,sources_1) ne "MIG_RESET_ACTIVE_LOW=0"||[llength $files]!=8} {error "Wrong reset or duplicate files"}
fixture LOW Normal
if {![catch {source [file join $root upgrade_project.tcl]} err]||![string match *Ordering* $err]} {error "Unsafe MIG accepted"}
file delete -force $temp
puts "PASS: mock Vivado upgrade, both reset polarities, strict ordering, XPM libraries, idempotent files."

set a {core_ref_locked ui_alive calib_ok ui_reset_active ram_verified ram_fail tx_mmcm_ok tx_alive tx_ready_status serializer_lock playback_active tx_fail run_interrupted}
set b {mem_state frame_written init_checked ram_read_frames play_bursts mem_error_code bad_address bad_expected bad_actual pending_reads fifo_wr_level}
set c {tx_frames played_frames tx_underruns tx_fault_code fifo_rd_level min_fifo_level played_words}
proc get_hw_vios {} {return {status mem tx}}
proc get_hw_probes {args} {
    switch [lindex $args end] {status {return $::a} mem {return $::b} tx {return $::c}}
}
proc refresh_hw_vio {v} {}
foreach name [concat $a $b $c] {set props(NAME,$name) $name;set props(INPUT_VALUE,$name) 0}
set props(INSTANCE_NAME,status) u_status_vio
set props(INSTANCE_NAME,mem) u_mem_vio
set props(INSTANCE_NAME,tx) u_tx_vio
foreach name {core_ref_locked ui_alive calib_ok ram_verified tx_mmcm_ok tx_alive tx_ready_status serializer_lock playback_active} {set props(INPUT_VALUE,$name) 1}
foreach {name val} {mem_state 3 frame_written 46500 init_checked 46500 ram_read_frames 5 played_frames 4 tx_frames 6 fifo_rd_level 1b0 min_fifo_level 1a0 played_words 708000} {set props(INPUT_VALUE,$name) $val}
source [file join $root read_playback.tcl]
if {[dict get $SM frame_written]!=288000||[dict get $SM init_checked]!=288000||[dict get $ST played_frames]!=4} {error "Wrong VIO decode"}
puts "PASS: Tcl VIO report parsing."
