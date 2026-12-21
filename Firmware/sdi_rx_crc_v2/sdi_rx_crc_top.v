module sdi_rx_crc_top #(parameter integer WITH_VIO=1, parameter integer PHASE_DEG=0)(
    input wire [4:0] rx_p,rx_n,
    input wire rx_clk_p,rx_clk_n,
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
    wire rxclk_ibuf,rxclk,coreclk;
    wire mmcm_fb,mmcm_fb_buf,mmcm_hi,mmcm_lo,mmcm_locked;
    IBUFDS #(.IOSTANDARD("LVDS_25"),.DIFF_TERM("FALSE")) u_rxclk
        (.I(rx_clk_p),.IB(rx_clk_n),.O(rxclk_ibuf));
    // 297MHz input -> 891MHz VCO -> 297/148.5MHz outputs.
    // MMCM feedback compensates downstream global clock distribution.
    // No claim that it compensates the upstream non-dedicated fabric route.
    // Apply the same TIME offset to both output dividers.
    MMCME2_BASE #(.BANDWIDTH("OPTIMIZED"),.CLKIN1_PERIOD(3.367003),
        .DIVCLK_DIVIDE(1),.CLKFBOUT_MULT_F(3.0),
        .CLKOUT0_DIVIDE_F(3.0),.CLKOUT1_DIVIDE(6),
        .CLKOUT0_PHASE(1.0*PHASE_DEG),.CLKOUT1_PHASE(0.5*PHASE_DEG),
        .CLKOUT0_DUTY_CYCLE(0.5),.CLKOUT1_DUTY_CYCLE(0.5),
        .STARTUP_WAIT("FALSE")) u_rxmmcm (
        .CLKIN1(rxclk_ibuf),.CLKFBIN(mmcm_fb_buf),.CLKFBOUT(mmcm_fb),
        .CLKOUT0(mmcm_hi),.CLKOUT1(mmcm_lo),.LOCKED(mmcm_locked),
        .RST(!des_reset_n),.PWRDWN(1'b0));
    BUFG u_mmcmbufg(.I(mmcm_fb),.O(mmcm_fb_buf));
    BUFG u_rxbufg(.I(mmcm_hi),.O(rxclk));
    BUFG u_corebufg(.I(mmcm_lo),.O(coreclk));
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
    // Two consecutive 10-bit words are transferred on related clocks.
    // The slow register captures the two words present BEFORE its rising
    // edge. Both outputs share an MMCM and phase; no async exception here.
    reg [9:0] word_recent=0,word_older=0;
    always @(posedge rxclk) begin
        word_recent<={fall_data,rise_data};
        word_older<=word_recent;
    end
    reg [19:0] raw_pair=0;
    always @(posedge coreclk) raw_pair<={word_recent,word_older};
    (* ASYNC_REG="TRUE" *) reg [1:0] lock_sync=0;
    always @(posedge coreclk) lock_sync<={lock_sync[0],mmcm_locked};
    wire [9:0] event_toggles;
    wire [1:0] qualified;
    wire clk_heartbeat;
    rx_probe20 u_probe(.clk(coreclk),.enable(lock_sync[1]),.raw(raw_pair),
        .event_toggles(event_toggles),.qualified(qualified),.clk_heartbeat(clk_heartbeat));
    wire [31:0] lines_checked,y_crc_errors,c_crc_errors,crc_bad_lines,framing_errors;
    wire [3:0] status_flags;
    status_monitor u_status(.clk(status_clk),.event_toggles(event_toggles),
        .qualified(qualified),.clk_heartbeat(clk_heartbeat),.des_reset_n(des_reset_n),.user_led(user_led),
        .lines_checked(lines_checked),.y_crc_errors(y_crc_errors),.c_crc_errors(c_crc_errors),
        .crc_bad_lines(crc_bad_lines),.framing_errors(framing_errors),.status_flags(status_flags));
    generate if(WITH_VIO!=0) begin: debug_vio
        crc_vio u_crc_vio(.clk(status_clk),
            .probe_in0(lines_checked),.probe_in1(y_crc_errors),.probe_in2(c_crc_errors),
            .probe_in3(crc_bad_lines),.probe_in4(framing_errors),.probe_in5(status_flags));
    end endgenerate
    // Keep both control interfaces inactive and serializer out of use.
    assign ser_reset_n=1'b0;
    assign ser_cs=1'b0;
    assign des_cs=1'b0;
    assign sfp_tx_dis_ctrl=1'b0;
endmodule
