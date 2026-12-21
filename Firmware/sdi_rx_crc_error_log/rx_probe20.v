module rx_probe20(
    input wire clk,enable, input wire [19:0] raw,
    output wire [9:0] event_toggles,
    output wire [1:0] qualified,
    output wire clk_heartbeat,
    output wire [1:0] diag_pulse,
    output wire [87:0] diag_data0,diag_data1
);
    reg [15:0] clk_count=0;
    always @(posedge clk) if(enable) clk_count<=clk_count+1'b1;
    assign clk_heartbeat=clk_count[15];
    wire [19:0] raw_reverse;
    genvar i;
    generate for(i=0;i<20;i=i+1) begin: reverse_lane
        // Reverse bit order inside each 5-bit DDR edge, not the edge order.
        assign raw_reverse[i]=raw[(i/5)*5+4-(i%5)];
    end endgenerate
    wire [19:0] word0,word1;
    wire valid0,sav0,eav0,valid1,sav1,eav1;
    hd_align20 u_a0(.clk(clk),.enable(enable),.raw(raw),.pair_out(word0),.valid(valid0),.sav_end(sav0),.eav_end(eav0));
    hd_align20 u_a1(.clk(clk),.enable(enable),.raw(raw_reverse),.pair_out(word1),.valid(valid1),.sav_end(sav1),.eav_end(eav1));
    line_crc20 u_c0(.clk(clk),.valid(valid0),.sav_end(sav0),.eav_end(eav0),.pair_in(word0),
                       .qualified(qualified[0]),.event_toggle(event_toggles[4:0]),
                       .diag_pulse(diag_pulse[0]),.diag_data(diag_data0));
    line_crc20 u_c1(.clk(clk),.valid(valid1),.sav_end(sav1),.eav_end(eav1),.pair_in(word1),
                       .qualified(qualified[1]),.event_toggle(event_toggles[9:5]),
                       .diag_pulse(diag_pulse[1]),.diag_data(diag_data1));
endmodule
