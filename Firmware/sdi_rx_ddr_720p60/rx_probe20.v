module rx_probe20(
    input wire clk,enable, input wire [19:0] raw,
    output wire [9:0] event_toggles,
    output wire [1:0] qualified,
    output wire clk_heartbeat,
    output wire [19:0] selected_pair,
    output wire selected_valid,selected_sav,selected_eav,selected_line_complete,selected_line_good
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
    wire valid0,sav0,eav0,valid1,sav1,eav1,complete0,complete1,good0,good1;
    wire unique_qualified=(qualified==2'b01||qualified==2'b10);
    assign selected_pair=qualified[1]?word1:word0;
    assign selected_valid=unique_qualified&&(qualified[1]?valid1:valid0);
    assign selected_sav=qualified[1]?sav1:sav0;
    assign selected_eav=qualified[1]?eav1:eav0;
    assign selected_line_complete=qualified[1]?complete1:complete0;
    assign selected_line_good=qualified[1]?good1:good0;
    hd_align20 u_a0(.clk(clk),.enable(enable),.raw(raw),.pair_out(word0),.valid(valid0),.sav_end(sav0),.eav_end(eav0));
    hd_align20 u_a1(.clk(clk),.enable(enable),.raw(raw_reverse),.pair_out(word1),.valid(valid1),.sav_end(sav1),.eav_end(eav1));
    line_crc20 u_c0(.clk(clk),.valid(valid0),.sav_end(sav0),.eav_end(eav0),.pair_in(word0),
                       .qualified(qualified[0]),.event_toggle(event_toggles[4:0]),.line_complete(complete0),.line_good(good0));
    line_crc20 u_c1(.clk(clk),.valid(valid1),.sav_end(sav1),.eav_end(eav1),.pair_in(word1),
                       .qualified(qualified[1]),.event_toggle(event_toggles[9:5]),.line_complete(complete1),.line_good(good1));
endmodule
