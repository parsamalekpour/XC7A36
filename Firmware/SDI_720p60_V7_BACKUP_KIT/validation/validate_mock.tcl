set kit [file dirname [file dirname [file normalize [info script]]]]
set fd [file tempfile fixture];close $fd;file delete $fixture;file mkdir $fixture
set mock_project [file join $fixture test_project]
file mkdir $mock_project
source [file join $kit scripts backup_common.tcl]
file copy [file join $kit reference hdl] [file join $mock_project hdl]
file copy [file join $kit reference constraints] [file join $mock_project constraints]
foreach ip $v7bk::ips {
    file mkdir [file join $mock_project ip $ip]
    v7bk::write [file join $mock_project ip $ip ${ip}.xci] "fake $ip"
}
v7bk::write [file join $mock_project ip mig_7series_0 mig_a.prj] {<SysResetPolarity>ACTIVE LOW</SysResetPolarity>}
file mkdir [file join $mock_project run]
v7bk::write [file join $mock_project run sdi_rx_ddr_live_mmcm_v7_top.bit] fakebit
v7bk::write [file join $mock_project run debug_nets.ltx] fakeltx
v7bk::write [file join $mock_project test_project.xpr] fakexpr
file copy [file join $kit scripts check_all_pinout.tcl] [file join $mock_project check_all_pinout.tcl]
file copy [file join $kit scripts check_memory_pinout.tcl] [file join $mock_project check_memory_pinout.tcl]
set mock_open 1
set mock_path $mock_project
proc current_project {args} {if {$::mock_open} {return project};return {}}
proc version {args} {return 2024.1}
proc get_filesets {n} {return $n}
proc get_runs {args} {if {[llength $args]} {return [lindex $args end]};return {synth_1 impl_1}}
proc get_ips {args} {return [lindex $args end]}
proc get_files {args} {
    if {[lindex $args end] eq "sources_1"} {return [glob -directory [file join $::mock_path hdl] *.v]}
    return [glob -directory [file join $::mock_path constraints] *.xdc]
}
proc get_property {prop obj} {
    switch -- $prop {
        NAME {if {$obj eq "project"} {return test_project};return $obj}
        PART {return xc7a35tcsg324-2}
        TOP {return sdi_rx_ddr_live_mmcm_v7_top}
        DIRECTORY {if {$obj eq "project"} {return $::mock_path};return [file join $::mock_path run]}
        IP_DIR {return [file join $::mock_path ip $obj]}
        IP_FILE {return [file join $::mock_path ip $obj ${obj}.xci]}
        CONFIG.XML_INPUT_FILE {return mig_a.prj}
        IS_LOCKED {return 0}
        GENERIC {return {MIG_RESET_ACTIVE_LOW=1 RX_DIRECT_METER=0 BOOT_PHASE_INDEX=2}}
        XPM_LIBRARIES {return {XPM_FIFO XPM_CDC}}
        STRATEGY {return Default}
        STATUS {return {write_bitstream Complete!}}
        IPDEF {return xilinx.com:ip:mock:1.0}
        STEPS.WRITE_BITSTREAM.TCL.PRE {return [file join $::mock_path check_all_pinout.tcl]}
        default {error "Unexpected mock property: $prop $obj"}
    }
}
proc list_property {obj} {if {$obj eq "impl_1"} {return STEPS.WRITE_BITSTREAM.TCL.PRE};return {}}
proc write_project_tcl {args} {v7bk::write [lindex $args end] fake_settings}
proc archive_project {args} {v7bk::write [lindex $args end] fake_native_archive}
proc set_property {p v o} {set ::mock_hook $v}
proc update_compile_order {args} {}
proc open_project {path} {set ::mock_open 1;set ::mock_path [file dirname $path]}
rename exec real_exec
proc exec {args} {
    set ix [lsearch -exact $args -OutputZip]
    if {$ix>=0} {
        v7bk::write [lindex $args [expr {$ix+1}]] fake_zip
        return "MOCK ZIP created"
    }
    set ix [lsearch -exact $args -RestoreDir]
    if {$ix>=0} {
        file copy $::mock_project [lindex $args [expr {$ix+1}]]
        return "MOCK native archive restored"
    }
    error "Unexpected mock exec"
}
set ::v7_calibration_file [file join $fixture exported_phase.txt]
v7bk::write $::v7_calibration_file "format=V6_720P60_PHASE_1\nselected_index=2\nphase_step=32\npass_mask=4\nvalid_mask=4\nqualified_status=1\nchecked_line_delta=225000\nlive_switch_delta=150"
set ::v7_flash_image [file join $fixture flash v7_safe.mcs]
v7bk::write $::v7_flash_image fake_tested_mcs
v7bk::write [file rootname $::v7_flash_image].bit fake_tested_bit
v7bk::write [file join $fixture flash v7_flash.mcs] fake_other_mcs
set ::v7_backup_destination [file join $fixture backups]
source [file join $kit backup_v7.tcl]
set backups [glob -types d -directory $::v7_backup_destination SDI_720p60_V7_FULL_*]
if {[llength $backups]!=1} {error "expected exactly one backup: $backups"}
set backup [lindex $backups 0]
foreach target {firmware/sdi_rx_ddr_live_mmcm_v7_top.bit actual_sources/ip/mig_7series_0/mig_a.prj actual_sources/hdl/phase_scan_v7.v actual_sources/hdl/phase_scan.v calibration/v6_phase_calibration.txt calibration/seed.txt firmware/flash/known_good/v7_safe.mcs firmware/flash/known_good/v7_safe.bit firmware/flash/other_variants/v7_flash.mcs requirements.txt vivado_project.zip backup_manifest.tcl hooks/000/check_memory_pinout.tcl} {
    if {![file isfile [file join $backup $target]]} {error "Mock export missing $target"}
}
set ::mock_open 0
set ::v7_restore_destination [file join $fixture restored]
source [file join $backup restore_v7.tcl]
if {![v7bk::inside $::v7_restore_destination $::mock_hook]} {error "Hook not local: $::mock_hook"}
if {![file isfile [file join $::v7_restore_destination v7_backup_calibration v6_phase_calibration.txt]]} {error "Restored calibration not local"}
if {[v7bk::read [file join $::v7_restore_destination v7_backup_firmware flash known_good v7_safe.mcs]] ne "fake_tested_mcs\n"} {error "Restored known-good flash differs"}
if {![catch {v7bk::seed_from_generic {BOOT_PHASE_INDEX=21}}]} {error "Invalid seed accepted"}
v7bk::write [file join $fixture bad_cal.txt] "format=V6_720P60_PHASE_1\nselected_index=2\nphase_step=31\npass_mask=4\nvalid_mask=4\nqualified_status=1\nchecked_line_delta=225000\nlive_switch_delta=150"
if {![catch {v7bk::seed_from_file [file join $fixture bad_cal.txt]}]} {error "Invalid calibration accepted"}
puts "PASS: mocked Vivado backup and isolated restore including V7 calibration/generic, tested flash, required MIG and external hook files."
file delete -force $fixture
