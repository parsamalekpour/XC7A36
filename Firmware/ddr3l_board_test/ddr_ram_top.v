// Phase 2 wrapper. The MIG IP must be generated and pin-validated in
// the user's Vivado version. Read README before attempting this build.
module ddr_ram_top #(parameter integer BURST_BITS=21)(
    input wire y1_clk,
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
    // Async assert, release after >= 2^20 CFG cycles (~10 ms at 100MHz).
    (* ASYNC_REG="TRUE" *) reg [1:0] ref_release=0;
    always @(posedge status_clk or negedge ref_locked)
        if(!ref_locked) ref_release<=0;
        else ref_release<={ref_release[0],1'b1};
    reg [20:0] reset_delay=0;
    always @(posedge status_clk or negedge ref_locked)
        if(!ref_locked) reset_delay<=0;
        else if(!ref_release[1]) reset_delay<=0;
        else if(!reset_delay[20]) reset_delay<=reset_delay+1'b1;
    wire sys_rst = reset_delay[20];

    wire ui_clk,ui_rst,init_calib_complete;
    wire [28:0] app_addr;
    wire [2:0] app_cmd;
    wire app_en,app_rdy,app_wdf_wren,app_wdf_end,app_wdf_rdy;
    wire [63:0] app_wdf_data,app_rd_data;
    wire [7:0] app_wdf_mask;
    wire app_rd_data_valid,app_rd_data_end;
    // Required MIG customization: native UI, x8 single rank, BL8,
    // 4:1 and 400MHz memory clock, no-buffer sys/ref, active-high reset.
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
    wire [2:0] test_state;
    wire pass_done,fail;
    wire [1:0] passes,error_code;
    wire [26:0] written_bursts,checked_bursts;
    wire [28:0] bad_address;
    wire [63:0] bad_expected,bad_actual;
    ram_test_engine #(.BURST_BITS(BURST_BITS)) u_test (
        .clk(ui_clk),.reset(ui_rst),.calibrated(init_calib_complete),
        .app_rdy(app_rdy),.app_wdf_rdy(app_wdf_rdy),.app_rd_data(app_rd_data),
        .app_rd_data_valid(app_rd_data_valid),.app_rd_data_end(app_rd_data_end),
        .app_addr(app_addr),.app_cmd(app_cmd),.app_en(app_en),.app_wdf_data(app_wdf_data),
        .app_wdf_mask(app_wdf_mask),.app_wdf_wren(app_wdf_wren),.app_wdf_end(app_wdf_end),
        .state(test_state),.pass_done(pass_done),.fail(fail),.passes(passes),
        .written_bursts(written_bursts),.checked_bursts(checked_bursts),
        .bad_address(bad_address),.bad_expected(bad_expected),.bad_actual(bad_actual),.error_code(error_code));
    // UI-domain debug data. Independent status core remains on CFGMCLK.
    ram_data_vio u_data_vio(.clk(ui_clk),.probe_in0(test_state),.probe_in1(passes),
        .probe_in2(written_bursts),.probe_in3(checked_bursts),.probe_in4(bad_address),
        .probe_in5(bad_expected),.probe_in6(bad_actual),.probe_in7(error_code));
    reg [15:0] ui_div=0;
    always @(posedge ui_clk) ui_div<=ui_div+1'b1;
    wire [3:0] raw_status={fail,pass_done,init_calib_complete,ref_locked};
    (* ASYNC_REG="TRUE" *) reg [3:0] s1=0,s2=0;
    (* ASYNC_REG="TRUE" *) reg [1:0] heartbeat_sync=0;
    reg hb_last=0;
    reg [22:0] activity=0;
    always @(posedge status_clk) begin
        s1<=raw_status; s2<=s1;
        heartbeat_sync<={heartbeat_sync[0],ui_div[15]}; hb_last<=heartbeat_sync[1];
        if(heartbeat_sync[1]!=hb_last) activity<=0;
        else if(!(&activity)) activity<=activity+1'b1;
    end
    wire core_ref_locked=s2[0],calib_ok=s2[1],ram_pass=s2[2],ram_fail=s2[3];
    // Require at least one transition before declaring the UI alive.
    reg hb_seen=0;
    always @(posedge status_clk) if(heartbeat_sync[1]!=hb_last) hb_seen<=1;
    wire ui_alive=hb_seen&&!(&activity);
    ram_status_vio u_status_vio(.clk(status_clk),.probe_in0(core_ref_locked),
        .probe_in1(ui_alive),.probe_in2(calib_ok),.probe_in3(ram_pass),.probe_in4(ram_fail));
    reg [25:0] blink=0;
    always @(posedge status_clk) blink<=blink+1'b1;
    assign user_led=!core_ref_locked?1'b1:
                    (ram_fail?blink[21]:
                    (calib_ok&&ui_alive&&ram_pass)?1'b0:blink[24]);
    assign ser_reset_n=0;assign des_reset_n=0;assign ser_cs=0;assign des_cs=0;assign sfp_tx_dis_ctrl=0;
endmodule
