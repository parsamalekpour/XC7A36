# Run inside the actual completed V6 Vivado project. No synthesis, reset,
# program, or project modification. Creates a NEW dated backup.
set kit [file dirname [file normalize [info script]]]
source [file join $kit scripts backup_common.tcl]
set p [current_project -quiet]
if {[llength $p]!=1} {error "Open the working V6 Vivado project first."}
if {[get_property PART $p] ne "xc7a35tcsg324-2"} {error "Unexpected FPGA part."}
set src [get_filesets sources_1]
set con [get_filesets constrs_1]
if {[get_property TOP $src] ne "sdi_rx_ddr_live_mmcm_top"} {error "Expected the working V6 top."}
set name [get_property NAME $p]
set projectdir [file normalize [get_property DIRECTORY $p]]
set impl [get_runs impl_1]
set run_dir [file normalize [get_property DIRECTORY $impl]]
set run_status [get_property STATUS $impl]
if {![string match -nocase *write_bitstream*complete* $run_status]} {
    puts "WARNING: impl_1 status is '$run_status'. Verify that its existing bit/ltx are your tested V6 files."
}
set top [get_property TOP $src]
set bit [file join $run_dir ${top}.bit]
if {![file isfile $bit]} {
    set candidates [glob -nocomplain -directory $run_dir *.bit]
    if {[llength $candidates]!=1} {error "Generate the working V6 bitstream first; missing unique .bit in $run_dir"}
    set bit [lindex $candidates 0]
}
set ltx [glob -nocomplain -directory $run_dir *.ltx]
if {[llength $ltx]<1} {error "Matching debug .ltx missing in $run_dir. Export the working debug probes before backup."}
# Preflight the source files and actual IP customization.
set sources [get_files -quiet -of_objects $src]
set constraints [get_files -quiet -of_objects $con]
set selected_hdl {}
set selected_xdc {}
foreach n $v6bk::hdl {lappend selected_hdl [v6bk::unique $n $sources]}
foreach n $v6bk::xdc {lappend selected_xdc [v6bk::unique $n $constraints]}
set selected_ips {}
foreach n $v6bk::ips {
    set ip [get_ips -quiet $n]
    if {[llength $ip]!=1} {error "Required IP missing: $n"}
    if {[get_property IS_LOCKED $ip]} {error "IP is locked: $n. Use the original Vivado version."}
    lappend selected_ips [list $n [v6bk::ip_file $ip]]
}
set mig [get_ips mig_7series_0]
set mig_prj [v6bk::mig_prj $mig]
set xml [v6bk::read $mig_prj]
if {![regexp {<SysResetPolarity>\s*ACTIVE (LOW|HIGH)\s*</SysResetPolarity>} $xml -> polarity]} {error "Cannot identify saved MIG reset polarity."}
# Ensure user-selected path is outside the open project.
if {![info exists ::v6_backup_destination]} {
    set ::v6_backup_destination [file join [file dirname $kit] V6_Backups]
}
set dest [file normalize $::v6_backup_destination]
if {[v6bk::inside $projectdir $dest]} {error "Backup destination must be outside the open project directory."}
file mkdir $dest
set stamp [clock format [clock seconds] -format {%Y%m%d_%H%M%S}]
set tag SDI_720p60_V6_FULL_$stamp
set out [file join $dest $tag]
set zip [file join $dest $tag.zip]
if {[file exists $out] || [file exists $zip]} {error "Backup path already exists; retry after a second."}
file mkdir $out
puts "Creating independent V6 backup at $out"
# Keep the delivered restore tools, diagnostics, and board requirements.
foreach d {scripts reference} {file copy [file join $kit $d] [file join $out $d]}
v6bk::copy [file join $kit README_START_HERE.txt] [file join $out README_START_HERE.txt]
v6bk::copy [file join $kit backup_v6.tcl] [file join $out backup_v6.tcl]
v6bk::copy [file join $kit restore_v6.tcl] [file join $out restore_v6.tcl]
v6bk::copy [file join $kit rebuild_v6.tcl] [file join $out rebuild_v6.tcl]
# Save the actual project sources (not merely the reference kit sources).
set manifest "File\tOriginal source location\n"
foreach f $selected_hdl {
    set relative [file join actual_sources hdl [file tail $f]]
    v6bk::copy $f [file join $out $relative]
    append manifest "$relative\t[file normalize $f]\n"
}
foreach f $selected_xdc {
    set relative [file join actual_sources constraints [file tail $f]]
    v6bk::copy $f [file join $out $relative]
    append manifest "$relative\t[file normalize $f]\n"
}
foreach entry $selected_ips {
    lassign $entry n f
    set relative [file join actual_sources ip $n [file tail $f]]
    v6bk::copy $f [file join $out $relative]
    append manifest "$relative\t[file normalize $f]\n"
}
v6bk::copy $mig_prj [file join $out actual_sources ip mig_7series_0 [file tail $mig_prj]]
append manifest "actual_sources/ip/mig_7series_0/[file tail $mig_prj]\t$mig_prj\n"
v6bk::write [file join $out source_manifest.tsv] $manifest
# Preserve the tested output binary and debug probes separately.
v6bk::copy $bit [file join $out firmware [file tail $bit]]
foreach f $ltx {v6bk::copy $f [file join $out firmware [file tail $f]]}
foreach pattern {*.bin *.mcs *.prm} {
    foreach f [glob -nocomplain -directory $run_dir $pattern] {v6bk::copy $f [file join $out firmware [file tail $f]]}
}
# Native archive normally omits external run hooks if not project sources.
# Save each configured hook and sibling helper Tcl files; do not mutate
# the original project just to make archive_project include them.
set hooks {}
set hidx 0
foreach run [get_runs] {
    set rn [get_property NAME $run]
    foreach prop [list_property $run] {
        if {![regexp -nocase {^STEPS\..+\.TCL\.(PRE|POST)$} $prop]} {continue}
        set f [get_property $prop $run]
        if {$f eq ""} {continue}
        if {[file pathtype $f] ne "absolute"} {set f [file join $projectdir $f]}
        if {![file isfile $f]} {error "Run hook missing: $rn $prop $f"}
        set sub [file join hooks [format %03d $hidx]]
        incr hidx
        set relative [file join $sub [file tail $f]]
        v6bk::copy $f [file join $out $relative]
        foreach sibling [glob -nocomplain -directory [file dirname $f] *.tcl] {
            v6bk::copy $sibling [file join $out $sub [file tail $sibling]]
        }
        if {[file tail $f] eq "check_all_pinout.tcl" && ![file isfile [file join $out $sub check_memory_pinout.tcl]]} {
            error "Missing memory-pinout helper for the bitstream pre-hook."
        }
        lappend hooks [list $rn $prop $relative]
    }
}
# Record real tool version and settings; the XPR is the rebuild authority.
set vv [version -short]
set txt "SDI 720p60 V6 working-project backup\nCreated: [clock format [clock seconds]]\nVivado: $vv\nProject: $name\nFPGA: [get_property PART $p]\nTop: $top\nGenerics: [get_property GENERIC $src]\nXPM libraries: [get_property XPM_LIBRARIES $p]\nMIG reset ACTIVE $polarity\nMIG XML: [file tail $mig_prj]\nImplementation status: [get_property STATUS $impl]\nSource project: $projectdir\n"
foreach run [get_runs] {
    append txt "Run [get_property NAME $run]: [get_property STRATEGY $run] | [get_property STATUS $run]\n"
}
foreach n $v6bk::ips {
    set ip [get_ips $n]
    set definition "unknown"
    catch {set definition [get_property IPDEF $ip]}
    append txt "IP $n: $definition\n"
}
append txt "\nUse this exact Vivado release and Artix-7 device support.\n"
v6bk::write [file join $out requirements.txt] $txt
v6bk::write_manifest [file join $out backup_manifest.tcl] [list \
    v6_saved_version $vv v6_saved_project_name $name v6_saved_part [get_property PART $p] \
    v6_saved_top $top v6_saved_generic [get_property GENERIC $src] \
    v6_saved_mig_filename [file tail $mig_prj] v6_saved_hooks $hooks]
