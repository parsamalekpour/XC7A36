// V7 boot phase seed; V6 registered RX reset and independent TX/DDR unchanged.
module sdi_rx_ddr_live_mmcm_v7_top #(parameter integer MIG_RESET_ACTIVE_LOW=1, parameter integer RX_DIRECT_METER=0,
    parameter integer BOOT_PHASE_INDEX=-1)(
    input wire y1_clk,
    input wire [4:0] rx_p,rx_n, input wire rx_clk_p,rx_clk_n,
    input wire sdi_clk_p,sdi_clk_n,
    output wire [4:0] tx_p,tx_n,
    output wire tx_clk_p,tx_clk_n,
    input wire ser_lock_n,
    input wire des_lock_n,sfp_los,
    inout wire [7:0] ddr3_dq,
    inout wire [0:0] ddr3_dqs_p,ddr3_dqs_n,
    output wire [15:0] ddr3_addr,
    output wire [2:0] ddr3_ba,
    output wire ddr3_ras_n,ddr3_cas_n,ddr3_we_n,ddr3_reset_n,
    output wire [0:0] ddr3_ck_p,ddr3_ck_n,ddr3_cke,ddr3_cs_n,ddr3_dm,ddr3_odt,
    output wire user_led,
    output wire ser_reset_n,des_reset_n,ser_cs,des_cs,sfp_tx_dis_ctrl
);
    wire cfgmclk,status_clk,y1_ibuf,y1_buf,ref_fb,ref_fb_buf,ref_raw,ref_clk,ref_locked;
    STARTUPE2 #(.PROG_USR("FALSE"),.SIM_CCLK_FREQ(0.0)) u_startup (
        .CFGCLK(),.CFGMCLK(cfgmclk),.EOS(),.PREQ(),
        .CLK(1'b0),.GSR(1'b0),.GTS(1'b0),.KEYCLEARB(1'b1),
        .PACK(1'b0),.USRCCLKO(1'b0),.USRCCLKTS(1'b1),
        .USRDONEO(1'b1),.USRDONETS(1'b1));
    BUFG u_status_buf(.I(cfgmclk),.O(status_clk));
    IBUF #(.IOSTANDARD("SSTL135")) u_y1(.I(y1_clk),.O(y1_ibuf));
    BUFG u_ref_in_buf(.I(y1_ibuf),.O(y1_buf));
    // Y1 raw IBUF feeds the MIG system-clock input directly, without
    // substituting a recovered SDI clock. Derive separate 200 MHz IDELAY ref.
    MMCME2_BASE #(.BANDWIDTH("OPTIMIZED"),.CLKIN1_PERIOD(10.0),
        .DIVCLK_DIVIDE(1),.CLKFBOUT_MULT_F(8.0),.CLKOUT0_DIVIDE_F(4.0),
        .CLKOUT0_PHASE(0.0),.STARTUP_WAIT("FALSE")) u_ref_mmcm(
        .CLKIN1(y1_buf),.CLKFBIN(ref_fb_buf),.CLKFBOUT(ref_fb),
        .CLKOUT0(ref_raw),.LOCKED(ref_locked),.PWRDWN(1'b0),.RST(1'b0));
    BUFG u_ref_fb(.I(ref_fb),.O(ref_fb_buf));
    BUFG u_ref_buf(.I(ref_raw),.O(ref_clk));
    // Reset remains asserted until independent reference MMCM is locked.
    // Async assert, release after >= 2^20 CFG cycles (duration depends on CFGMCLK).
    (* ASYNC_REG="TRUE" *) reg [1:0] ref_release=0;
    always @(posedge status_clk or negedge ref_locked)
        if(!ref_locked) ref_release<=0;
        else ref_release<={ref_release[0],1'b1};
    reg [20:0] reset_delay=0;
    always @(posedge status_clk or negedge ref_locked)
        if(!ref_locked) reset_delay<=0;
        else if(!ref_release[1]) reset_delay<=0;
        else if(!reset_delay[20]) reset_delay<=reset_delay+1'b1;
    // Upgrade Tcl reads actual MIG XML polarity (defaults to previous ACTIVE LOW).
    wire sys_rst=MIG_RESET_ACTIVE_LOW ? reset_delay[20] : !reset_delay[20];

    wire ui_clk,ui_rst,init_calib_complete;
    wire [28:0] app_addr;
    wire [2:0] app_cmd;
    wire app_en,app_rdy,app_wdf_wren,app_wdf_end,app_wdf_rdy;
    wire [63:0] app_wdf_data,app_rd_data;
    wire [7:0] app_wdf_mask;
    wire app_rd_data_valid,app_rd_data_end;
    // Required MIG customization: native UI, x8 single rank, BL8,
    // 4:1 and 400MHz memory clock, no-buffer sys/ref, reset polarity matched to XML.
    mig_7series_0 u_mig(
        .ddr3_dq(ddr3_dq),.ddr3_dqs_p(ddr3_dqs_p),.ddr3_dqs_n(ddr3_dqs_n),
        .ddr3_addr(ddr3_addr),.ddr3_ba(ddr3_ba),
        .ddr3_ras_n(ddr3_ras_n),.ddr3_cas_n(ddr3_cas_n),.ddr3_we_n(ddr3_we_n),
        .ddr3_reset_n(ddr3_reset_n),.ddr3_ck_p(ddr3_ck_p),.ddr3_ck_n(ddr3_ck_n),
        .ddr3_cke(ddr3_cke),.ddr3_cs_n(ddr3_cs_n),.ddr3_dm(ddr3_dm),.ddr3_odt(ddr3_odt),
        .sys_clk_i(y1_ibuf),.clk_ref_i(ref_clk),.sys_rst(sys_rst),
        .ui_clk(ui_clk),.ui_clk_sync_rst(ui_rst),.init_calib_complete(init_calib_complete),
        .app_addr(app_addr),.app_cmd(app_cmd),.app_en(app_en),.app_rdy(app_rdy),
        .app_wdf_data(app_wdf_data),.app_wdf_mask(app_wdf_mask),.app_wdf_wren(app_wdf_wren),
        .app_wdf_end(app_wdf_end),.app_wdf_rdy(app_wdf_rdy),
        .app_rd_data(app_rd_data),.app_rd_data_valid(app_rd_data_valid),
        .app_rd_data_end(app_rd_data_end),
        .app_sr_req(1'b0),.app_ref_req(1'b0),.app_zq_req(1'b0),
        .app_sr_active(),.app_ref_ack(),.app_zq_ack()
    );
    wire refclk_ibuf, refclk_global, clk;
    wire mmcm_clk, mmcm_fb, mmcm_fb_buf, mmcm_locked;
    // For the as-drawn 3.3 V bank, use external termination and bias.
    IBUFDS #(.IOSTANDARD("LVDS_25"), .DIFF_TERM("FALSE")) u_ibuf
      (.I(sdi_clk_p),.IB(sdi_clk_n),.O(refclk_ibuf));
    BUFG u_bufg(.I(refclk_ibuf),.O(refclk_global));
    // 148.5 MHz * 6 / 6 = 148.5 MHz; VCO = 891 MHz.
    MMCME2_BASE #(
        .BANDWIDTH("OPTIMIZED"), .CLKIN1_PERIOD(6.7340067),
        .DIVCLK_DIVIDE(1), .CLKFBOUT_MULT_F(6.0),
        .CLKOUT0_DIVIDE_F(6.0), .CLKOUT0_PHASE(0.0),
        .STARTUP_WAIT("FALSE")
    ) u_mmcm (
        .CLKIN1(refclk_global), .CLKFBIN(mmcm_fb_buf),
        .CLKFBOUT(mmcm_fb), .CLKOUT0(mmcm_clk), .LOCKED(mmcm_locked),
        .PWRDWN(1'b0), .RST(1'b0)
    );
    BUFG u_fb(.I(mmcm_fb), .O(mmcm_fb_buf));
    BUFG u_hdclk(.I(mmcm_clk), .O(clk));
    // Asynchronous assertion, synchronous release in the 148.5 MHz domain.
    (* ASYNC_REG="TRUE" *) reg [1:0] mmcm_ready = 0;
    always @(posedge clk or negedge mmcm_locked)
        if (!mmcm_locked) mmcm_ready <= 0;
        else mmcm_ready <= {mmcm_ready[0],1'b1};
    reg [23:0] startup = 0;
    always @(posedge clk) begin
        if (!mmcm_ready[1]) startup <= 0;
        else if (!startup[23]) startup <= startup+1'b1;
    end
    wire tx_reset = !mmcm_ready[1] || !startup[23]; // ~56.5 ms after MMCM locks
    assign ser_reset_n=!tx_reset;
    assign ser_cs=1'b1;assign des_cs=1'b0;assign sfp_tx_dis_ctrl=1'b0;
    wire rxclk_ibuf,rxclk,coreclk;
    wire rx_mmcm_fb,rx_mmcm_fb_buf,mmcm_hi,mmcm_lo,rx_mmcm_locked;
    IBUFDS #(.IOSTANDARD("LVDS_25"),.DIFF_TERM("FALSE")) u_rxclk
        (.I(rx_clk_p),.IB(rx_clk_n),.O(rxclk_ibuf));
    wire mmcm_reset,scan_enable,psen,psincdec,psdone;
    (* KEEP="TRUE" *) wire rx_phys_reset,rx_qualified_lock;
    (* KEEP="TRUE" *) wire rx_cdr_locked,rx_light_present,rx_mmcm_raw_status,rx_link_ready;
    (* KEEP="TRUE" *) wire [1:0] rx_guard_state;
    (* KEEP="TRUE" *) wire [31:0] rx_cdr_losses,rx_light_losses,rx_mmcm_losses,rx_mmcm_retries,rx_mmcm_attempts;
    (* KEEP="TRUE" *) wire rx_bypass_external,rx_force_hold;
    (* KEEP="TRUE" *) wire [31:0] rx_qualified_entries;
    wire rx_input_stopped_raw,rx_feedback_stopped_raw;
    (* KEEP="TRUE" *) wire rx_input_stopped,rx_feedback_stopped;
    (* KEEP="TRUE" *) wire [31:0] rx_lock_last_cycles,rx_lock_max_cycles,rx_lock_current_cycles;
    (* KEEP="TRUE" *) wire [31:0] rx_ps_requests,rx_ps_completions,rx_scanner_resets;
    (* KEEP="TRUE" *) wire [31:0] rx_input_stop_events,rx_feedback_stop_events,rx_reset_asserts,rx_qualified_drops;
    (* KEEP="TRUE" *) wire [15:0] rx_raw_ticks,rx_ref_ticks;
    (* KEEP="TRUE" *) wire rx_meter_valid;
    (* KEEP="TRUE" *) wire [31:0] rx_meter_windows;
    rx_link_guard_v6 u_link_guard(.clk(status_clk),.des_lock_n(des_lock_n),.sfp_los(sfp_los),
        .raw_locked(rx_mmcm_locked),.scanner_reset(mmcm_reset),.bypass_external(rx_bypass_external),.force_hold(rx_force_hold),
        .mmcm_reset(rx_phys_reset),.scanner_locked(rx_qualified_lock),
        .cdr_locked(rx_cdr_locked),.light_present(rx_light_present),.mmcm_raw_status(rx_mmcm_raw_status),
        .link_ready(rx_link_ready),.guard_state(rx_guard_state),
        .cdr_losses(rx_cdr_losses),.light_losses(rx_light_losses),.mmcm_losses(rx_mmcm_losses),
        .mmcm_retries(rx_mmcm_retries),.mmcm_attempts(rx_mmcm_attempts),.qualified_entries(rx_qualified_entries));
    // Debug output zero by default: external CDR/LOS qualification enabled.
    // Setting it to 1 bypasses external indications only, never raw-MMCM
    // stable-lock, V4 phase/CRC verification, or frame validation.
    sdi_rx_mmcm_vio u_rx_mmcm_vio(.clk(status_clk),
        .probe_in0(rx_cdr_locked),.probe_in1(rx_light_present),.probe_in2(rx_link_ready),
        .probe_in3(rx_mmcm_raw_status),.probe_in4(rx_qualified_lock),
        .probe_in5(rx_phys_reset),.probe_in6(mmcm_reset),.probe_in7(rx_guard_state),
        .probe_in8(rx_cdr_losses),.probe_in9(rx_light_losses),.probe_in10(rx_mmcm_losses),
        .probe_in11(rx_mmcm_retries),.probe_in12(rx_mmcm_attempts),
        .probe_in13(rx_qualified_entries),.probe_in14(rx_input_stopped),.probe_in15(rx_feedback_stopped),
        .probe_in16(rx_lock_last_cycles),.probe_in17(rx_lock_max_cycles),.probe_in18(rx_lock_current_cycles),
        .probe_in19(rx_ps_requests),.probe_in20(rx_ps_completions),.probe_in21(rx_scanner_resets),
        .probe_in22(rx_input_stop_events),.probe_in23(rx_feedback_stop_events),.probe_in24(rx_reset_asserts),
        .probe_in25(rx_qualified_drops),.probe_in26(rx_raw_ticks),.probe_in27(rx_ref_ticks),
        .probe_in28(rx_meter_valid),.probe_in29(rx_meter_windows),
        .probe_out0(rx_bypass_external),.probe_out1(rx_force_hold));
    rx_mmcm_diag u_rx_diag(.clk(status_clk),.raw_lock(rx_mmcm_raw_status),.qualified_lock(rx_qualified_lock),
        .physical_reset(rx_phys_reset),.scanner_reset(mmcm_reset),
        .raw_input_stopped(rx_input_stopped_raw),.raw_feedback_stopped(rx_feedback_stopped_raw),
        .psen(psen),.psdone(psdone),.input_stopped(rx_input_stopped),.feedback_stopped(rx_feedback_stopped),
        .lock_last_cycles(rx_lock_last_cycles),.lock_max_cycles(rx_lock_max_cycles),
        .lock_current_cycles(rx_lock_current_cycles),.ps_requests(rx_ps_requests),.ps_completions(rx_ps_completions),
        .scanner_resets(rx_scanner_resets),.input_stop_events(rx_input_stop_events),
        .feedback_stop_events(rx_feedback_stop_events),.reset_asserts(rx_reset_asserts),.qualified_drops(rx_qualified_drops));
    generate if(RX_DIRECT_METER) begin: raw_meter_on
        wire rx_unshifted;
        BUFG u_diag_buf(.I(rxclk_ibuf),.O(rx_unshifted));
        rx_direct_meter u_meter(.raw_clk(rx_unshifted),.ref_clk(y1_buf),.status_clk(status_clk),
            .raw_ticks(rx_raw_ticks),.ref_ticks(rx_ref_ticks),.meter_valid(rx_meter_valid),.meter_windows(rx_meter_windows));
    end else begin: raw_meter_off
        assign rx_raw_ticks=16'd0;assign rx_ref_ticks=16'd0;
        assign rx_meter_valid=1'b0;assign rx_meter_windows=32'd0;
    end endgenerate
    // 148.5MHz input -> 891MHz VCO -> 148.5 / 74.25 MHz clocks.
    // Common fine phase shift preserves relative clock alignment.
    // Bench scanning intentionally explores sampling phases, not signed-off timing.
    MMCME2_ADV #(.BANDWIDTH("OPTIMIZED"),.COMPENSATION("ZHOLD"),
        .CLKIN1_PERIOD(6.7340067),.DIVCLK_DIVIDE(1),.CLKFBOUT_MULT_F(6.0),
        .CLKOUT0_DIVIDE_F(6.0),.CLKOUT1_DIVIDE(12),
        .CLKOUT0_PHASE(0.0),.CLKOUT1_PHASE(0.0),
        .CLKOUT0_USE_FINE_PS("TRUE"),.CLKOUT1_USE_FINE_PS("TRUE"),
        .CLKFBOUT_USE_FINE_PS("FALSE"),
        .CLKOUT0_DUTY_CYCLE(0.5),.CLKOUT1_DUTY_CYCLE(0.5),
        .STARTUP_WAIT("FALSE")) u_rxmmcm (
        .CLKIN1(rxclk_ibuf),.CLKIN2(1'b0),.CLKINSEL(1'b1),
        .CLKFBIN(rx_mmcm_fb_buf),.CLKFBOUT(rx_mmcm_fb),
        .CLKOUT0(mmcm_hi),.CLKOUT1(mmcm_lo),.LOCKED(rx_mmcm_locked),
        .CLKINSTOPPED(rx_input_stopped_raw),.CLKFBSTOPPED(rx_feedback_stopped_raw),
        .PSCLK(status_clk),.PSEN(psen),.PSINCDEC(psincdec),.PSDONE(psdone),
        .DCLK(status_clk),.DADDR(7'b0),.DI(16'b0),.DEN(1'b0),.DWE(1'b0),
        .RST(rx_phys_reset),.PWRDWN(1'b0));
    BUFG u_mmcmbufg(.I(rx_mmcm_fb),.O(rx_mmcm_fb_buf));
    BUFG u_rxbufg(.I(mmcm_hi),.O(rxclk));
    BUFG u_corebufg(.I(mmcm_lo),.O(coreclk));
    wire [4:0] rx_data,rise_data,fall_data;
    genvar ri;
    generate for(ri=0;ri<5;ri=ri+1) begin: rx_lane
        // External 100-ohm termination on the PCB; no on-chip termination.
        IBUFDS #(.IOSTANDARD("LVDS_25"),.DIFF_TERM("FALSE")) u_in
            (.I(rx_p[ri]),.IB(rx_n[ri]),.O(rx_data[ri]));
        // Q1 and Q2 refer to the rising and following falling edge of
        // the same cycle and appear together at a later rising edge.
        IDDR #(.DDR_CLK_EDGE("SAME_EDGE_PIPELINED"),.SRTYPE("SYNC"),
               .INIT_Q1(1'b0),.INIT_Q2(1'b0)) u_ddr
            (.Q1(rise_data[ri]),.Q2(fall_data[ri]),.C(rxclk),.CE(1'b1),
             .D(rx_data[ri]),.R(1'b0),.S(1'b0));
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
    (* ASYNC_REG="TRUE" *) reg [1:0] rx_lock_sync=0;
    always @(posedge coreclk or negedge rx_mmcm_locked)
        if(!rx_mmcm_locked) rx_lock_sync<=0;
        else rx_lock_sync<={rx_lock_sync[0],1'b1};
    (* ASYNC_REG="TRUE" *) reg [1:0] enable_sync=0;
    always @(posedge coreclk) enable_sync<={enable_sync[0],scan_enable};
    wire [19:0] rx_pair;
    wire rx_pair_valid,rx_sav,rx_eav,rx_line_complete,rx_line_good;
    wire [9:0] event_toggles;
    wire [1:0] qualified;
    wire clk_heartbeat;
    rx_probe20 u_probe(.clk(coreclk),.enable(rx_lock_sync[1]&&enable_sync[1]),.raw(raw_pair),
        .event_toggles(event_toggles),.qualified(qualified),.clk_heartbeat(clk_heartbeat),
        .selected_pair(rx_pair),.selected_valid(rx_pair_valid),.selected_sav(rx_sav),
        .selected_eav(rx_eav),.selected_line_complete(rx_line_complete),.selected_line_good(rx_line_good));
    wire [31:0] lines_checked,y_crc_errors,c_crc_errors,crc_bad_lines,framing_errors;
    wire [3:0] status_flags;
    wire [20:0] pass_mask;
    wire [8:0] phase_step;
    wire [3:0] scan_state;
    wire [4:0] selected_index;
    wire [20:0] valid_mask;
    wire [4:0] view_index=selected_index;
    wire [31:0] view_lines,view_y_errors,view_c_errors,view_crc_bad,view_framing;
    phase_scan_v7 #(.BOOT_PHASE_INDEX(BOOT_PHASE_INDEX)) u_status(.clk(status_clk),.mmcm_locked(rx_qualified_lock),.psdone(psdone),.view_index(view_index),
        .event_toggles(event_toggles),.qualified(qualified),.heartbeat(clk_heartbeat),
        .des_reset_n(des_reset_n),.mmcm_reset(mmcm_reset),.enable(scan_enable),
        .psen(psen),.psincdec(psincdec),.user_led(),
        .lines_checked(lines_checked),.y_crc_errors(y_crc_errors),.c_crc_errors(c_crc_errors),.crc_bad_lines(crc_bad_lines),
        .framing_errors(framing_errors),.status_flags(status_flags),.pass_mask(pass_mask),
        .phase_step(phase_step),.state(scan_state),.selected_index(selected_index),
        .valid_mask(valid_mask),.view_lines(view_lines),.view_y_errors(view_y_errors),
        .view_c_errors(view_c_errors),.view_crc_bad(view_crc_bad),.view_framing(view_framing));
    (* KEEP="TRUE" *) wire rx_scan_running=scan_state==9;
    // Phase scan is in CFGMCLK; capture permission cannot be used until RUN.
    wire rx_run_core;
    xpm_cdc_single #(.DEST_SYNC_FF(3),.INIT_SYNC_FF(1),.SIM_ASSERT_CHK(1),.SRC_INPUT_REG(1)) u_run_cdc(
        .src_clk(status_clk),.src_in(rx_scan_running),.dest_clk(coreclk),.dest_out(rx_run_core));
    wire [1:0] qualified_status;
    sdi_rx_scan_vio u_rx_scan_vio(.clk(status_clk),.probe_in0(scan_state),.probe_in1(selected_index),
        .probe_in2(phase_step),.probe_in3(valid_mask),.probe_in4(pass_mask),.probe_in5(lines_checked),
        .probe_in6(y_crc_errors),.probe_in7(c_crc_errors),.probe_in8(crc_bad_lines),
        .probe_in9(framing_errors),.probe_in10(status_flags),.probe_in11(qualified_status));
    // qualified stays in the RX domain; synchronize two independent flags
    // for diagnostics only (not used by memory or capture integrity checks).
    xpm_cdc_array_single #(.DEST_SYNC_FF(3),.INIT_SYNC_FF(1),.SIM_ASSERT_CHK(1),.SRC_INPUT_REG(1),.WIDTH(2)) u_q_cdc(
        .src_clk(coreclk),.src_in(qualified),.dest_clk(status_clk),.dest_out(qualified_status));

    (* ASYNC_REG="TRUE" *) reg [1:0] lock_sync=2'b11;
    always @(posedge clk) lock_sync<={lock_sync[0],ser_lock_n};
    wire serializer_locked_tx=!lock_sync[1]&&!tx_reset;

    // Cross-domain reset/ready levels. FIFO reset is synchronous to its
    // write clock and release waits until BOTH clocks and MIG are ready.
    reg run_interrupted=0;
    (* ASYNC_REG="TRUE" *) reg interrupted_ui_meta=0,interrupted_ui=0;
    always @(posedge ui_clk) begin interrupted_ui_meta<=run_interrupted;interrupted_ui<=interrupted_ui_meta;end
    (* ASYNC_REG="TRUE" *) reg tx_ready_ui_meta=0,tx_ready_ui=0;
    always @(posedge ui_clk) begin tx_ready_ui_meta<=!tx_reset; tx_ready_ui<=tx_ready_ui_meta;end
    wire fifo_reset=ui_rst||!init_calib_complete||!tx_ready_ui||interrupted_ui;
    wire wr_busy,rd_busy,fifo_full,fifo_prog_full,fifo_empty,fifo_overflow,fifo_underflow;
    (* ASYNC_REG="TRUE" *) reg rd_busy_ui_meta=1,rd_busy_ui=1;
    always @(posedge ui_clk) begin rd_busy_ui_meta<=rd_busy;rd_busy_ui<=rd_busy_ui_meta;end
    (* ASYNC_REG="TRUE" *) reg wr_busy_tx_meta=1,wr_busy_tx=1;
    always @(posedge clk) begin wr_busy_tx_meta<=wr_busy;wr_busy_tx<=wr_busy_tx_meta;end
    wire fifo_enable_ui=!fifo_reset&&!wr_busy&&!rd_busy_ui;

    (* KEEP="TRUE" *) wire [9:0] fifo_wr_level;
    (* KEEP="TRUE" *) wire [9:0] fifo_rd_level;
    wire fifo_wr_en,fifo_rd_en;
    wire [319:0] fifo_din,fifo_dout;
    xpm_fifo_async #(
        .CDC_SYNC_STAGES(2),.DOUT_RESET_VALUE("0"),.ECC_MODE("no_ecc"),
        .FIFO_MEMORY_TYPE("block"),.FIFO_READ_LATENCY(0),.FIFO_WRITE_DEPTH(512),
        .FULL_RESET_VALUE(0),.PROG_EMPTY_THRESH(16),.PROG_FULL_THRESH(448),
        .RD_DATA_COUNT_WIDTH(10),.READ_DATA_WIDTH(320),.READ_MODE("fwft"),
        .RELATED_CLOCKS(0),.SIM_ASSERT_CHK(1),.USE_ADV_FEATURES("0707"),
        .WAKEUP_TIME(0),.WRITE_DATA_WIDTH(320),.WR_DATA_COUNT_WIDTH(10)
    ) u_play_fifo (
        .rst(fifo_reset),.wr_clk(ui_clk),.rd_clk(clk),
        .din(fifo_din),.wr_en(fifo_wr_en),.full(fifo_full),
        .prog_full(fifo_prog_full),.wr_rst_busy(wr_busy),.overflow(fifo_overflow),
        .wr_data_count(fifo_wr_level),.dout(fifo_dout),.rd_en(fifo_rd_en),
        .empty(fifo_empty),.rd_rst_busy(rd_busy),.underflow(fifo_underflow),
        .rd_data_count(fifo_rd_level),.sleep(1'b0),.injectsbiterr(1'b0),.injectdbiterr(1'b0),
        .almost_empty(),.almost_full(),.data_valid(),.prog_empty(),.wr_ack(),.sbiterr(),.dbiterr()
    );

    (* KEEP="TRUE" *) wire [2:0] mem_state;
    wire memory_verified,memory_fail;
    (* KEEP="TRUE" *) wire [18:0] frame_written,init_checked;
    (* KEEP="TRUE" *) wire [31:0] ram_read_frames;
    (* KEEP="TRUE" *) wire [47:0] play_bursts;
    (* KEEP="TRUE" *) wire [3:0] mem_error_code;
    (* KEEP="TRUE" *) wire [28:0] bad_address;
    (* KEEP="TRUE" *) wire [63:0] bad_expected,bad_actual;
    (* KEEP="TRUE" *) wire [6:0] pending_reads;
    wire [28:0] p_addr,c_addr;
    wire [2:0] p_cmd,c_cmd;
    wire p_en,p_rdy,p_wren,p_wrdy,p_wend,c_en,c_rdy,c_wren,c_wrdy,c_wend;
    wire [63:0] p_wdf,c_wdf,client_rd_data;
    wire [7:0] p_mask;
    wire p_valid,c_valid,client_rd_end;
    (* KEEP="TRUE" *) wire arb_error;
    (* KEEP="TRUE" *) wire [6:0] arb_pending;
    assign app_wdf_mask=8'd0;
    ddr_capture_arbiter u_arbiter(.clk(ui_clk),.reset(fifo_reset),.tx_low(fifo_wr_level<256),
        .p_addr(p_addr),.p_cmd(p_cmd),.p_en(p_en),.p_rdy(p_rdy),.p_wdf(p_wdf),.p_wren(p_wren),.p_wrdy(p_wrdy),
        .c_addr(c_addr),.c_cmd(c_cmd),.c_en(c_en),.c_rdy(c_rdy),.c_wdf(c_wdf),.c_wren(c_wren),.c_wrdy(c_wrdy),
        .client_rd_data(client_rd_data),.p_valid(p_valid),.c_valid(c_valid),.client_rd_end(client_rd_end),
        .app_addr(app_addr),.app_cmd(app_cmd),.app_en(app_en),.app_rdy(app_rdy),
        .app_wdf_data(app_wdf_data),.app_wdf_wren(app_wdf_wren),.app_wdf_end(app_wdf_end),.app_wdf_rdy(app_wdf_rdy),
        .app_rd_data(app_rd_data),.app_rd_data_valid(app_rd_data_valid),.app_rd_data_end(app_rd_data_end),
        .arb_error(arb_error),.arb_pending(arb_pending));
    (* KEEP="TRUE" *) wire [1:0] play_bank,capture_bank,free_bank,pending_bank;
    (* KEEP="TRUE" *) wire pending_valid,owner_error;
    (* KEEP="TRUE" *) wire [31:0] published_frames,superseded_frames,live_switches,live_read_frames,repeat_frames;
    wire offer_valid,take_pending,capture_publish,capture_busy;
    live_frame_slots u_slots(.clk(ui_clk),.reset(fifo_reset),
        .play_bank(play_bank),.capture_bank(capture_bank),.capture_busy(capture_busy),
        .publish(capture_publish),.take_pending(take_pending),
        .free_bank(free_bank),.pending_bank(pending_bank),.pending_valid(pending_valid),
        .offer_valid(offer_valid),.published_frames(published_frames),
        .superseded_frames(superseded_frames),.owner_error(owner_error));
    ddr_live_player u_player(
        .clk(ui_clk),.reset(fifo_reset),
        .app_rdy(p_rdy),.app_wdf_rdy(p_wrdy),.app_rd_data(client_rd_data),
        .app_rd_data_valid(p_valid),.app_rd_data_end(client_rd_end),
        .app_addr(p_addr),.app_cmd(p_cmd),.app_en(p_en),.app_wdf_data(p_wdf),
        .app_wdf_mask(p_mask),.app_wdf_wren(p_wren),.app_wdf_end(p_wend),
        .fifo_enable(fifo_enable_ui),.fifo_prog_full(fifo_prog_full),.fifo_full(fifo_full),
        .fifo_wr_en(fifo_wr_en),.fifo_din(fifo_din),
        .mem_state(mem_state),.memory_verified(memory_verified),.memory_fail(memory_fail),
        .frame_written(frame_written),.init_checked(init_checked),.ram_read_frames(ram_read_frames),
        .play_bursts(play_bursts),.mem_error_code(mem_error_code),.bad_address(bad_address),
        .bad_expected(bad_expected),.bad_actual(bad_actual),.pending_reads(pending_reads),
        .next_valid(offer_valid),.next_bank(pending_bank),.take_pending(take_pending),
        .play_bank(play_bank),.live_switches(live_switches),.live_read_frames(live_read_frames),.repeat_frames(repeat_frames));
    // The RX FIFO is reset by the existing board/MIG lifetime only, never
    // by input signal loss. In particular, capture does not reset playback.
    wire cap_reset_sync;
    reg [5:0] cap_release=0;
    always @(posedge coreclk) begin
        if(cap_reset_sync) cap_release<=0;
        else if(!cap_release[5]) cap_release<=cap_release+1'b1;
    end
    // Guarantee >=32 recovered-clock cycles of FIFO reset even if RX
    // clock was absent when the board/MIG reset was asserted.
    wire cap_rx_reset=cap_reset_sync||!cap_release[5];
    xpm_cdc_sync_rst #(.DEST_SYNC_FF(4),.INIT(1),.INIT_SYNC_FF(1),.SIM_ASSERT_CHK(1)) u_cap_reset(
        .src_rst(fifo_reset),.dest_clk(coreclk),.dest_rst(cap_reset_sync));
    wire cap_arm,cap_arm_rx,cap_wr_busy,cap_rd_busy,cap_full,cap_prog_full,cap_empty;
    wire cap_wr_en,cap_rd_en,cap_overflow,cap_underflow;
    wire [321:0] cap_din,cap_dout;
    (* KEEP="TRUE" *) wire [9:0] capture_fifo_level;
    xpm_cdc_single #(.DEST_SYNC_FF(3),.INIT_SYNC_FF(1),.SIM_ASSERT_CHK(1),.SRC_INPUT_REG(1)) u_arm_cdc(
        .src_clk(ui_clk),.src_in(cap_arm),.dest_clk(coreclk),.dest_out(cap_arm_rx));
    rx_frame_packets u_packets(.clk(coreclk),.reset(cap_rx_reset||cap_wr_busy),.arm(cap_arm_rx),
        .valid(rx_pair_valid&&rx_run_core&&rx_lock_sync[1]&&enable_sync[1]),
        .sav(rx_sav),.eav(rx_eav),.line_complete(rx_line_complete),.line_good(rx_line_good),.pair_in(rx_pair),
        .fifo_full(cap_full),.fifo_prog_full(cap_prog_full),.fifo_wr_en(cap_wr_en),.fifo_din(cap_din));
    xpm_fifo_async #(.CDC_SYNC_STAGES(2),.DOUT_RESET_VALUE("0"),.ECC_MODE("no_ecc"),
        .FIFO_MEMORY_TYPE("block"),.FIFO_READ_LATENCY(0),.FIFO_WRITE_DEPTH(512),
        .FULL_RESET_VALUE(0),.PROG_EMPTY_THRESH(16),.PROG_FULL_THRESH(448),
        .RD_DATA_COUNT_WIDTH(10),.READ_DATA_WIDTH(322),.READ_MODE("fwft"),.RELATED_CLOCKS(0),
        .SIM_ASSERT_CHK(1),.USE_ADV_FEATURES("0707"),.WAKEUP_TIME(0),.WRITE_DATA_WIDTH(322),.WR_DATA_COUNT_WIDTH(10)) u_cap_fifo(
        .rst(cap_rx_reset),.wr_clk(coreclk),.rd_clk(ui_clk),.din(cap_din),
        .wr_en(cap_wr_en&&!cap_wr_busy&&!cap_full&&!cap_rx_reset),.full(cap_full),.prog_full(cap_prog_full),
        .wr_rst_busy(cap_wr_busy),.overflow(cap_overflow),.wr_data_count(),.dout(cap_dout),.rd_en(cap_rd_en),
        .empty(cap_empty),.rd_rst_busy(cap_rd_busy),.underflow(cap_underflow),.rd_data_count(capture_fifo_level),
        .sleep(1'b0),.injectsbiterr(1'b0),.injectdbiterr(1'b0),.almost_empty(),.almost_full(),
        .data_valid(),.prog_empty(),.wr_ack(),.sbiterr(),.dbiterr());
    reg cap_wr_fault=0;
    always @(posedge coreclk) begin
        if(cap_rx_reset) cap_wr_fault<=0;
        else if(cap_overflow||(cap_wr_en&&cap_full)) cap_wr_fault<=1;
    end
    wire cap_wr_fault_ui;
    xpm_cdc_single #(.DEST_SYNC_FF(3),.INIT_SYNC_FF(1),.SIM_ASSERT_CHK(1),.SRC_INPUT_REG(1)) u_cap_fault_cdc(
        .src_clk(coreclk),.src_in(cap_wr_fault),.dest_clk(ui_clk),.dest_out(cap_wr_fault_ui));
    (* KEEP="TRUE" *) reg capture_fifo_fault=0;
    always @(posedge ui_clk) if(fifo_reset) capture_fifo_fault<=0;
        else if(cap_wr_fault_ui||cap_underflow) capture_fifo_fault<=1;
    (* KEEP="TRUE" *) wire [3:0] capture_state,capture_last_reject;
    (* KEEP="TRUE" *) wire [31:0] capture_attempts,capture_verified,capture_rejected,capture_ram_errors,capture_protocol_errors;
    (* KEEP="TRUE" *) wire [18:0] capture_written,capture_checked;
    (* KEEP="TRUE" *) wire [63:0] capture_write_digest,capture_read_digest;
    (* KEEP="TRUE" *) wire capture_valid;
    ddr_live_capture u_capture(.clk(ui_clk),.reset(fifo_reset),.enable(memory_verified&&!memory_fail&&!arb_error),
        .allow_start(!owner_error),.free_bank(free_bank),.capture_bank(capture_bank),
        .publish(capture_publish),.capture_busy(capture_busy),
        .fifo_busy(cap_rd_busy),.fifo_fault(capture_fifo_fault),.fifo_empty(cap_empty),.fifo_dout(cap_dout),.fifo_rd_en(cap_rd_en),.arm(cap_arm),
        .app_rdy(c_rdy),.app_wdf_rdy(c_wrdy),.app_rd_data_valid(c_valid),.app_rd_data_end(client_rd_end),
        .app_rd_data(client_rd_data),.app_addr(c_addr),.app_cmd(c_cmd),.app_en(c_en),
        .app_wdf_data(c_wdf),.app_wdf_wren(c_wren),.app_wdf_end(c_wend),.capture_state(capture_state),
        .capture_attempts(capture_attempts),.capture_verified(capture_verified),.capture_rejected(capture_rejected),
        .capture_ram_errors(capture_ram_errors),.capture_last_reject(capture_last_reject),
        .capture_written(capture_written),.capture_checked(capture_checked),.capture_write_digest(capture_write_digest),
        .capture_read_digest(capture_read_digest),.capture_valid(capture_valid),.capture_protocol_errors(capture_protocol_errors));
    sdi_rx_capture_vio u_capture_vio(.clk(ui_clk),.probe_in0(capture_state),.probe_in1(capture_attempts),
        .probe_in2(capture_verified),.probe_in3(capture_rejected),.probe_in4(capture_ram_errors),
        .probe_in5(capture_protocol_errors),.probe_in6(capture_last_reject),.probe_in7(capture_written),
        .probe_in8(capture_checked),.probe_in9(capture_write_digest),.probe_in10(capture_read_digest),
        .probe_in11(capture_valid),.probe_in12(capture_fifo_level),.probe_in13(arb_pending),.probe_in14(arb_error),.probe_in15(capture_fifo_fault));

    // All ownership decisions are in the UI domain; VIO is observation only.
    sdi_live_slots_vio u_live_vio(.clk(ui_clk),
        .probe_in0(play_bank),.probe_in1(capture_bank),.probe_in2(free_bank),
        .probe_in3(pending_bank),.probe_in4(pending_valid),.probe_in5(owner_error),
        .probe_in6(published_frames),.probe_in7(superseded_frames),.probe_in8(live_switches),
        .probe_in9(live_read_frames),.probe_in10(repeat_frames));

    reg fifo_overflow_seen=0;
    always @(posedge ui_clk) begin
        if(fifo_reset) fifo_overflow_seen<=0;
        else if(fifo_overflow) fifo_overflow_seen<=1;
    end
    wire memory_error=memory_fail||fifo_overflow_seen||arb_error;
    sdi_ddr_mem_vio u_mem_vio(.clk(ui_clk),
        .probe_in0(mem_state),.probe_in1(frame_written),.probe_in2(init_checked),
        .probe_in3(ram_read_frames),.probe_in4(play_bursts),.probe_in5(mem_error_code),
        .probe_in6(bad_address),.probe_in7(bad_expected),.probe_in8(bad_actual),
        .probe_in9(pending_reads),.probe_in10(fifo_wr_level));

    (* ASYNC_REG="TRUE" *) reg mem_verified_tx_meta=0,mem_verified_tx=0;
    (* ASYNC_REG="TRUE" *) reg mem_error_tx_meta=0,mem_error_tx=0;
    (* ASYNC_REG="TRUE" *) reg interrupted_tx_meta=0,interrupted_tx=0;
    always @(posedge clk) begin
        mem_verified_tx_meta<=memory_verified;mem_verified_tx<=mem_verified_tx_meta;
        mem_error_tx_meta<=memory_error;mem_error_tx<=mem_error_tx_meta;
        interrupted_tx_meta<=run_interrupted;interrupted_tx<=interrupted_tx_meta;
    end
    wire [9:0] active_word,encoded;
    wire active_valid,active_req;
    wire [11:0] raster_x;
    wire [9:0] raster_line;
    wire playing;
    (* KEEP="TRUE" *) wire [2:0] tx_fault_code;
    (* KEEP="TRUE" *) wire [31:0] tx_frames,played_frames,tx_underruns;
    (* KEEP="TRUE" *) wire [47:0] played_words;
    (* KEEP="TRUE" *) wire [9:0] min_fifo_level;
    tx_frame_unpack u_unpack(.clk(clk),.reset(tx_reset),
        .x(raster_x),.line(raster_line),.active_req(active_req),
        .mem_verified(mem_verified_tx),.mem_failed(mem_error_tx||interrupted_tx),
        .fifo_empty(fifo_empty),.fifo_busy(rd_busy||wr_busy_tx),.fifo_level(fifo_rd_level),
        .fifo_dout(fifo_dout),.fifo_rd_en(fifo_rd_en),
        .active_word(active_word),.active_valid(active_valid),.playing(playing),
        .tx_fault_code(tx_fault_code),.tx_frames(tx_frames),.played_frames(played_frames),
        .tx_underruns(tx_underruns),.played_words(played_words),.min_fifo_level(min_fifo_level));
    sdi_hd_ddr_core u_raster(.clk(clk),.reset(tx_reset),.active_word(active_word),
        .active_valid(active_valid),.active_req(active_req),.encoded(encoded),
        .plain_word(),.x(raster_x),.line(raster_line));
    reg fifo_underflow_seen=0;
    always @(posedge clk) begin
        if(tx_reset) fifo_underflow_seen<=0;
        else if(fifo_underflow) fifo_underflow_seen<=1;
    end
    wire tx_error=(tx_fault_code!=0)||fifo_underflow_seen;
    sdi_ddr_tx_vio u_tx_vio(.clk(clk),.probe_in0(tx_frames),.probe_in1(played_frames),
        .probe_in2(tx_underruns),.probe_in3(tx_fault_code),.probe_in4(fifo_rd_level),
        .probe_in5(min_fifo_level),.probe_in6(played_words));

    // Independent CFGMCLK status core works even if a tested clock disappears.
    reg [15:0] ui_div=0,tx_div=0;
    always @(posedge ui_clk) ui_div<=ui_div+1'b1;
    always @(posedge clk) tx_div<=tx_div+1'b1;
    (* ASYNC_REG="TRUE" *) reg [1:0] ui_hb_sync=0,tx_hb_sync=0;
    reg ui_last=0,tx_last=0,ui_seen=0,tx_seen=0;
    reg [22:0] ui_idle=0,tx_idle=0;
    always @(posedge status_clk) begin
        ui_hb_sync<={ui_hb_sync[0],ui_div[15]};ui_last<=ui_hb_sync[1];
        tx_hb_sync<={tx_hb_sync[0],tx_div[15]};tx_last<=tx_hb_sync[1];
        if(ui_last!=ui_hb_sync[1]) begin ui_idle<=0;ui_seen<=1;end
        else if(!(&ui_idle)) ui_idle<=ui_idle+1'b1;
        if(tx_last!=tx_hb_sync[1]) begin tx_idle<=0;tx_seen<=1;end
        else if(!(&tx_idle)) tx_idle<=tx_idle+1'b1;
    end
    (* KEEP="TRUE" *) wire ui_alive=ui_seen&&!(&ui_idle),tx_alive=tx_seen&&!(&tx_idle);
    wire [9:0] raw_status={tx_error,playing,serializer_locked_tx,!tx_reset,mmcm_locked,
                           memory_error,memory_verified,ui_rst,init_calib_complete,ref_locked};
    (* ASYNC_REG="TRUE" *) reg [9:0] status_s1=0,status_s2=0;
    always @(posedge status_clk) begin status_s1<=raw_status;status_s2<=status_s1;end
    (* KEEP="TRUE" *) wire core_ref_locked=status_s2[0],calib_ok=status_s2[1];
    (* KEEP="TRUE" *) wire ui_reset_active=status_s2[2],ram_verified=status_s2[3];
    (* KEEP="TRUE" *) wire ram_fail=status_s2[4],tx_mmcm_ok=status_s2[5];
    (* KEEP="TRUE" *) wire tx_ready_status=status_s2[6],serializer_lock=status_s2[7];
    (* KEEP="TRUE" *) wire playback_active=status_s2[8],tx_fail=status_s2[9];
    wire established=core_ref_locked&&ui_alive&&calib_ok&&!ui_reset_active&&
                     tx_mmcm_ok&&tx_alive&&tx_ready_status;
    reg was_established=0;
    always @(posedge status_clk) begin
        if(established) was_established<=1;
        if(was_established&&!established) run_interrupted<=1;
    end
    sdi_ddr_status_vio u_status_vio(.clk(status_clk),.probe_in0(core_ref_locked),
        .probe_in1(ui_alive),.probe_in2(calib_ok),.probe_in3(ui_reset_active),
        .probe_in4(ram_verified),.probe_in5(ram_fail),.probe_in6(tx_mmcm_ok),
        .probe_in7(tx_alive),.probe_in8(tx_ready_status),.probe_in9(serializer_lock),
        .probe_in10(playback_active),.probe_in11(tx_fail),.probe_in12(run_interrupted));
    reg [25:0] blink=0;
    always @(posedge status_clk) blink<=blink+1'b1;
    // Active-low LED: fast error, solid healthy color playback, slow waiting.
    assign user_led=(ram_fail||tx_fail||run_interrupted)?blink[21]:
                    (!core_ref_locked||!tx_mmcm_ok)?1'b1:
                    (established&&ram_verified&&playback_active&&serializer_lock)?1'b0:blink[24];
    // Each rising edge sends bits [4:0]; falling edge sends [9:5].
    wire [4:0] tx_se;
    genvar i;
    generate for(i=0;i<5;i=i+1) begin : lane
        ODDR #(.DDR_CLK_EDGE("SAME_EDGE"),.SRTYPE("SYNC")) u_ddr
          (.C(clk),.CE(1'b1),.D1(encoded[i]),.D2(encoded[i+5]),.Q(tx_se[i]),.R(1'b0),.S(1'b0));
        OBUFDS #(.IOSTANDARD("LVDS_25")) u_obuf
          (.I(tx_se[i]),.O(tx_p[i]),.OB(tx_n[i]));
    end endgenerate
    wire tx_clk_se;
    ODDR #(.DDR_CLK_EDGE("SAME_EDGE"),.SRTYPE("SYNC")) u_forward
      (.C(clk),.CE(1'b1),.D1(1'b1),.D2(1'b0),.Q(tx_clk_se),.R(1'b0),.S(1'b0));
    OBUFDS #(.IOSTANDARD("LVDS_25")) u_clkout
      (.I(tx_clk_se),.O(tx_clk_p),.OB(tx_clk_n));
endmodule
