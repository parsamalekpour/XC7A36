# Open the already working ddr3l_ram_test Vivado project first.
# Adds a new top and VIOs; does not recustomize or replace the MIG.
set bw_root [file dirname [file normalize [info script]]]
if {![info exists ::bw_region_bits]} {set ::bw_region_bits 26}
if {![info exists ::bw_chunk_bits]} {set ::bw_chunk_bits 7}
if {![string is integer -strict $::bw_region_bits] || $::bw_region_bits<10 || $::bw_region_bits>26} {
    error "bw_region_bits must be 10..26 (26=512 MiB)."
}
if {![string is integer -strict $::bw_chunk_bits] || $::bw_chunk_bits<2 || $::bw_chunk_bits>10 ||
    $::bw_chunk_bits >= $::bw_region_bits} {
    error "bw_chunk_bits must be 2..10 and smaller than bw_region_bits."
}
set bw_project [current_project -quiet]
if {[llength $bw_project]!=1} {error "Open the working DDR3L project (.xpr) first."}
if {[get_property PART $bw_project] ne "xc7a35tcsg324-2"} {error "Incorrect FPGA part."}
set bw_mig [get_ips -quiet mig_7series_0]
if {[llength $bw_mig]!=1} {error "Known working mig_7series_0 IP not found."}
if {[get_property IS_LOCKED $bw_mig]} {error "Existing MIG is locked; do not upgrade this project yet."}
set bw_xdcs [get_files -quiet -of_objects [get_filesets constrs_1]]
foreach n {common_board.xdc memory_board.xdc} {
    set hits 0
    foreach f $bw_xdcs {if {[file tail $f] eq $n} {incr hits}}
    if {$hits!=1} {error "Expected original DDR3L constraint file $n."}
}
set bw_prj [file join [get_property IP_DIR $bw_mig] [get_property CONFIG.XML_INPUT_FILE $bw_mig]]
if {![file isfile $bw_prj]} {error "MIG XML not found: $bw_prj"}
set bw_f [open $bw_prj r]
set bw_xml [read $bw_f]
close $bw_f
# Reject different native interface, memory geometry, refresh setup or clocking.
proc bw_require_xml {xml tag value} {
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
    bw_require_xml $bw_xml $tag $val
}
if {![regexp {<emrCSSelection[^>]*>\s*Enable\s*</emrCSSelection>} $bw_xml]} {
    error "MIG chip select is not enabled."
}
if {![regexp {<mrBurstLength[^>]*>\s*8 - Fixed\s*</mrBurstLength>} $bw_xml]} {
    error "Expected fixed BL8."
}
if {![regexp {<SysResetPolarity>\s*ACTIVE (LOW|HIGH)\s*</SysResetPolarity>} $bw_xml -> bw_polarity]} {
    error "Cannot determine actual MIG reset polarity."
}
set bw_reset_low [expr {$bw_polarity eq "LOW"}]
puts "MIG reset ACTIVE $bw_polarity; wrapper will match."
puts "MIG preflight OK. Existing MIG IP will not be modified."
# New RTL is external to the previous project sources.
foreach n {ddr_bw_engine.v ddr_bw_top.v} {
    set bw_path [file join $bw_root $n]
    if {![file exists $bw_path]} {error "Missing $bw_path"}
    if {[llength [get_files -quiet $bw_path]]==0} {add_files -fileset sources_1 $bw_path}
}
# Idempotent: if test VIO already exists, confirm the probe widths rather than
# replacing it. The original memory-test VIOs remain in the project unused.
proc bw_make_vio {name widths} {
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
bw_make_vio ram_bw_status_vio {1 1 1 1 1 1 1 1}
bw_make_vio ram_bw_vio {3 32 40 40 40 40 27 27 4 29 64 64 27 1 7}
set_property top ddr_bw_top [get_filesets sources_1]
set_property generic "REGION_BURST_BITS=$::bw_region_bits CHUNK_BITS=$::bw_chunk_bits MIG_RESET_ACTIVE_LOW=$bw_reset_low" [get_filesets sources_1]
set_property STEPS.WRITE_BITSTREAM.TCL.PRE [file join $bw_root check_memory_pinout.tcl] [get_runs impl_1]
update_compile_order -fileset sources_1
puts "UPGRADE COMPLETE: top=ddr_bw_top, region=[expr {(1 << $::bw_region_bits)*8/1048576.0}] MiB, chunk=[expr {(1 << $::bw_chunk_bits)*8}] bytes."
puts "Reset synthesis/implementation runs if needed. Run synthesis, implementation, review timing/DRCs, generate bitstream, program matching .bit/.ltx."
puts "Then source [file join $bw_root read_bandwidth.tcl] from Hardware Manager."