# Export original project settings for inspection only; its source paths
# may point to the original project. For a portable rebuild use archive.
write_project_tcl -all_properties [file join $out original_project_settings.tcl]
# Copy existing reports if present, plus physical run outputs in archive.
foreach f [glob -nocomplain -directory $run_dir *.rpt] {
    v6bk::copy $f [file join $out reports [file tail $f]]
}
set reportdir [file join [file dirname $kit] sdi_rx_ddr_720p60_mmcm_recovery_v6 timing_reports]
if {[file isdirectory $reportdir]} {
    foreach f [glob -nocomplain -directory $reportdir *.txt] {
        v6bk::copy $f [file join $out reports v6_check_timing [file tail $f]]
    }
}
puts "Creating native Vivado archive (including implementation results). This may take several minutes."
set temp [file join $dest v6tmp_$stamp]
if {[file exists $temp]} {error "Temporary archive directory already exists."}
set native [file join $out vivado_project.zip]
archive_project -temp_dir $temp -include_config_settings -include_local_ip_cache $native
if {![file isfile $native] || [file size $native]==0} {error "Native archive missing or empty. Backup is incomplete."}
# The native archive is already a ZIP. Final packaging also computes SHA256
# hashes and verifies the outer ZIP entries. Leave the staging directory
# intact so a packaging failure never deletes the collected files.
puts "Packaging full backup and calculating SHA256 checksums..."
if {[catch {
    exec powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File [file join $out scripts pack_backup.ps1] -InputDir $out -OutputZip $zip
} result]} {
    puts "Packaging failed: $result"
    error "Native archive and files retained at $out; zip that folder manually after checking the contents."
}
if {![file isfile $zip] || [file size $zip]==0} {error "Final ZIP missing."}
puts $result
puts "BACKUP COMPLETE: $zip"
puts "Keep this ZIP and its .sha256 sidecar on a separate disk. Verify restoration in a new directory before deleting any old project."
