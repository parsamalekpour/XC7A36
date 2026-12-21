module sdi_test_top (
    input wire sdi_clk_p, sdi_clk_n,
    output wire [4:0] tx_p, tx_n,
    output wire tx_clk_p, tx_clk_n,
    output wire ser_reset_n, des_reset_n,
    output wire ser_cs, des_cs,
    input wire ser_lock_n,
    output wire user_led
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
    wire reset = !mmcm_ready[1] || !startup[23]; // ~56.5 ms after MMCM locks
    assign ser_reset_n = !reset;
    assign des_reset_n = 1'b0; // keep unused receiver in reset for this test
    assign ser_cs = 1'b1;
    assign des_cs = 1'b0;
    // Active-low LED: illuminate only after startup and serializer PLL lock.
    (* ASYNC_REG="TRUE" *) reg [1:0] lock_sync = 2'b11;
    always @(posedge clk) lock_sync <= {lock_sync[0],ser_lock_n};
    reg [26:0] clk_counter = 0;
    always @(posedge clk) begin
        if (reset) clk_counter <= 0;
        else clk_counter <= clk_counter + 1'b1;
    end
    assign user_led = (reset || lock_sync[1]) ? 1'b1 : clk_counter[26];
    wire [9:0] encoded;
    sdi_hd_pattern_core u_pattern(.clk(clk),.reset(reset),.encoded(encoded),
      .plain_word(),.x(),.line());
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
