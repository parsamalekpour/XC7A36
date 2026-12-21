module sdi_test_top (
    input wire sdi_clk_p, sdi_clk_n,
    output wire [4:0] tx_p, tx_n,
    output wire tx_clk_p, tx_clk_n,
    output wire ser_reset_n, des_reset_n,
    output wire ser_cs, des_cs,
    input wire ser_lock_n,
    output wire user_led
);
    wire refclk_ibuf, refclk_global;
    wire mmcm_fast, mmcm_fabric, mmcm_fb, mmcm_fb_buf, mmcm_locked;
    wire clk, clk297;
    // Same physical reference and input configuration as verified 720p60.
    IBUFDS #(.IOSTANDARD("LVDS_25"),.DIFF_TERM("FALSE")) u_ibuf
      (.I(sdi_clk_p),.IB(sdi_clk_n),.O(refclk_ibuf));
    BUFG u_bufg(.I(refclk_ibuf),.O(refclk_global));
    // VCO 891 MHz; two phase-aligned outputs 297 MHz and 148.5 MHz.
    // Both OSERDES clocks use BUFGs from the same MMCM, per UG471.
    MMCME2_BASE #(
        .BANDWIDTH("OPTIMIZED"), .CLKIN1_PERIOD(6.7340067),
        .DIVCLK_DIVIDE(1), .CLKFBOUT_MULT_F(6.0),
        .CLKOUT0_DIVIDE_F(3.0), .CLKOUT0_PHASE(0.0),
        .CLKOUT1_DIVIDE(6), .CLKOUT1_PHASE(0.0),
        .CLKOUT0_DUTY_CYCLE(0.5), .CLKOUT1_DUTY_CYCLE(0.5),
        .STARTUP_WAIT("FALSE")
    ) u_mmcm (
        .CLKIN1(refclk_global),.CLKFBIN(mmcm_fb_buf),
        .CLKFBOUT(mmcm_fb),.CLKOUT0(mmcm_fast),.CLKOUT1(mmcm_fabric),
        .LOCKED(mmcm_locked),.PWRDWN(1'b0),.RST(1'b0)
    );
    BUFG u_fb(.I(mmcm_fb),.O(mmcm_fb_buf));
    BUFG u_fast(.I(mmcm_fast),.O(clk297));
    BUFG u_fabric(.I(mmcm_fabric),.O(clk));

    // Synchronous release of all OSERDES resets in CLKDIV domain.
    // Start TXCLK while holding the external serializer in reset.
    (* ASYNC_REG="TRUE" *) reg [3:0] mmcm_ready=0;
    always @(posedge clk or negedge mmcm_locked)
        if(!mmcm_locked) mmcm_ready<=0;
        else mmcm_ready<={mmcm_ready[2:0],1'b1};
    wire serdes_reset = !mmcm_ready[3];
    reg [23:0] startup=0;
    always @(posedge clk) begin
        if(serdes_reset) startup<=0;
        else if(!startup[23]) startup<=startup+1'b1;
    end
    wire reset=serdes_reset || !startup[23]; // about 56.5 ms
    assign ser_reset_n=!reset;
    assign des_reset_n=1'b0;
    assign ser_cs=1'b1;
    assign des_cs=1'b0;

    // Same lock-qualified active-low LED as the known-good project.
    (* ASYNC_REG="TRUE" *) reg [1:0] lock_sync=2'b11;
    always @(posedge clk) lock_sync<={lock_sync[0],ser_lock_n};
    reg [26:0] clk_counter=0;
    always @(posedge clk)
        if(reset) clk_counter<=0;
        else clk_counter<=clk_counter+1'b1;
    assign user_led=(reset || lock_sync[1])?1'b1:clk_counter[26];

    wire [19:0] encoded;
    sdi_3g_pattern_core u_pattern(.clk(clk),.reset(reset),
        .plain_pair(),.encoded_pair(encoded),.x(),.line());

    // Each fabric edge provides two consecutive 10-bit words C then Y.
    // D1..D4 are sent in that order, one every 297 MHz half-cycle:
    // C[4:0], C[9:5], Y[4:0], Y[9:5] (after continuous scrambling).
    wire [4:0] tx_se;
    genvar i;
    generate for(i=0;i<5;i=i+1) begin:lane
        OSERDESE2 #(
            .DATA_RATE_OQ("DDR"),.DATA_RATE_TQ("SDR"),
            .DATA_WIDTH(4),.TRISTATE_WIDTH(1),.SERDES_MODE("MASTER"),
            .INIT_OQ(1'b0),.SRVAL_OQ(1'b0)
        ) u_oserdes (
            .CLK(clk297),.CLKDIV(clk),.RST(serdes_reset),.OCE(1'b1),
            .D1(encoded[i]),.D2(encoded[i+5]),.D3(encoded[i+10]),.D4(encoded[i+15]),
            .D5(1'b0),.D6(1'b0),.D7(1'b0),.D8(1'b0),
            .OQ(tx_se[i]),.OFB(),.TQ(),.TFB(),.TBYTEOUT(),
            .T1(1'b0),.T2(1'b0),.T3(1'b0),.T4(1'b0),.TCE(1'b0),.TBYTEIN(1'b0),
            .SHIFTIN1(1'b0),.SHIFTIN2(1'b0),.SHIFTOUT1(),.SHIFTOUT2()
        );
        OBUFDS #(.IOSTANDARD("LVDS_25")) u_obuf
          (.I(tx_se[i]),.O(tx_p[i]),.OB(tx_n[i]));
    end endgenerate

    // Forward a 297 MHz clock using the SAME OSERDES structure, so its
    // rising/falling transitions align with data transitions as LMH0340
    // expects (TI AN-1988). Do not center-shift the clock by 90 degrees.
    wire tx_clk_se;
    OSERDESE2 #(
        .DATA_RATE_OQ("DDR"),.DATA_RATE_TQ("SDR"),
        .DATA_WIDTH(4),.TRISTATE_WIDTH(1),.SERDES_MODE("MASTER"),
        .INIT_OQ(1'b0),.SRVAL_OQ(1'b0)
    ) u_forward (
        .CLK(clk297),.CLKDIV(clk),.RST(serdes_reset),.OCE(1'b1),
        .D1(1'b1),.D2(1'b0),.D3(1'b1),.D4(1'b0),
        .D5(1'b0),.D6(1'b0),.D7(1'b0),.D8(1'b0),
        .OQ(tx_clk_se),.OFB(),.TQ(),.TFB(),.TBYTEOUT(),
        .T1(1'b0),.T2(1'b0),.T3(1'b0),.T4(1'b0),.TCE(1'b0),.TBYTEIN(1'b0),
        .SHIFTIN1(1'b0),.SHIFTIN2(1'b0),.SHIFTOUT1(),.SHIFTOUT2()
    );
    OBUFDS #(.IOSTANDARD("LVDS_25")) u_clkout
      (.I(tx_clk_se),.O(tx_clk_p),.OB(tx_clk_n));
endmodule
