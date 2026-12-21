`timescale 1ns/1ps
// Test real parser + original per-line CRC checker at the aligned pair boundary.
module tb_rx_packets;
 reg clk=0;always #5 clk=~clk;
 reg reset=1,arm=0,valid=0,sav=0,eav=0;
 reg [19:0] pair_in=0;
 wire complete,good,qualified,wr;
 wire [4:0] events;
 wire [321:0] packet;
 line_crc20 u_crc(.clk(clk),.valid(valid),.sav_end(sav),.eav_end(eav),.pair_in(pair_in),
   .qualified(qualified),.event_toggle(events),.line_complete(complete),.line_good(good));
 rx_frame_packets uut(.clk(clk),.reset(reset),.arm(arm),.valid(valid),.sav(sav),.eav(eav),
   .line_complete(complete),.line_good(good),.pair_in(pair_in),.fifo_full(1'b0),.fifo_prog_full(1'b0),
   .fifo_wr_en(wr),.fifo_din(packet));
 integer starts=0,goods=0,bads=0,groups=0,n,j;
 integer got_reason=0;
 function automatic [19:0] pix(input integer line,input integer col);
  reg [9:0] c,y;
  begin c=64+((line+3*col)%850);y=64+((2*line+col)%800);pix={y,c};end
 endfunction
 function automatic [9:0] xyz(input bit h,input integer line);
  reg v;
  begin v=line<=25||line>=746;xyz={1'b1,1'b0,v,h,v^h,h,v,v^h,2'b00};end
 endfunction
 function automatic [17:0] crc(input [17:0] seed,input [9:0] data);
  reg [17:0] q;integer k;
  begin q=seed;for(k=0;k<10;k=k+1)q=(q>>1)^((q[0]^data[k])?18'h23000:18'd0);crc=q;end
 endfunction
 always @(posedge clk) if(wr&&!reset) begin
  case(packet[321:320])
   1:begin starts=starts+1;groups=0;end
   0:begin
    for(integer k=0;k<16;k=k+1)begin
     if(packet[k*20+:20]!==pix(26+groups/80,(groups%80)*16+k))$fatal(1,"Incorrect group %0d pair %0d",groups,k);
    end
    groups=groups+1;
   end
   2:begin if(groups!=57600)$fatal(1,"Bad length %d",groups);goods=goods+1;end
   3:begin bads=bads+1;got_reason=packet[3:0];end
  endcase
 end
 task automatic send(input [19:0] d,input bit s,input bit e);
  begin @(negedge clk);pair_in=d;sav=s;eav=e;end
 endtask
 task automatic plain(input [9:0] d);
  begin send({d,d},0,0);end
 endtask
 task automatic interval(input integer cur, input bit bad_final);
  integer next,p;reg [19:0] d;reg [17:0] cc,cy;reg [9:0] ln0,ln1,x;
  begin
   next=(cur==750)?1:cur+1;cc=0;cy=0;
   for(p=0;p<1280;p=p+1)begin d=pix(cur,p);cc=crc(cc,d[9:0]);cy=crc(cy,d[19:10]);send(d,0,0);end
   ln0={~next[6],next[6:0],2'b00};ln1={4'b1000,1'b0,next[9:7],2'b00};
   for(p=0;p<6;p=p+1) begin
    case(p) 0:x=10'h3ff;1,2:x=0;3:x=xyz(1,next);4:x=ln0;default:x=ln1;endcase
    cc=crc(cc,x);cy=crc(cy,x);send({x,x},0,p==3);
   end
   send({~cy[8],cy[8:0],~cc[8],cc[8:0]},0,0);
   send({~cy[17],cy[17:9],~cc[17],cc[17:9]}^{19'd0,bad_final},0,0);
   for(p=1288;p<1646;p=p+1)plain(10'h200);
   plain(10'h3ff);plain(0);plain(0);x=xyz(0,next);send({x,x},1,0);
  end
 endtask
 task automatic prepare;
  reg [9:0] x;
  begin
   @(negedge clk);valid=0;reset=1;arm=0;sav=0;eav=0;
   repeat(8)@(negedge clk);reset=0;valid=1;arm=1;
   x=xyz(0,750);send({x,x},1,0);interval(750,0);
   // START scheduled on the next posedge. Keep arm low through capture.
   @(posedge clk);#1;arm=0;
  end
 endtask
 initial begin
  prepare();for(n=1;n<=750;n=n+1)interval(n,0);
  repeat(4)@(negedge clk);
  if(starts!=1||goods!=1||bads!=0)$fatal(1,"Good frame failed: %0d %0d %0d",starts,goods,bads);
  prepare();for(n=1;n<=750;n=n+1)interval(n,n==750);
  repeat(4)@(negedge clk);
  if(starts!=2||goods!=1||bads!=1||got_reason!=3)$fatal(1,"Final blank-line CRC was not rejected");
  $display("PASS: full 750-line frame, all 57600 packed groups, final-line CRC rejection");$finish;
 end
endmodule
