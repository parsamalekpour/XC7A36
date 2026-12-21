# A Tcl-only mock for project upgrade and hardware reports.
# No calls go to Vivado on the development machine.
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
array set props {PART,project xc7a35tcsg324-2 IS_LOCKED,mig_7series_0 0 CONFIG.XML_INPUT_FILE,mig_7series_0 mig_a.prj}
set props(IP_DIR,mig_7series_0) $temp
set ips {mig_7series_0}; set files {}
proc current_project {args} {return project}
proc get_ips {args} {set n [lindex $args end]; return [lsearch -all -inline -exact $::ips $n]}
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
    } else {
        lassign $args k v obj
        set ::props($k,$obj) $v
    }
}
fixture LOW Strict
source [file join $root upgrade_project.tcl]
if {$props(generic,sources_1) ne "REGION_BURST_BITS=26 CHUNK_BITS=7 MIG_RESET_ACTIVE_LOW=1"} {error "wrong defaults"}
if {$props(top,sources_1) ne "ddr_bw_top"} {error "wrong top"}
if {$props(CONFIG.C_NUM_PROBE_IN,ram_bw_vio)!=15 || $props(CONFIG.C_NUM_PROBE_IN,ram_bw_status_vio)!=8} {error "wrong widths"}
fixture HIGH Strict
source [file join $root upgrade_project.tcl]
if {![string match *MIG_RESET_ACTIVE_LOW=0 $props(generic,sources_1)] || [llength $files]!=2} {error "wrong reset or duplicate files"}
fixture LOW Normal
if {![catch {source [file join $root upgrade_project.tcl]} err] || ![string match *Ordering* $err]} {error "MIG ordering validation failed"}
file delete -force $temp
puts "PASS: upgrade Tcl mocked LOW/HIGH/reset and rejects invalid settings."

# Fake actual VIO readings, with full size and known precise rates:
# 2^26 transfers over 2^27 ticks = 400 MB/s combined.
set a {core_ref_locked ui_alive calib_ok ram_pass ram_fail run_interrupted sys_reset_released ui_reset_active}
set b {test_state mixed_sweeps fill_cycles verify_cycles mixed_cycles worst_mixed_cycles written_bursts checked_bursts error_code bad_address bad_expected bad_actual region_bursts mixed_read_half pending_reads}
proc get_hw_vios {} {return {status traffic}}
proc get_hw_probes {args} {
    if {[lindex $args end] eq "status"} {return $::a}
    return $::b
}
proc refresh_hw_vio {v} {}
foreach name [concat $a $b] {set props(NAME,$name) $name;set props(INPUT_VALUE,$name) 0}
set props(INSTANCE_NAME,status) u_status_vio
set props(INSTANCE_NAME,traffic) u_bw_vio
foreach name {core_ref_locked ui_alive calib_ok ram_pass sys_reset_released} {set props(INPUT_VALUE,$name) 1}
foreach {name value} {
    test_state 3 mixed_sweeps 5 fill_cycles 5000000 verify_cycles 5000000 mixed_cycles 8000000
    worst_mixed_cycles 8000000 region_bursts 4000000
} {set props(INPUT_VALUE,$name) $value}
source [file join $root read_bandwidth.tcl]
if {abs($worst-400.0)>0.001 || abs($each-200.0)>0.001} {error "Wrong MB/s calculation"}
puts "PASS: read/report Tcl mock."
