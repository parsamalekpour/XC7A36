# Source from the EXTRACTED full dated backup, not the download kit.
# Creates a new directory, never overwrites the original.
set root [file dirname [file normalize [info script]]]
source [file join $root scripts backup_common.tcl]
if {[llength [current_project -quiet]]!=0} {error "Close the current project before restoring."}
if {![file isfile [file join $root backup_manifest.tcl]]} {error "Extract the full SDI_720p60_V6_FULL dated backup first."}
source [file join $root backup_manifest.tcl]
if {[version -short] ne $v6_saved_version} {error "Use original Vivado $v6_saved_version; currently [version -short]. Do not automatically upgrade MIG/IPs."}
if {![info exists ::v6_restore_destination]} {
    set ::v6_restore_destination [file join [file dirname $root] V6_Restored_[clock format [clock seconds] -format {%Y%m%d_%H%M%S}]]
}
set restore [file normalize $::v6_restore_destination]
if {[file exists $restore]} {error "Restore destination already exists: $restore"}
if {[v6bk::inside $root $restore]} {error "Restore outside the extracted backup folder."}
puts "Verifying checksums and extracting portable native project."
puts [exec powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File [file join $root scripts verify_extract.ps1] -BackupDir $root -RestoreDir $restore]
set xprs [v6bk::find_named $restore ${v6_saved_project_name}.xpr]
if {[llength $xprs]!=1} {error "Expected one restored project ${v6_saved_project_name}.xpr; found: $xprs"}
set xpr [lindex $xprs 0]
open_project $xpr
set p [current_project]
set src [get_filesets sources_1];set con [get_filesets constrs_1]
if {[get_property PART $p] ne $v6_saved_part || [get_property TOP $src] ne $v6_saved_top} {error "Restored FPGA part or design top differs."}
if {[get_property GENERIC $src] ne $v6_saved_generic} {error "Restored generic settings differ; do not program."}
# Check the actual working V6 sources and all required IP configurations
# are present in the new native project, not the old upgrade directories.
set sources [get_files -quiet -of_objects $src]
set constraints [get_files -quiet -of_objects $con]
foreach n $v6bk::hdl {
    set f [v6bk::unique $n $sources]
    if {![file isfile $f] || ![v6bk::inside $restore $f]} {error "Nonportable HDL reference: $f"}
    if {[v6bk::read $f] ne [v6bk::read [file join $root actual_sources hdl $n]]} {error "Restored HDL differs from exported actual source: $n"}
}
foreach n $v6bk::xdc {
    set f [v6bk::unique $n $constraints]
    if {![file isfile $f] || ![v6bk::inside $restore $f]} {error "Nonportable XDC reference: $f"}
    if {[v6bk::read $f] ne [v6bk::read [file join $root actual_sources constraints $n]]} {error "Restored XDC differs from exported actual constraint: $n"}
}
foreach n $v6bk::ips {
    set ip [get_ips -quiet $n]
    if {[llength $ip]!=1 || [get_property IS_LOCKED $ip]} {error "Required IP missing or locked: $n"}
    set f [v6bk::ip_file $ip]
    if {![v6bk::inside $restore $f]} {error "Nonportable IP reference: $f"}
}
set migprj [v6bk::mig_prj [get_ips mig_7series_0]]
if {![v6bk::inside $restore $migprj]} {
    error "Native archive still references external MIG configuration: $migprj. Keep old project; inspect the saved actual_sources copy."
}
if {[v6bk::read $migprj] ne [v6bk::read [file join $root actual_sources ip mig_7series_0 $v6_saved_mig_filename]]} {error "Restored MIG configuration differs."}
# Native archive normally does not capture external pre/post hook files.
# Copy our exact saved hooks and dependent siblings INTO the restored
# project and rebind all run properties without changing hook contents.
set localdir [file dirname $xpr]
set hookdest [file join $localdir v6_backup_hooks]
if {[llength $v6_saved_hooks]>0} {
    file mkdir $hookdest
    foreach dir [glob -nocomplain -types d -directory [file join $root hooks] *] {
        set dst [file join $hookdest [file tail $dir]]
        if {[file exists $dst]} {error "Hook folder already exists in restored project: $dst"}
        file copy $dir $dst
    }
    foreach entry $v6_saved_hooks {
        lassign $entry rn prop relative
        set path [file join $hookdest [file tail [file dirname $relative]] [file tail $relative]]
        if {![file isfile $path]} {error "Restored hook missing: $path"}
        set run [get_runs -quiet $rn]
        if {[llength $run]!=1} {error "Restored run missing: $rn"}
        set_property $prop $path $run
    }
}
# Include the useful diagnostics locally so the original kit can be removed.
if {[file exists [file join $localdir v6_backup_tools]]} {error "Unexpected preexisting tools directory."}
file copy [file join $root scripts] [file join $localdir v6_backup_tools]
v6bk::copy [file join $root rebuild_v6.tcl] [file join $localdir rebuild_v6.tcl]
v6bk::copy [file join $root requirements.txt] [file join $localdir v6_backup_requirements.txt]
update_compile_order -fileset sources_1
puts "RESTORE VERIFIED: $xpr"
puts "All required V6 source references and MIG XML are inside the restored directory."
puts "Run-hook paths rebound, rebuild tools copied locally. Review timing before programming a rebuilt bitstream."
puts "Original tested binary/probes remain in [file join $root firmware]"
