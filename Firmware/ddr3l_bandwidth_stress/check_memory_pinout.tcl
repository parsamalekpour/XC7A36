# Source with synthesized or implemented design open. Do not bypass mismatch.
set expected {
    {ddr3_dq[0]} B6
    {ddr3_dq[1]} B7
    {ddr3_dq[2]} C6
    {ddr3_dq[3]} D8
    {ddr3_dq[4]} E7
    {ddr3_dq[5]} C5
    {ddr3_dq[6]} E5
    {ddr3_dq[7]} E6
    {ddr3_addr[0]} G3
    {ddr3_addr[1]} J4
    {ddr3_addr[2]} G2
    {ddr3_addr[3]} G6
    {ddr3_addr[4]} H4
    {ddr3_addr[5]} J2
    {ddr3_addr[6]} A1
    {ddr3_addr[7]} K1
    {ddr3_addr[8]} B1
    {ddr3_addr[9]} H2
    {ddr3_addr[10]} B2
    {ddr3_addr[11]} C1
    {ddr3_addr[12]} F1
    {ddr3_addr[13]} H1
    {ddr3_addr[14]} E1
    {ddr3_addr[15]} G1
    {ddr3_ba[0]} F3
    {ddr3_ba[1]} H5
    {ddr3_ba[2]} E2
    {ddr3_dqs_p[0]} A6
    {ddr3_dqs_n[0]} A5
    {ddr3_dm[0]} C7
    {ddr3_ck_p[0]} A4
    {ddr3_ck_n[0]} A3
    {ddr3_cke[0]} B3
    {ddr3_cs_n[0]} D2
    {ddr3_odt[0]} C2
    {ddr3_ras_n} C4
    {ddr3_cas_n} D3
    {ddr3_we_n} E3
    {ddr3_reset_n} K2
    y1_clk F4
}
set errors 0
foreach {port pin} $expected {
    set p [get_ports -quiet $port]
    if {[llength $p]!=1} {puts "MISSING $port"; incr errors; continue}
    set actual [get_property PACKAGE_PIN $p]
    set standard [get_property IOSTANDARD $p]
    if {$actual ne $pin} {puts "ERROR $port: expected $pin; got $actual"; incr errors}
    if {$port ne "ddr3_reset_n" && ![string match *SSTL135* $standard]} {puts "ERROR $port: expected 1.35V SSTL standard; got $standard"; incr errors}
}
if {$errors} {error "DDR pinout check failed: $errors differences. DO NOT PROGRAM."}
puts "PASS: 39 DDR3 pins and F4 match schematic and expected I/O standards. Check timing and all DRCs separately."
