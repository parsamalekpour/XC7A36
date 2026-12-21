# Open implemented design first.
foreach {name pin standard} {des_lock_n T6 LVCMOS25 sfp_los P17 LVCMOS33} {
    set p [get_ports -quiet $name]
    if {[llength $p]!=1} {error "Missing V5 input $name"}
    if {[get_property PACKAGE_PIN $p] ne $pin || [get_property IOSTANDARD $p] ne $standard || [get_property DIRECTION $p] ne "IN"} {
        error "Wrong implemented pin/standard/direction for $name"
    }
}
set root [file dirname [file normalize [info script]]]
set out [file join $root timing_reports];file mkdir $out
report_timing_summary -delay_type min_max -max_paths 10 -file [file join $out timing_summary.txt]
report_clock_interaction -file [file join $out clock_interaction.txt]
report_cdc -details -file [file join $out cdc.txt]
report_utilization -file [file join $out utilization.txt]
report_drc -file [file join $out drc.txt]
puts "V5 input pinout verified. Review reports at $out; do not waive timing failures."
