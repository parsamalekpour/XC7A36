// One snapshot attempt at a time, while proven playback keeps running.
// Writes occupy one allocated 4 MiB live bank; then issue ordered readback.
// A good frame requires GOOD marker, exactly 288000 beats, no errors and
// matching 64-bit rolling diagnostic fingerprint. Not an ECC guarantee.
module ddr_live_capture #(parameter [18:0] BURSTS=19'd288000)(
 input wire clk,reset,enable,fifo_busy,fifo_empty,fifo_fault,
 input wire allow_start,input wire [1:0] free_bank,
 output reg [1:0] capture_bank=0,output reg publish=0,output wire capture_busy,
 input wire [321:0] fifo_dout,
 output wire fifo_rd_en,output wire arm,
 input wire app_rdy,app_wdf_rdy,app_rd_data_valid,app_rd_data_end,
 input wire [63:0] app_rd_data,
 output wire [28:0] app_addr,output wire [2:0] app_cmd,output wire app_en,
 output wire [63:0] app_wdf_data,output wire app_wdf_wren,app_wdf_end,
 output reg [3:0] capture_state=0,output reg [31:0] capture_attempts=0,
 output reg [31:0] capture_verified=0,capture_rejected=0,capture_ram_errors=0,
 output reg [3:0] capture_last_reject=0,
 output reg [18:0] capture_written=0,capture_checked=0,
 output reg [63:0] capture_write_digest=0,capture_read_digest=0,
 output reg capture_valid=0,output reg [31:0] capture_protocol_errors=0
);
 localparam WAIT_START=0,WRITE_DATA=1,DRAIN=2,READBACK=3,CHECK=4,COOLDOWN=5,FAULT=6;
 localparam DATA=2'd0,START=2'd1,GOOD=2'd2,BAD=2'd3;
 reg [18:0] data_count=0,read_requests=0;
 reg [5:0] outstanding=0;
 reg [2:0] wdf_ahead=0;
 reg [319:0] group_data=0;
 reg [2:0] group_left=0;
 reg terminal_good=0;
 reg [6:0] cooldown=0;
 wire [1:0] tag=fifo_dout[321:320];
 wire packet_ready=!fifo_empty&&!fifo_busy&&!reset&&enable;
 wire can_start=allow_start&&free_bank!=0&&!fifo_fault;
 assign arm=!reset&&enable&&!fifo_busy&&can_start&&capture_state==WAIT_START;
 assign capture_busy=capture_state==WRITE_DATA||capture_state==DRAIN||capture_state==READBACK||capture_state==CHECK;
 assign fifo_rd_en=packet_ready&&((capture_state==WAIT_START&&can_start)||
                                   (capture_state==WRITE_DATA&&group_left==0));
 wire writing=capture_state==WRITE_DATA||capture_state==DRAIN;
 wire reading=capture_state==READBACK;
 assign app_wdf_data=group_data[63:0];
 assign app_wdf_wren=!reset&&enable&&writing&&group_left!=0&&wdf_ahead<2&&data_count<BURSTS;
 assign app_wdf_end=app_wdf_wren;
 assign app_en=!reset&&enable&&((writing&&wdf_ahead!=0&&capture_written<BURSTS)||
                                (reading&&read_requests<BURSTS&&outstanding<16));
 assign app_cmd=reading?3'b001:3'b000;
 // Base is 4 MiB aligned; low 22 bits hold byte-addressed native offset.
 assign app_addr={5'd0,capture_bank,(reading?read_requests:capture_written),3'b000};
 wire wdf_fire=app_wdf_wren&&app_wdf_rdy;
 wire write_fire=writing&&app_en&&app_rdy;
 wire read_fire=reading&&app_en&&app_rdy;
 wire read_return=reading&&app_rd_data_valid&&outstanding!=0;
 function [63:0] fold;
  input [63:0] h,d;
  begin fold={h[56:0],h[63:57]}^d;end
 endfunction
 always @(posedge clk) begin
  publish<=0;
  if(reset) begin
   capture_state<=WAIT_START;capture_attempts<=0;capture_verified<=0;capture_rejected<=0;
   capture_ram_errors<=0;capture_protocol_errors<=0;capture_last_reject<=0;
   capture_written<=0;capture_checked<=0;capture_write_digest<=0;capture_read_digest<=0;
   capture_valid<=0;data_count<=0;read_requests<=0;outstanding<=0;wdf_ahead<=0;
   group_data<=0;group_left<=0;terminal_good<=0;cooldown<=0;capture_bank<=0;
  end else if(enable&&capture_state!=FAULT) begin
   case({wdf_fire,write_fire})
    2'b10:wdf_ahead<=wdf_ahead+1'b1;
    2'b01:wdf_ahead<=wdf_ahead-1'b1;
    default:;
   endcase
   case({read_fire,read_return})
    2'b10:outstanding<=outstanding+1'b1;
    2'b01:outstanding<=outstanding-1'b1;
    default:;
   endcase
   if(wdf_fire) begin
    group_data<={64'd0,group_data[319:64]};group_left<=group_left-1'b1;
    data_count<=data_count+1'b1;capture_write_digest<=fold(capture_write_digest,app_wdf_data);
   end
   if(write_fire) capture_written<=capture_written+1'b1;
   if(read_fire) read_requests<=read_requests+1'b1;
   if(read_return) begin
    capture_checked<=capture_checked+1'b1;
    capture_read_digest<=fold(capture_read_digest,app_rd_data);
   end
   if(app_rd_data_valid&&(!read_return||!app_rd_data_end)) begin
    capture_state<=FAULT;capture_valid<=0;capture_protocol_errors<=capture_protocol_errors+1'b1;
    capture_last_reject<=9;
   end else case(capture_state)
    WAIT_START: if(fifo_rd_en&&tag==START) begin
     capture_state<=WRITE_DATA;capture_valid<=0;capture_attempts<=capture_attempts+1'b1;
     capture_bank<=free_bank;
     data_count<=0;capture_written<=0;capture_checked<=0;read_requests<=0;
     capture_write_digest<=0;capture_read_digest<=0;group_left<=0;terminal_good<=0;
    end
    WRITE_DATA: if(fifo_rd_en) begin
     case(tag)
      DATA: if(data_count<=BURSTS-5) begin group_data<=fifo_dout[319:0];group_left<=5;end
            else begin capture_last_reject<=6;capture_state<=FAULT;capture_protocol_errors<=capture_protocol_errors+1'b1;end
      GOOD,BAD: begin
       terminal_good<=tag==GOOD&&data_count==BURSTS;
       if(tag==BAD) capture_last_reject<=fifo_dout[3:0];
       else if(data_count!=BURSTS) capture_last_reject<=6;
       capture_state<=DRAIN;
      end
      default: begin capture_last_reject<=7;capture_state<=FAULT;capture_protocol_errors<=capture_protocol_errors+1'b1;end
     endcase
    end
    DRAIN: if(wdf_ahead==0&&capture_written==data_count) begin
     if(terminal_good) begin capture_state<=READBACK;read_requests<=0;capture_checked<=0;capture_read_digest<=0;end
     else begin capture_rejected<=capture_rejected+1'b1;capture_state<=COOLDOWN;cooldown<=0;end
    end
    READBACK: if(read_return&&capture_checked==BURSTS-1'b1) capture_state<=CHECK;
    CHECK: begin
     if(!fifo_fault&&capture_write_digest==capture_read_digest&&capture_written==BURSTS&&capture_checked==BURSTS&&outstanding==0) begin
      capture_verified<=capture_verified+1'b1;capture_valid<=1;capture_last_reject<=0;publish<=1;
     end else begin capture_ram_errors<=capture_ram_errors+1'b1;capture_last_reject<=8;capture_valid<=0;end
     capture_state<=COOLDOWN;cooldown<=0;
    end
    // Ensure arm has been observed low in the independent RX clock domain.
    COOLDOWN: if(&cooldown) capture_state<=WAIT_START;else cooldown<=cooldown+1'b1;
    default: capture_state<=FAULT;
   endcase
  end
 end
endmodule
