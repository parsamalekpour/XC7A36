// Reference clock = known board oscillator Y3 (148.5 MHz).
// Count BOTH transitions of rxclk/16 during a 1 ms reference window.
// Expected counts: SD 3375, HD 18562.5, 3G 37125.
module rate_meter(
    input wire refclk,rx_divided,
    output reg [2:0] rate=0,  // one-hot SD,HD,3G respectively
    output reg ref_heartbeat=0
);
    (* ASYNC_REG="TRUE" *) reg [1:0] div_sync=0;
    reg div_prev=0;
    reg [17:0] window=0;
    reg [15:0] edges=0;
    wire edge_seen=div_sync[1]^div_prev;
    wire [15:0] total=edges+edge_seen;
    always @(posedge refclk) begin
        div_sync<={div_sync[0],rx_divided};
        div_prev<=div_sync[1];
        if(window==18'd148499) begin
            window<=0;
            edges<=0;
            // Windows allow oscillator tolerances and both integer/fractional rates.
            if(total>=16'd3200 && total<=16'd3550) rate<=3'b001;
            else if(total>=16'd17600 && total<=16'd19500) rate<=3'b010;
            else if(total>=16'd35200 && total<=16'd39000) rate<=3'b100;
            else rate<=0;
            ref_heartbeat<=~ref_heartbeat;
        end else begin
            window<=window+1'b1;
            if(edge_seen && !(&edges)) edges<=edges+1'b1;
        end
    end
endmodule
