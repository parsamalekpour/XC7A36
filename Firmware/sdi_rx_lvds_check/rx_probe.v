// RX-clock domain: activity on every lane plus SD/HD TRS checks.
module rx_probe(
    input wire rxclk,
    input wire [4:0] rise_data, fall_data,
    output wire [7:0] heartbeat
);
    reg [15:0] clk_count=0;
    reg [4:0] last_fall=0;
    always @(posedge rxclk) begin
        clk_count <= clk_count+1'b1;
        last_fall <= fall_data;
    end
    assign heartbeat[0]=clk_count[15];
    genvar i;
    generate for(i=0;i<5;i=i+1) begin: activity
        reg [7:0] changes=0;
        always @(posedge rxclk)
            if ((rise_data[i] != last_fall[i]) || (fall_data[i] != rise_data[i]))
                changes<=changes+1'b1;
        assign heartbeat[i+1]=changes[7];
    end endgenerate
    // Try both RX0-first and RX4-first lane order. A half-word phase
    // ambiguity is handled by the all-10-bit-phase search in trs_scan.
    wire [9:0] raw_forward = {fall_data,rise_data};
    wire [9:0] raw_reverse = {fall_data[0],fall_data[1],fall_data[2],fall_data[3],fall_data[4],
                              rise_data[0],rise_data[1],rise_data[2],rise_data[3],rise_data[4]};
    wire sav0,eav0,sav1,eav1;
    trs_scan u_scan0(.clk(rxclk),.raw(raw_forward),.sav(sav0),.eav(eav0));
    trs_scan u_scan1(.clk(rxclk),.raw(raw_reverse),.sav(sav1),.eav(eav1));
    reg [3:0] sav_events=0,eav_events=0;
    always @(posedge rxclk) begin
        if(sav0 || sav1) sav_events<=sav_events+1'b1;
        if(eav0 || eav1) eav_events<=eav_events+1'b1;
    end
    // Bit 3 changes once per eight events. Repeated timing words needed
    // for a persistent indication, rather than a single coincidental hit.
    assign heartbeat[6]=sav_events[3];
    assign heartbeat[7]=eav_events[3];
endmodule
