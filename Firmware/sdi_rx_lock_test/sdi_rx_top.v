module sdi_rx_top (
    input wire sfp_mod_abs, sfp_los, des_lock_n,
    output wire des_reset_n, ser_reset_n,
    output wire des_cs, ser_cs,
    output wire sfp_tx_dis_ctrl,
    output wire user_led
);
    // Internal configuration oscillator: no external oscillator or RXCLK
    // required. Nominal 65 MHz; blink timing is deliberately approximate.
    wire cfgmclk, status_clk;
    STARTUPE2 #(.PROG_USR("FALSE"), .SIM_CCLK_FREQ(0.0)) u_startup (
        .CFGCLK(), .CFGMCLK(cfgmclk), .EOS(), .PREQ(),
        .CLK(1'b0), .GSR(1'b0), .GTS(1'b0), .KEYCLEARB(1'b1),
        .PACK(1'b0), .USRCCLKO(1'b0), .USRCCLKTS(1'b1),
        .USRDONEO(1'b1), .USRDONETS(1'b1)
    );
    BUFG u_status_bufg (.I(cfgmclk), .O(status_clk));
    // No outgoing SDI generation and no SMBus transfers.
    assign ser_reset_n = 1'b0;
    assign des_cs = 1'b0;
    assign ser_cs = 1'b0;
    // Board schematic p14: Q4 inverts SFP_TX_DIS. A low gate leaves
    // module TX_DISABLE pulled high by R85, unless SB4 is bridged.
    assign sfp_tx_dis_ctrl = 1'b0;
    rx_status u_status (
        .clk(status_clk), .sfp_mod_abs(sfp_mod_abs), .sfp_los(sfp_los),
        .des_lock_n(des_lock_n), .des_reset_n(des_reset_n),
        .user_led(user_led)
    );
endmodule
