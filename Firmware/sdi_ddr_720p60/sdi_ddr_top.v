// Upgrade top: retain verified physical interface and active-low MIG reset.
module sdi_ddr_top #(parameter integer MIG_RESET_ACTIVE_LOW=1)(
    input wire y1_clk,
    input wire sdi_clk_p,sdi_clk_n,
    output wire [4:0] tx_p,tx_n,
    output wire tx_clk_p,tx_clk_n,
    input wire ser_lock_n,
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
    assign des_reset_n=1'b0; // receiver intentionally unused in this stage
    assign ser_cs=1'b1;assign des_cs=1'b0;assign sfp_tx_dis_ctrl=1'b0;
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
    ddr_frame_player u_player(
        .clk(ui_clk),.reset(fifo_reset),
        .app_rdy(app_rdy),.app_wdf_rdy(app_wdf_rdy),.app_rd_data(app_rd_data),
        .app_rd_data_valid(app_rd_data_valid),.app_rd_data_end(app_rd_data_end),
        .app_addr(app_addr),.app_cmd(app_cmd),.app_en(app_en),.app_wdf_data(app_wdf_data),
        .app_wdf_mask(app_wdf_mask),.app_wdf_wren(app_wdf_wren),.app_wdf_end(app_wdf_end),
        .fifo_enable(fifo_enable_ui),.fifo_prog_full(fifo_prog_full),.fifo_full(fifo_full),
        .fifo_wr_en(fifo_wr_en),.fifo_din(fifo_din),
        .mem_state(mem_state),.memory_verified(memory_verified),.memory_fail(memory_fail),
        .frame_written(frame_written),.init_checked(init_checked),.ram_read_frames(ram_read_frames),
        .play_bursts(play_bursts),.mem_error_code(mem_error_code),.bad_address(bad_address),
        .bad_expected(bad_expected),.bad_actual(bad_actual),.pending_reads(pending_reads));
    reg fifo_overflow_seen=0;
    always @(posedge ui_clk) begin
        if(fifo_reset) fifo_overflow_seen<=0;
        else if(fifo_overflow) fifo_overflow_seen<=1;
    end
    wire memory_error=memory_fail||fifo_overflow_seen;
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
