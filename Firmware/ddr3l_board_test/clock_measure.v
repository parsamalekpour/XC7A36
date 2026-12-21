// Count divided Y1 and known-working Y3 oscillators during the same
// independent CFGMCLK window. No high-speed probe or SDI source needed.
module clock_measure #(
    parameter integer DIV_BITS=11,
    parameter integer WINDOW_BITS=24
)(
    input wire y1_clk,y3_clk,status_clk,
    output reg [23:0] y1_edges=0,y3_edges=0,
    output reg measurement_valid=0,
    output reg clock_good=0
);
    reg [DIV_BITS-1:0] d1=0,d3=0;
    always @(posedge y1_clk) d1<=d1+1'b1;
    always @(posedge y3_clk) d3<=d3+1'b1;
    (* ASYNC_REG="TRUE" *) reg [1:0] q1=0,q3=0;
    reg p1=0,p3=0;
    reg [WINDOW_BITS-1:0] window=0;
    reg [23:0] c1=0,c3=0;
    wire edge1=q1[1]&&!p1,edge3=q3[1]&&!p3;
    wire [23:0] n1=c1+edge1,n3=c3+edge3;
    // 3*f1/f3 is nominally 2.0202. Wide tolerance for bring-up.
    // Approx 95.9..102.1 MHz with correct 148.5MHz Y3.
    wire [25:0] triple={2'b0,n1}+({2'b0,n1}<<1);
    wire [25:0] twice={2'b0,n3}<<1;
    wire [25:0] tolerance={2'b0,n3}>>4;
    always @(posedge status_clk) begin
        q1<={q1[0],d1[DIV_BITS-1]};
        q3<={q3[0],d3[DIV_BITS-1]};
        p1<=q1[1]; p3<=q3[1];
        window<=window+1'b1;
        if(&window) begin
            y1_edges<=n1; y3_edges<=n3;
            measurement_valid<=1;
            clock_good<=n1>=100&&n3>=100&&
                        triple>=twice-tolerance&&triple<=twice+tolerance;
            c1<=0; c3<=0;
        end else begin c1<=n1; c3<=n3; end
    end
endmodule
