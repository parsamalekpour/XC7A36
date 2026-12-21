module sdi_rx_format_top #(parameter integer ENABLE_3G=1)(
    input wire [4:0] rx_p,rx_n,
    input wire rx_clk_p,rx_clk_n,
    input wire sdi_clk_p,sdi_clk_n,
    output wire des_reset_n,ser_reset_n,
    output wire des_cs,ser_cs,
    output wire sfp_tx_dis_ctrl,
    output wire user_led
);
    wire cfgmclk,status_clk;
    STARTUPE2 #(.PROG_USR("FALSE"),.SIM_CCLK_FREQ(0.0)) u_startup (
        .CFGCLK(),.CFGMCLK(cfgmclk),.EOS(),.PREQ(),
        .CLK(1'b0),.GSR(1'b0),.GTS(1'b0),.KEYCLEARB(1'b1),
        .PACK(1'b0),.USRCCLKO(1'b0),.USRCCLKTS(1'b1),
        .USRDONEO(1'b1),.USRDONETS(1'b1)
    );
    BUFG u_status_bufg(.I(cfgmclk),.O(status_clk));
    wire rxclk_ibuf,rxclk;
    IBUFDS #(.IOSTANDARD("LVDS_25"),.DIFF_TERM("FALSE")) u_rxclk
        (.I(rx_clk_p),.IB(rx_clk_n),.O(rxclk_ibuf));
    BUFG u_rxbufg(.I(rxclk_ibuf),.O(rxclk));
    wire [4:0] rx_data,rise_data,fall_data;
    genvar i;
    generate for(i=0;i<5;i=i+1) begin: rx_lane
        // External 100-ohm termination on the PCB; no on-chip termination.
        IBUFDS #(.IOSTANDARD("LVDS_25"),.DIFF_TERM("FALSE")) u_in
            (.I(rx_p[i]),.IB(rx_n[i]),.O(rx_data[i]));
        // Q1 and Q2 refer to the rising and following falling edge of
        // the same cycle and appear together at a later rising edge.
        IDDR #(.DDR_CLK_EDGE("SAME_EDGE_PIPELINED"),.SRTYPE("SYNC"),
               .INIT_Q1(1'b0),.INIT_Q2(1'b0)) u_ddr
            (.Q1(rise_data[i]),.Q2(fall_data[i]),.C(rxclk),.CE(1'b1),
             .D(rx_data[i]),.R(1'b0),.S(1'b0));
    end endgenerate
    wire [29:0] geometry_heartbeat;
    wire clk_heartbeat,rx_divided;
    rx_probe u_probe(.rxclk(rxclk),.rise_data(rise_data),.fall_data(fall_data),
        .geometry_heartbeat(geometry_heartbeat),.clk_heartbeat(clk_heartbeat),.rx_divided(rx_divided));
    wire refclk_ibuf,refclk;
    IBUFDS #(.IOSTANDARD("LVDS_25"),.DIFF_TERM("FALSE")) u_refclk
        (.I(sdi_clk_p),.IB(sdi_clk_n),.O(refclk_ibuf));
    BUFG u_refbufg(.I(refclk_ibuf),.O(refclk));
    wire [2:0] rate;
    wire ref_heartbeat;
    rate_meter u_rate(.refclk(refclk),.rx_divided(rx_divided),.rate(rate),.ref_heartbeat(ref_heartbeat));
    status_monitor #(.ENABLE_3G(ENABLE_3G)) u_status(.clk(status_clk),.geometry_heartbeat(geometry_heartbeat),
        .clk_heartbeat(clk_heartbeat),.ref_heartbeat(ref_heartbeat),.rate(rate),
        .des_reset_n(des_reset_n),.user_led(user_led));
    // Keep both control interfaces inactive and serializer out of use.
    assign ser_reset_n=1'b0;
    assign ser_cs=1'b0;
    assign des_cs=1'b0;
    assign sfp_tx_dis_ctrl=1'b0;
endmodule
