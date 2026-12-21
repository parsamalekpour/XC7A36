# Source from the EXTRACTED full dated backup, not the download kit.
# Creates a new directory, never overwrites the original.
set root [file dirname [file normalize [info script]]]
source [file join $root scripts backup_common.tcl]
if {[llength [current_project -quiet]]!=0} {error "Close the current project before restoring."}
if {![file isfile [file join $root backup_manifest.tcl]]} {error "Extract the full SDI_720p60_V7_FULL dated backup first."}
source [file join $root backup_manifest.tcl]
if {[version -short] ne $v7_saved_version} {error "Use original Vivado $v7_saved_version; currently [version -short]. Do not automatically upgrade MIG/IPs."}
if {![info exists ::v7_restore_destination]} {
    set ::v7_restore_destination [file join [file dirname $root] V7_Restored_[clock format [clock seconds] -format {%Y%m%d_%H%M%S}]]
}
set restore [file normalize $::v7_restore_destination]
if {[file exists $restore]} {error "Restore destination already exists: $restore"}
if {[v7bk::inside $root $restore]} {error "Restore outside the extracted backup folder."}
puts "Verifying checksums and extracting portable native project."
puts [exec powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File [file join $root scripts verify_extract.ps1] -BackupDir $root -RestoreDir $restore]
set xprs [v7bk::find_named $restore ${v7_saved_project_name}.xpr]
if {[llength $xprs]!=1} {error "Expected one restored project ${v7_saved_project_name}.xpr; found: $xprs"}
set xpr [lindex $xprs 0]
open_project $xpr
set p [current_project]
set src [get_filesets sources_1];set con [get_filesets constrs_1]
if {[get_property PART $p] ne $v7_saved_part || [get_property TOP $src] ne $v7_saved_top} {error "Restored FPGA part or design top differs."}
if {[get_property GENERIC $src] ne $v7_saved_generic} {error "Restored generic settings differ; do not program."}
if {[v7bk::seed_from_generic [get_property GENERIC $src]] != $v7_saved_seed || [v7bk::seed_from_file [file join $root calibration v6_phase_calibration.txt]] != $v7_saved_seed} {error "Restored phase/calibration mismatch."}
# Check the actual working V7 sources and all required IP configurations
# are present in the new native project, not the old upgrade directories.
set sources [get_files -quiet -of_objects $src]
set constraints [get_files -quiet -of_objects $con]
foreach n $v7bk::hdl {
    set f [v7bk::unique $n $sources]
    if {![file isfile $f] || ![v7bk::inside $restore $f]} {error "Nonportable HDL reference: $f"}
    if {[v7bk::read $f] ne [v7bk::read [file join $root actual_sources hdl $n]]} {error "Restored HDL differs from exported actual source: $n"}
}
foreach n $v7bk::xdc {
    set f [v7bk::unique $n $constraints]
    if {![file isfile $f] || ![v7bk::inside $restore $f]} {error "Nonportable XDC reference: $f"}
    if {[v7bk::read $f] ne [v7bk::read [file join $root actual_sources constraints $n]]} {error "Restored XDC differs from exported actual constraint: $n"}
}
foreach n $v7bk::ips {
    set ip [get_ips -quiet $n]
    if {[llength $ip]!=1 || [get_property IS_LOCKED $ip]} {error "Required IP missing or locked: $n"}
    set f [v7bk::ip_file $ip]
    if {![v7bk::inside $restore $f]} {error "Nonportable IP reference: $f"}
}
set migprj [v7bk::mig_prj [get_ips mig_7series_0]]
if {![v7bk::inside $restore $migprj]} {
    error "Native archive still references external MIG configuration: $migprj. Keep old project; inspect the saved actual_sources copy."
}
if {[v7bk::read $migprj] ne [v7bk::read [file join $root actual_sources ip mig_7series_0 $v7_saved_mig_filename]]} {error "Restored MIG configuration differs."}
# Native archive normally does not capture external pre/post hook files.
# Copy our exact saved hooks and dependent siblings INTO the restored
# project and rebind all run properties without changing hook contents.
set localdir [file dirname $xpr]
set hookdest [file join $localdir v7_backup_hooks]
if {[llength $v7_saved_hooks]>0} {
    file mkdir $hookdest
    foreach dir [glob -nocomplain -types d -directory [file join $root hooks] *] {
        set dst [file join $hookdest [file tail $dir]]
        if {[file exists $dst]} {error "Hook folder already exists in restored project: $dst"}
        file copy $dir $dst
    }
    foreach entry $v7_saved_hooks {
        lassign $entry rn prop relative
        set path [file join $hookdest [file tail [file dirname $relative]] [file tail $relative]]
        if {![file isfile $path]} {error "Restored hook missing: $path"}
        set run [get_runs -quiet $rn]
        if {[llength $run]!=1} {error "Restored run missing: $rn"}
        set_property $prop $path $run
    }
}
# Include the useful diagnostics locally so the original kit can be removed.
if {[file exists [file join $localdir v7_backup_tools]]} {error "Unexpected preexisting tools directory."}
file copy [file join $root scripts] [file join $localdir v7_backup_tools]
v7bk::copy [file join $root rebuild_v7.tcl] [file join $localdir rebuild_v7.tcl]
v7bk::copy [file join $root requirements.txt] [file join $localdir v7_backup_requirements.txt]
# Make the actual saved phase and firmware available locally as well.
if {[file exists [file join $localdir v7_backup_firmware]]} {error "Unexpected existing restored firmware directory."}
file copy [file join $root firmware] [file join $localdir v7_backup_firmware]
if {[file exists [file join $localdir v7_backup_calibration]]} {error "Unexpected existing restored calibration directory."}
file copy [file join $root calibration] [file join $localdir v7_backup_calibration]
update_compile_order -fileset sources_1
puts "RESTORE VERIFIED: $xpr"
puts "All required V7 source references and MIG XML are inside the restored directory."
puts "Run-hook paths rebound, rebuild tools copied locally. Review timing before programming a rebuilt bitstream."
puts "Saved calibration index=$v7_saved_seed; verified archive of user-selected MCS at [file join $root $v7_saved_flash_mcs]"
puts "Firmware and calibration additionally copied next to restored XPR."
