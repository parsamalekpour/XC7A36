module sdi_rx_crc_top #(parameter integer WITH_VIO=1)(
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
    wire mmcm_reset,scan_enable,psen,psincdec,psdone;
    // 297MHz input -> 891MHz VCO -> high and half-rate clocks.
    // Common fine phase shift preserves relative clock alignment.
    // Bench scanning intentionally explores sampling phases, not signed-off timing.
    MMCME2_ADV #(.BANDWIDTH("OPTIMIZED"),.COMPENSATION("ZHOLD"),
        .CLKIN1_PERIOD(3.367003),.DIVCLK_DIVIDE(1),.CLKFBOUT_MULT_F(3.0),
        .CLKOUT0_DIVIDE_F(3.0),.CLKOUT1_DIVIDE(6),
        .CLKOUT0_PHASE(0.0),.CLKOUT1_PHASE(0.0),
        .CLKOUT0_USE_FINE_PS("TRUE"),.CLKOUT1_USE_FINE_PS("TRUE"),
        .CLKFBOUT_USE_FINE_PS("FALSE"),
        .CLKOUT0_DUTY_CYCLE(0.5),.CLKOUT1_DUTY_CYCLE(0.5),
        .STARTUP_WAIT("FALSE")) u_rxmmcm (
        .CLKIN1(rxclk_ibuf),.CLKIN2(1'b0),.CLKINSEL(1'b1),
        .CLKFBIN(mmcm_fb_buf),.CLKFBOUT(mmcm_fb),
        .CLKOUT0(mmcm_hi),.CLKOUT1(mmcm_lo),.LOCKED(mmcm_locked),
        .PSCLK(status_clk),.PSEN(psen),.PSINCDEC(psincdec),.PSDONE(psdone),
        .DCLK(status_clk),.DADDR(7'b0),.DI(16'b0),.DEN(1'b0),.DWE(1'b0),
        .RST(mmcm_reset),.PWRDWN(1'b0));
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
    (* ASYNC_REG="TRUE" *) reg [1:0] enable_sync=0;
    always @(posedge coreclk) enable_sync<={enable_sync[0],scan_enable};
    wire [9:0] event_toggles;
    wire [1:0] qualified;
    wire clk_heartbeat;
    wire [1:0] diag_pulse;
    wire [87:0] diag_data0,diag_data1;
    rx_probe20 u_probe(.clk(coreclk),.enable(lock_sync[1]&&enable_sync[1]),.raw(raw_pair),
        .event_toggles(event_toggles),.qualified(qualified),.clk_heartbeat(clk_heartbeat),
        .diag_pulse(diag_pulse),.diag_data0(diag_data0),.diag_data1(diag_data1));
    wire [31:0] lines_checked,y_crc_errors,c_crc_errors,crc_bad_lines,framing_errors;
    wire [3:0] status_flags;
    wire [20:0] pass_mask;
    wire [7:0] phase_step;
    wire [3:0] scan_state;
    wire [4:0] selected_index;
    wire [20:0] valid_mask;
    wire [4:0] view_index;
    wire [31:0] view_lines,view_y_errors,view_c_errors,view_crc_bad,view_framing;
    phase_scan u_status(.clk(status_clk),.mmcm_locked(mmcm_locked),.psdone(psdone),.view_index(view_index),
        .event_toggles(event_toggles),.qualified(qualified),.heartbeat(clk_heartbeat),
        .des_reset_n(des_reset_n),.mmcm_reset(mmcm_reset),.enable(scan_enable),
        .psen(psen),.psincdec(psincdec),.user_led(user_led),
        .lines_checked(lines_checked),.y_crc_errors(y_crc_errors),.c_crc_errors(c_crc_errors),.crc_bad_lines(crc_bad_lines),
        .framing_errors(framing_errors),.status_flags(status_flags),.pass_mask(pass_mask),
        .phase_step(phase_step),.state(scan_state),.selected_index(selected_index),
        .valid_mask(valid_mask),.view_lines(view_lines),.view_y_errors(view_y_errors),
        .view_c_errors(view_c_errors),.view_crc_bad(view_crc_bad),.view_framing(view_framing));
    wire [5:0] log_index;
    wire log_freeze;
    wire [127:0] log_data;
    wire [6:0] log_count;
    wire log_frozen;
    // Register the decoded run-state before synchronizing it to coreclk.
    reg log_run=0;
    always @(posedge status_clk) log_run<=scan_state==4'd9;
    error_log u_log(.coreclk(coreclk),.status_clk(status_clk),
        .run_status(log_run),.freeze_req(log_freeze),
        .diag_pulse(diag_pulse),.diag_data0(diag_data0),.diag_data1(diag_data1),
        .log_index(log_index),.log_data(log_data),.log_count(log_count),.log_frozen(log_frozen));
    generate if(WITH_VIO!=0) begin: debug_vio
        crc_vio u_crc_vio(.clk(status_clk),
            .probe_in0(lines_checked),.probe_in1(y_crc_errors),.probe_in2(c_crc_errors),
            .probe_in3(crc_bad_lines),.probe_in4(framing_errors),.probe_in5(status_flags),.probe_in6(pass_mask),
            .probe_in7(phase_step),.probe_in8(scan_state),.probe_in9(selected_index),
            .probe_in10(valid_mask),.probe_in11(view_lines),.probe_in12(view_y_errors),
            .probe_in13(view_c_errors),.probe_in14(view_crc_bad),.probe_in15(view_framing),
            .probe_in16(log_data),.probe_in17(log_count),.probe_in18(log_frozen),
            .probe_out0(view_index),.probe_out1(log_index),.probe_out2(log_freeze));
    end else begin: no_vio
        assign view_index=selected_index;
        assign log_index=0;
        assign log_freeze=0;
    end endgenerate
    // Keep both control interfaces inactive and serializer out of use.
    assign ser_reset_n=1'b0;
    assign ser_cs=1'b0;
    assign des_cs=1'b0;
    assign sfp_tx_dis_ctrl=1'b0;
endmodule
