# V2: managed XDC syntax (no foreach/if). Apply in implementation, LATE.
# Board oscillators are asynchronous. Preserve existing XPM FIFO internal
# exceptions/maximum delay; do not blanket-ignore DDR<->TX domains.
set_clock_groups -asynchronous -group [get_clocks status_clk] -group [get_clocks -include_generated_clocks sdi_ref]

# Report-confirmed single-bit crossings into the first stage of a 2-FF sync.
# Use bounded datapath-only delay, no phase relationship. Second stages
# and all real 100MHz/148.5MHz synchronous paths remain fully timed.
set_max_delay 6.734 -datapath_only -from [get_clocks clk_pll_i] -to [get_pins {wr_busy_tx_meta_reg/D mem_verified_tx_meta_reg/D mem_error_tx_meta_reg/D}]
set_max_delay 6.734 -datapath_only -from [get_clocks mmcm_clk] -to [get_pins {tx_ready_ui_meta_reg/D rd_busy_ui_meta_reg/D}]

# Existing status->TX clock group also covers interrupted_tx_meta.
# Existing memory_board.xdc covers status->DDR. Async lock input only.
set_false_path -from [get_ports ser_lock_n]
