// 720p60 checked frame -> ordered packet FIFO. 320-bit data groups hold
// 16 chronological C/Y pairs (first pair at LSB). Tags: DATA/START/GOOD/BAD.
// A candidate is not valid until the SAV of the following line 1, after
// all 750 line CRCs (including blanking lines and final line) are checked.
module rx_frame_packets(
 input wire clk,reset,arm,valid,sav,eav,line_complete,line_good,
 input wire [19:0] pair_in,
 input wire fifo_full,fifo_prog_full,
 output reg fifo_wr_en=0,output reg [321:0] fifo_din=0
);
 localparam IDLE=0,CAPTURE=1,END_BAD=2,WAIT_LOW=3;
 localparam DATA=2'd0,START=2'd1,GOOD=2'd2,BAD=2'd3;
 reg [1:0] state=IDLE;
 reg tracking=0;
 reg [11:0] pos=0;
 reg [9:0] ln=0;
 reg ln0_ok=0,ln1_ok=0,eav_ok=0;
 reg [9:0] current_line=0;
 reg [3:0] pair_count=0;
 reg [299:0] partial=0;
 reg [15:0] groups=0;
 reg [3:0] reason=0;
 wire [9:0] c=pair_in[9:0],y=pair_in[19:10];
 function blank;
  input [9:0] n;
  begin blank=n<=25||n>=746;end
 endfunction
 wire [9:0] next_line=current_line==750?10'd1:current_line+1'b1;
 // hd_align20 already verifies XYZ parity and duplicate C/Y TRS words.
 wire sav_format=!c[8]&&!c[6]&&(c[7]==blank(ln));
 wire aligned_sav=valid&&tracking&&sav&&line_complete&&ln0_ok&&ln1_ok&&eav_ok&&sav_format;
 wire active=current_line>=26&&current_line<=745;
 // Output registered; use conservative prog_full and one spare slot for
 // terminal markers. At full, no new packet is scheduled. XPM sees the
 // previous cycle's registered write, so reserve >=2 slots for markers.
 always @(posedge clk) begin
  fifo_wr_en<=0;
  if(reset) begin
   state<=IDLE;tracking<=0;pos<=0;ln<=0;ln0_ok<=0;ln1_ok<=0;eav_ok<=0;
   current_line<=0;pair_count<=0;groups<=0;reason<=0;partial<=0;
  end else begin
   if(!valid) begin tracking<=0;pos<=0;ln0_ok<=0;ln1_ok<=0;eav_ok<=0;end
   else if(sav) begin tracking<=1;pos<=0;ln0_ok<=0;ln1_ok<=0;eav_ok<=0;end
   else if(tracking) begin
    if(pos==1649) tracking<=0;else pos<=pos+1'b1;
    if(pos==1283) eav_ok<=eav&&!c[8]&&c[6];
    if(pos==1284) begin ln[6:0]<=c[8:2];ln0_ok<=c==y&&c[1:0]==0&&c[9]!=c[8];end
    if(pos==1285) begin ln[9:7]<=c[4:2];ln1_ok<=c==y&&c[9:5]==5'b10000&&c[1:0]==0;end
   end
   case(state)
    IDLE: if(arm&&aligned_sav&&line_good&&ln==1&&!fifo_prog_full&&!fifo_full) begin
     fifo_wr_en<=1;fifo_din<={START,320'd0};state<=CAPTURE;
     current_line<=1;groups<=0;pair_count<=0;
    end
    CAPTURE: begin
     if(!valid||!tracking) begin reason<=1;state<=END_BAD;end
     else if(sav) begin
      if(!aligned_sav||ln!=next_line||pair_count!=0) begin reason<=2;state<=END_BAD;end
      else if(!line_good) begin reason<=3;state<=END_BAD;end
      else if(current_line==750) begin
       if(groups!=57600) begin reason<=4;state<=END_BAD;end
       else if(!fifo_prog_full&&!fifo_full) begin
        fifo_wr_en<=1;fifo_din<={GOOD,320'd0};state<=WAIT_LOW;
       end else begin reason<=5;state<=END_BAD;end
      end else current_line<=next_line;
     end else if(pos==1649||(eav&&pos!=1283)||
                          (pos==1283&&(!eav||c[8]||!c[6]||c[7]!=blank(next_line)))) begin
      reason<=2;state<=END_BAD;
     end else if(active&&pos<1280) begin
      if(pair_count==15) begin
       if(fifo_prog_full||fifo_full||groups==57600) begin reason<=5;state<=END_BAD;end
       else begin
        fifo_din<={DATA,pair_in,partial};fifo_wr_en<=1;
        groups<=groups+1'b1;pair_count<=0;
       end
      end else begin partial<={pair_in,partial[299:20]};pair_count<=pair_count+1'b1;end
     end
    end
    // Reserve 64 FIFO slots by stopping DATA at prog_full. Terminal
    // marker waits until below that watermark; never silently lose it.
    END_BAD: if(!fifo_prog_full&&!fifo_full) begin
     fifo_din<={BAD,316'd0,reason};fifo_wr_en<=1;state<=WAIT_LOW;
    end
    WAIT_LOW: if(!arm) state<=IDLE;
   endcase
  end
 end
endmodule
