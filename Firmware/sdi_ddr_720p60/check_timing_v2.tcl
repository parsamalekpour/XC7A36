# Run with the newly implemented design open. Writes beside this script.
set out [file join [file dirname [file normalize [info script]]] timing_v2_reports]
file mkdir $out
report_timing_summary -delay_type min_max -max_paths 10 -file [file join $out timing_summary.txt]
report_clock_interaction -file [file join $out clock_interaction.txt]
report_timing -delay_type max -from [get_clocks clk_pll_i] -to [get_clocks clk_pll_i] -max_paths 10 -file [file join $out ddr_paths.txt]
report_timing -delay_type max -from [get_clocks mmcm_clk] -to [get_clocks mmcm_clk] -max_paths 10 -file [file join $out tx_paths.txt]
report_timing -delay_type max -from [get_clocks clk_pll_i] -to [get_pins {wr_busy_tx_meta_reg/D mem_verified_tx_meta_reg/D mem_error_tx_meta_reg/D}] -max_paths 3 -file [file join $out ddr_to_tx_sync.txt]
report_timing -delay_type max -from [get_clocks mmcm_clk] -to [get_pins {tx_ready_ui_meta_reg/D rd_busy_ui_meta_reg/D}] -max_paths 2 -file [file join $out tx_to_ddr_sync.txt]
report_cdc -details -file [file join $out cdc.txt]
puts "Timing reports: $out"
