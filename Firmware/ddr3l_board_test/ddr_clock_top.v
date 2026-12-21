// Phase 1: clock input only. No DDR3 command/address/data pins driven.
module ddr_clock_top(
    input wire y1_clk,
    input wire y3_clk_p,y3_clk_n,
    output wire user_led,
    output wire ser_reset_n,des_reset_n,ser_cs,des_cs,sfp_tx_dis_ctrl
);
    wire cfgmclk,status_clk,y1_ibuf,y1_buf,y3_ibuf,y3_buf;
    STARTUPE2 #(.PROG_USR("FALSE"),.SIM_CCLK_FREQ(0.0)) u_startup (
        .CFGCLK(),.CFGMCLK(cfgmclk),.EOS(),.PREQ(),
        .CLK(1'b0),.GSR(1'b0),.GTS(1'b0),.KEYCLEARB(1'b1),
        .PACK(1'b0),.USRCCLKO(1'b0),.USRCCLKTS(1'b1),
        .USRDONEO(1'b1),.USRDONETS(1'b1));
    BUFG u_status(.I(cfgmclk),.O(status_clk));
    // Bank 35 VCCO=1.35 V, external VREF=0.675 V.
    IBUF #(.IOSTANDARD("SSTL135")) u_y1(.I(y1_clk),.O(y1_ibuf));
    BUFG u_y1_buf(.I(y1_ibuf),.O(y1_buf));
    IBUFDS #(.IOSTANDARD("LVDS_25"),.DIFF_TERM("FALSE")) u_y3
      (.I(y3_clk_p),.IB(y3_clk_n),.O(y3_ibuf));
    BUFG u_y3_buf(.I(y3_ibuf),.O(y3_buf));
    wire [23:0] y1_edges,y3_edges;
    wire measurement_valid,clock_good;
    clock_measure u_meter(.y1_clk(y1_buf),.y3_clk(y3_buf),.status_clk(status_clk),
        .y1_edges(y1_edges),.y3_edges(y3_edges),.measurement_valid(measurement_valid),
        .clock_good(clock_good));
    clock_vio u_clock_vio(.clk(status_clk),.probe_in0(y1_edges),
        .probe_in1(y3_edges),.probe_in2(measurement_valid),.probe_in3(clock_good));
    reg [24:0] blink=0;
    always @(posedge status_clk) blink<=blink+1'b1;
    assign user_led=(measurement_valid&&clock_good)?1'b0:blink[24];
    assign ser_reset_n=0; assign des_reset_n=0;
    assign ser_cs=0; assign des_cs=0; assign sfp_tx_dis_ctrl=0;
endmodule
