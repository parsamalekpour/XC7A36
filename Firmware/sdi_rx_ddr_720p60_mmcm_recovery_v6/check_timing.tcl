# Open implemented design first.
foreach {name pin standard} {des_lock_n T6 LVCMOS25 sfp_los P17 LVCMOS33} {
    set p [get_ports -quiet $name]
    if {[llength $p]!=1} {error "Missing V6 input $name"}
    if {[get_property PACKAGE_PIN $p] ne $pin || [get_property IOSTANDARD $p] ne $standard || [get_property DIRECTION $p] ne "IN"} {
        error "Wrong implemented pin/standard/direction for $name"
    }
}
# Direct leaf driver of physical RX MMCM reset must be one flip-flop.
set rst [get_pins -quiet u_rxmmcm/RST]
if {[llength $rst]!=1} {error "Expected RX MMCM RST pin"}
set drivers [get_pins -quiet -leaf -of_objects [get_nets -segments -of_objects $rst] -filter {DIRECTION == OUT}]
if {[llength $drivers]!=1} {error "Unexpected number of RX reset leaf drivers: $drivers"}
set dcell [get_cells -of_objects $drivers]
set dref [get_property REF_NAME $dcell]
if {![string match FD* $dref]} {error "RX MMCM reset is not directly driven by a flip-flop: $dcell ($dref)"}
puts "RX MMCM physical reset direct FF driver: $dcell ($dref)"
set root [file dirname [file normalize [info script]]]
set out [file join $root timing_reports];file mkdir $out
report_timing_summary -delay_type min_max -max_paths 10 -file [file join $out timing_summary.txt]
report_clock_interaction -file [file join $out clock_interaction.txt]
report_cdc -details -file [file join $out cdc.txt]
report_utilization -file [file join $out utilization.txt]
report_drc -file [file join $out drc.txt]
puts "V6 input pinout verified. Review reports at $out; do not waive timing failures."
