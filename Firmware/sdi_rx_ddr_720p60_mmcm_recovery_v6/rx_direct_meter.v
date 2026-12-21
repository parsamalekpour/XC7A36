// Optional independent frequency meter. Input BUFG added at top ONLY
// when RX_DIRECT_METER=1. Each toggle represents exactly 32 clock edges.
// No multibit counter is transferred between clock domains.
module rx_direct_meter(
 input wire raw_clk,ref_clk,status_clk,
 output reg [15:0] raw_ticks=0,ref_ticks=0,
 output reg meter_valid=0,
 output reg [31:0] meter_windows=0
);
 reg [4:0] raw_div=0,ref_div=0;
 reg raw_toggle=0,ref_toggle=0;
 always @(posedge raw_clk) begin
  raw_div<=raw_div+1'b1;
  if(&raw_div) raw_toggle<=~raw_toggle;
 end
 always @(posedge ref_clk) begin
  ref_div<=ref_div+1'b1;
  if(&ref_div) ref_toggle<=~ref_toggle;
 end
 (* ASYNC_REG="TRUE" *) reg [2:0] raw_sync=0,ref_sync=0;
 always @(posedge status_clk) begin
  raw_sync<={raw_sync[1:0],raw_toggle};
  ref_sync<={ref_sync[1:0],ref_toggle};
 end
 reg raw_prev=0,ref_prev=0;
 wire raw_event=raw_sync[2]^raw_prev;
 wire ref_event=ref_sync[2]^ref_prev;
 reg [16:0] window=0;
 reg [15:0] rcount=0,fcount=0;
 always @(posedge status_clk) begin
  raw_prev<=raw_sync[2];ref_prev<=ref_sync[2];window<=window+1'b1;
  if(&window) begin
   raw_ticks<=rcount+raw_event;
   ref_ticks<=fcount+ref_event;
   rcount<=0;fcount<=0;
   meter_valid<=1;
   if(!(&meter_windows)) meter_windows<=meter_windows+1'b1;
  end else begin
   rcount<=rcount+raw_event;fcount<=fcount+ref_event;
  end
 end
endmodule
