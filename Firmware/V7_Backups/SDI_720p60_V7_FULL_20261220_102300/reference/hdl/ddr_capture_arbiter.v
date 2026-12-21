// Two native clients. One elastic command register isolates producer logic
// and HOLDS address/cmd stable under MIG backpressure. WDF owners are never
// concurrent by construction (capture only starts after player verifies).
// Ordered MIG returns are tagged when the native read command is accepted.
module ddr_capture_arbiter(
 input wire clk,reset,tx_low,
 input wire [28:0] p_addr,c_addr,input wire [2:0] p_cmd,c_cmd,
 input wire p_en,c_en,output wire p_rdy,c_rdy,
 input wire [63:0] p_wdf,c_wdf,input wire p_wren,c_wren,
 output wire p_wrdy,c_wrdy,
 output reg [63:0] client_rd_data=0,output reg p_valid=0,c_valid=0,client_rd_end=0,
 output reg [28:0] app_addr=0,output reg [2:0] app_cmd=0,output reg app_en=0,
 input wire app_rdy,input wire app_wdf_rdy,
 output wire [63:0] app_wdf_data,output wire app_wdf_wren,app_wdf_end,
 input wire [63:0] app_rd_data,input wire app_rd_data_valid,app_rd_data_end,
 output reg arb_error=0,output reg [6:0] arb_pending=0
);
 reg slot_capture=0,turn_capture=0;
 reg [6:0] chunk_count=0;
 reg [2:0] idle_count=0;
 wire slot_ready=!app_en||app_rdy;
 // Prefer 128-command bursts, matching the successful bandwidth test.
 // Briefly tolerate producer bubbles rather than turning the DDR bus
 // around on every group. TX low-water takes priority immediately.
 wire preferred_ready=turn_capture?c_en:p_en;
 wire alternate_ready=turn_capture?p_en:c_en;
 wire idle_expired=idle_count==4;
 wire grant_any=(tx_low&&p_en)||preferred_ready||(alternate_ready&&idle_expired);
 wire choose_c=!(tx_low&&p_en)&&(preferred_ready?turn_capture:!turn_capture);
 assign c_rdy=!reset&&slot_ready&&grant_any&&choose_c&&c_en;
 assign p_rdy=!reset&&slot_ready&&grant_any&&!choose_c&&p_en;
 wire select_wdf_c=c_wren&&!p_wren;
 assign app_wdf_data=select_wdf_c?c_wdf:p_wdf;
 assign app_wdf_wren=!reset&&(p_wren||c_wren);
 assign app_wdf_end=app_wdf_wren;
 assign p_wrdy=!reset&&app_wdf_rdy&&!select_wdf_c;
 assign c_wrdy=!reset&&app_wdf_rdy&&select_wdf_c;
 reg tags[0:63];
 reg [5:0] head=0,tail=0;
 wire push=app_en&&app_rdy&&app_cmd==3'b001;
 wire pop=app_rd_data_valid&&arb_pending!=0;
 always @(posedge clk) begin
  if(reset) begin
   app_en<=0;app_addr<=0;app_cmd<=0;slot_capture<=0;turn_capture<=0;chunk_count<=0;idle_count<=0;
   head<=0;tail<=0;arb_pending<=0;arb_error<=0;p_valid<=0;c_valid<=0;client_rd_end<=0;
  end else begin
   if(slot_ready) begin
    app_en<=p_rdy||c_rdy;
    if(p_rdy||c_rdy) begin
     app_addr<=c_rdy?c_addr:p_addr;app_cmd<=c_rdy?c_cmd:p_cmd;
     slot_capture<=c_rdy;
     idle_count<=0;
     if(c_rdy!=turn_capture) begin turn_capture<=c_rdy;chunk_count<=1;end
     else if(&chunk_count) begin turn_capture<=!turn_capture;chunk_count<=0;end
     else chunk_count<=chunk_count+1'b1;
    end else if(!preferred_ready&&alternate_ready&&!idle_expired) idle_count<=idle_count+1'b1;
    else if(!alternate_ready) idle_count<=0;
   end
   if(push) begin tags[tail]<=slot_capture;tail<=tail+1'b1;end
   p_valid<=pop&&!tags[head];c_valid<=pop&&tags[head];
   if(pop) begin head<=head+1'b1;client_rd_data<=app_rd_data;client_rd_end<=app_rd_data_end;end
   case({push,pop})
    2'b10:arb_pending<=arb_pending+1'b1;
    2'b01:arb_pending<=arb_pending-1'b1;
    default:;
   endcase
   if((app_rd_data_valid&&!pop)||(push&&!pop&&arb_pending==64)||
      (p_wren&&c_wren)) arb_error<=1;
  end
 end
endmodule
