# Open the working DDR3L bandwidth project before sourcing.
# No MIG customization, clock or pin changes to the DDR interface.
set sd_root [file dirname [file normalize [info script]]]
set sd_project [current_project -quiet]
if {[llength $sd_project]!=1} {error "Open the working DDR3L project (.xpr) first."}
if {[get_property PART $sd_project] ne "xc7a35tcsg324-2"} {error "Incorrect FPGA part."}
set sd_mig [get_ips -quiet mig_7series_0]
if {[llength $sd_mig]!=1} {error "Known working mig_7series_0 IP not found."}
if {[get_property IS_LOCKED $sd_mig]} {error "Existing MIG is locked; do not upgrade this project yet."}
set sd_xdcs [get_files -quiet -of_objects [get_filesets constrs_1]]
foreach n {common_board.xdc memory_board.xdc} {
    set hits 0
    foreach f $sd_xdcs {if {[file tail $f] eq $n} {incr hits}}
    if {$hits!=1} {error "Expected original DDR3L constraint file $n."}
}
set sd_prj [file join [get_property IP_DIR $sd_mig] [get_property CONFIG.XML_INPUT_FILE $sd_mig]]
if {![file isfile $sd_prj]} {error "MIG XML not found: $sd_prj"}
set sd_f [open $sd_prj r]
set sd_xml [read $sd_f]
close $sd_f
# Reject different native interface, memory geometry, refresh setup or clocking.
proc sd_require_xml {xml tag value} {
    set pattern [format {<%s>\s*%s\s*</%s>} $tag $value $tag]
    if {![regexp $pattern $xml]} {error "MIG $tag differs from expected $value. Do not change MIG; inspect settings."}
}
foreach {tag val} {
    ModuleName mig_7series_0
    SystemClock {No Buffer}
    ReferenceClock {No Buffer}
    MemoryDevice {DDR3_SDRAM/Components/MT41K512M8XX-107}
    TimePeriod 2500
    InputClkFreq 100
    PHYRatio 4:1
    DataWidth 8
    DeepMemory 1
    DataMask 1
    ECC Disabled
    Ordering Strict
    RowAddress 16
    ColAddress 10
    BankAddress 3
    UserMemoryAddressMap BANK_ROW_COLUMN
    MemoryVoltage {1\.35V}
    InternalVref 0
    PortInterface NATIVE
} {
    sd_require_xml $sd_xml $tag $val
}
if {![regexp {<emrCSSelection[^>]*>\s*Enable\s*</emrCSSelection>} $sd_xml]} {
    error "MIG chip select is not enabled."
}
if {![regexp {<mrBurstLength[^>]*>\s*8 - Fixed\s*</mrBurstLength>} $sd_xml]} {
    error "Expected fixed BL8."
}
if {![regexp {<SysResetPolarity>\s*ACTIVE (LOW|HIGH)\s*</SysResetPolarity>} $sd_xml -> sd_polarity]} {
    error "Cannot determine actual MIG reset polarity."
}
set sd_reset_low [expr {$sd_polarity eq "LOW"}]
puts "MIG reset ACTIVE $sd_polarity; wrapper will match."
puts "MIG preflight OK. Existing MIG IP will not be modified."

foreach n {ddr_color_pattern.v ddr_frame_player.v tx_frame_unpack.v sdi_hd_ddr_core.v sdi_ddr_top.v} {
    set path [file join $sd_root $n]
    if {![file isfile $path]} {error "Missing $path"}
    if {[llength [get_files -quiet $path]]==0} {add_files -fileset sources_1 $path}
}
foreach n {tx_clock.xdc tx_pins.xdc cdc_playback.xdc} {
    set path [file join $sd_root $n]
    if {![file isfile $path]} {error "Missing $path"}
    if {[llength [get_files -quiet $path]]==0} {add_files -fileset constrs_1 $path}
    set_property IS_ENABLED true [get_files $path]
}
# Inferred synchronizer register pin names exist in implemented netlist.
set_property USED_IN_SYNTHESIS false [get_files [file join $sd_root cdc_playback.xdc]]
set_property USED_IN_IMPLEMENTATION true [get_files [file join $sd_root cdc_playback.xdc]]
set_property PROCESSING_ORDER LATE [get_files [file join $sd_root cdc_playback.xdc]]
# Preserve any existing XPM libraries and add the FIFO macro library.
set libs [get_property XPM_LIBRARIES $sd_project]
if {[lsearch -exact $libs XPM_FIFO]<0} {
    lappend libs XPM_FIFO
    set_property XPM_LIBRARIES $libs $sd_project
}
proc sd_make_vio {name widths} {
    set ip [get_ips -quiet $name]
    if {[llength $ip]==0} {
        create_ip -name vio -vendor xilinx.com -library ip -module_name $name
        set ip [get_ips $name]
        set props [list CONFIG.C_NUM_PROBE_IN [llength $widths] CONFIG.C_NUM_PROBE_OUT 0]
        set i 0
        foreach width $widths {
            lappend props CONFIG.C_PROBE_IN${i}_WIDTH $width
            incr i
        }
        set_property -dict $props $ip
    } else {
        if {[get_property CONFIG.C_NUM_PROBE_IN $ip]!=[llength $widths] ||
            [get_property CONFIG.C_NUM_PROBE_OUT $ip]!=0} {error "Probe count mismatch on $name"}
        set i 0
        foreach width $widths {
            if {[get_property CONFIG.C_PROBE_IN${i}_WIDTH $ip]!=$width} {
                error "Probe width mismatch on $name input $i"
            }
            incr i
        }
    }
    generate_target all $ip
}

sd_make_vio sdi_ddr_status_vio {1 1 1 1 1 1 1 1 1 1 1 1 1}
sd_make_vio sdi_ddr_mem_vio {3 19 19 32 48 4 29 64 64 7 10}
sd_make_vio sdi_ddr_tx_vio {32 32 32 3 10 10 48}
set_property top sdi_ddr_top [get_filesets sources_1]
set_property generic "MIG_RESET_ACTIVE_LOW=$sd_reset_low" [get_filesets sources_1]
set_property STEPS.WRITE_BITSTREAM.TCL.PRE [file join $sd_root check_all_pinout.tcl] [get_runs impl_1]
update_compile_order -fileset sources_1
puts "UPGRADE COMPLETE: top=sdi_ddr_top, 720p60, packed active frame at DDR address 0."
puts "Run synthesis, implementation; review timing, CDC/DRCs, generate bitstream."
puts "Program new .bit and matching .ltx, then source [file join $sd_root read_playback.tcl]."
