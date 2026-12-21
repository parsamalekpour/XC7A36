set root [file dirname [file normalize [info script]]]
source [file join $root check_memory_pinout.tcl]
set expected {
    {rx_p[0]} M3 {rx_n[0]} M2
    {rx_p[1]} L6 {rx_n[1]} L5
    {rx_p[2]} L1 {rx_n[2]} M1
    {rx_p[3]} K3 {rx_n[3]} L3
    {rx_p[4]} K5 {rx_n[4]} L4
    rx_clk_p N2 rx_clk_n N1
    {tx_p[0]} V5 {tx_n[0]} V4
    {tx_p[1]} T5 {tx_n[1]} T4
    {tx_p[2]} U4 {tx_n[2]} U3
    {tx_p[3]} R3 {tx_n[3]} T3
    {tx_p[4]} U1 {tx_n[4]} V1
    tx_clk_p U2 tx_clk_n V2 sdi_clk_p N17 sdi_clk_n P18
    ser_lock_n V7 ser_reset_n U7 des_reset_n V6 ser_cs U6 des_cs T1
    sfp_tx_dis_ctrl T11 user_led L15
}
set errors 0
foreach {p loc} $expected {
    set port [get_ports -quiet $p]
    if {[llength $port]!=1} {puts "MISSING $p";incr errors;continue}
    if {[get_property PACKAGE_PIN $port] ne $loc} {puts "Wrong TX/control pin $p";incr errors}
    set io [get_property IOSTANDARD $port]
    if {[string match rx_* $p] || [string match tx_* $p] || [string match sdi_clk_* $p]} {set exp LVDS_25} elseif {$p in {sfp_tx_dis_ctrl user_led}} {set exp LVCMOS33} else {set exp LVCMOS25}
    if {$io ne $exp} {puts "Wrong TX/control IOSTANDARD for $p: $io";incr errors}
}
if {$errors} {error "TX/control pin check failed ($errors differences). DO NOT PROGRAM."}
puts "PASS: DDR and SDI RX/TX/control pinout. Timing and DRC review still required."
