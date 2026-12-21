# With implemented design open. Do not waive failed setup or hold paths.
set root [file dirname [file normalize [info script]]]
set out [file join $root timing_reports];file mkdir $out
report_timing_summary -delay_type min_max -max_paths 10 -file [file join $out timing_summary.txt]
report_clock_interaction -file [file join $out clock_interaction.txt]
report_cdc -details -file [file join $out cdc.txt]
report_utilization -file [file join $out utilization.txt]
report_drc -file [file join $out drc.txt]
puts "Reports generated in $out"
