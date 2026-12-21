`timescale 1ns/1ps
// Small, actual RTL datapath test. Models accepted native reads/writes and a
// ready/valid packet FIFO; not a physical DDR3 timing or asynchronous RX test.
module tb_live;
 localparam integer N=400,G=N/5;
 reg clk=0; always #5 clk=~clk;
 reg reset=1;
 wire [1:0] play_bank,capture_bank,free_bank,pending_bank;
 wire pending_valid,offer_valid,take_pending,publish,capture_busy,owner_error;
 wire [31:0] published_frames,superseded_frames,live_switches,live_read_frames,repeat_frames;
 live_frame_slots slots(.clk(clk),.reset(reset),.play_bank(play_bank),.capture_bank(capture_bank),
  .capture_busy(capture_busy),.publish(publish),.take_pending(take_pending),.free_bank(free_bank),
  .pending_bank(pending_bank),.pending_valid(pending_valid),.offer_valid(offer_valid),
  .published_frames(published_frames),.superseded_frames(superseded_frames),.owner_error(owner_error));
 wire [28:0] p_addr,c_addr,ma;
 wire [2:0] p_cmd,c_cmd,mc,mem_state;
 wire p_en,c_en,p_rdy,c_rdy,p_wren,c_wren,p_wrdy,c_wrdy,p_valid,c_valid,client_end;
 wire [63:0] p_wdf,c_wdf,client_data,mwd;
 wire m_en,m_wren,arb_error;
 wire [6:0] arb_pending;
 reg [31:0] rng=32'h5EEDCAFE;
 reg inject_readback=0,inject_once=0;
 reg [63:0] mem[0:4*N-1],wq[0:7],rq[0:127];
 integer wh=0,wt=0,wn=0,rh=0,rt=0,rn=0;
 wire [1:0] m_bank=ma[23:22];
 wire [18:0] m_beat=ma[21:3];
 wire m_rdy=(rng[0]||rng[6])&&(mc==1?rn<100:wn>0);
 wire mw_rdy=(rng[1]||rng[8])&&wn<7;
 wire rdv=rn>0&&(rng[2]||rng[9]);
 wire [63:0] rd=rq[rh];
 wire pushw=m_wren&&mw_rdy,popw=m_en&&m_rdy&&mc==0;
 wire pushr=m_en&&m_rdy&&mc==1,popr=rdv;
 wire memory_verified,memory_fail;
 wire [31:0] ram_read_frames;
 wire [3:0] mem_error_code,capture_state,capture_last_reject;
 wire fifo_wr_en;
 wire [319:0] fifo_din;
 wire [31:0] capture_attempts,capture_verified,capture_rejected,capture_ram_errors,capture_protocol_errors;
 wire cap_ready,arm;
 reg cap_empty=1;
 reg [321:0] cap_dout=0;
 wire progfull=rng[15:12]==0;
 ddr_capture_arbiter arb(.clk(clk),.reset(reset),.tx_low(rng[20:16]==0),
  .p_addr(p_addr),.c_addr(c_addr),.p_cmd(p_cmd),.c_cmd(c_cmd),.p_en(p_en),.c_en(c_en),
  .p_rdy(p_rdy),.c_rdy(c_rdy),.p_wdf(p_wdf),.c_wdf(c_wdf),.p_wren(p_wren),.c_wren(c_wren),
  .p_wrdy(p_wrdy),.c_wrdy(c_wrdy),.client_rd_data(client_data),.p_valid(p_valid),.c_valid(c_valid),
  .client_rd_end(client_end),.app_addr(ma),.app_cmd(mc),.app_en(m_en),.app_rdy(m_rdy),
  .app_wdf_rdy(mw_rdy),.app_wdf_data(mwd),.app_wdf_wren(m_wren),.app_wdf_end(),
  .app_rd_data(rd),.app_rd_data_valid(rdv),.app_rd_data_end(rdv),.arb_error(arb_error),.arb_pending(arb_pending));
 ddr_live_player #(.FRAME_BURSTS(N)) player(.clk(clk),.reset(reset),.app_rdy(p_rdy),.app_wdf_rdy(p_wrdy),
  .app_rd_data(client_data),.app_rd_data_valid(p_valid),.app_rd_data_end(client_end),
  .app_addr(p_addr),.app_cmd(p_cmd),.app_en(p_en),.app_wdf_data(p_wdf),.app_wdf_mask(),
  .app_wdf_wren(p_wren),.app_wdf_end(),.fifo_enable(1'b1),.fifo_prog_full(progfull),.fifo_full(1'b0),
  .fifo_wr_en(fifo_wr_en),.fifo_din(fifo_din),.mem_state(mem_state),.memory_verified(memory_verified),
  .memory_fail(memory_fail),.frame_written(),.init_checked(),.ram_read_frames(ram_read_frames),
  .play_bursts(),.mem_error_code(mem_error_code),.bad_address(),.bad_expected(),.bad_actual(),.pending_reads(),
  .next_valid(offer_valid),.next_bank(pending_bank),.take_pending(take_pending),.play_bank(play_bank),
  .live_switches(live_switches),.live_read_frames(live_read_frames),.repeat_frames(repeat_frames));
 ddr_live_capture #(.BURSTS(N)) cap(.clk(clk),.reset(reset),.enable(memory_verified&&!memory_fail&&!arb_error),
  .fifo_busy(1'b0),.fifo_empty(cap_empty),.fifo_fault(1'b0),.allow_start(!owner_error),
  .free_bank(free_bank),.capture_bank(capture_bank),.publish(publish),.capture_busy(capture_busy),
  .fifo_dout(cap_dout),.fifo_rd_en(cap_ready),.arm(arm),.app_rdy(c_rdy),.app_wdf_rdy(c_wrdy),
  .app_rd_data_valid(c_valid),.app_rd_data_end(client_end),.app_rd_data(client_data),
  .app_addr(c_addr),.app_cmd(c_cmd),.app_en(c_en),.app_wdf_data(c_wdf),.app_wdf_wren(c_wren),.app_wdf_end(),
  .capture_state(capture_state),.capture_attempts(capture_attempts),.capture_verified(capture_verified),
  .capture_rejected(capture_rejected),.capture_ram_errors(capture_ram_errors),.capture_last_reject(capture_last_reject),
  .capture_written(),.capture_checked(),.capture_write_digest(),.capture_read_digest(),
  .capture_valid(),.capture_protocol_errors(capture_protocol_errors));
 integer groups=0,complete_frames=0,group_bank=0,base=0,cycles=0;
 reg stalled=0;reg [31:0] held_cmd=0;
 always @(posedge clk) begin
   cycles<=cycles+1;
   if(cycles>400000) $fatal(1,"Timeout");
   rng<={rng[30:0],rng[31]^rng[21]^rng[1]^rng[0]};
   if(reset) begin
     wh<=0;wt<=0;wn<=0;rh<=0;rt<=0;rn<=0;
     groups<=0;complete_frames<=0;group_bank<=0;stalled<=0;
   end else begin
     if(memory_fail||arb_error||owner_error||capture_protocol_errors!=0)
       $fatal(1,"Unexpected hardware status fault mem=%d arb=%d own=%d cap=%d",mem_error_code,arb_error,owner_error,capture_protocol_errors);
     if(capture_busy&&(capture_bank==play_bank||(pending_valid&&capture_bank==pending_bank)||capture_bank==0))
       $fatal(1,"Writing a protected bank");
     if(stalled&&(!m_en||{mc,ma}!==held_cmd)) $fatal(1,"Native command changed under stall");
     stalled<=m_en&&!m_rdy;held_cmd<={mc,ma};
     if(m_en&&(ma[28:24]!=0||m_beat>=N||ma[2:0]!=0||mc>1)) $fatal(1,"Illegal native address");
     if(pushw) begin wq[wt]<=mwd;wt<=(wt+1)%8;end
     if(popw) begin
       if(wn==0) $fatal(1,"Write without data");
       if(memory_verified&&(m_bank==0||m_bank==play_bank||(pending_valid&&m_bank==pending_bank)))
         $fatal(1,"Native write to protected bank");
       mem[m_bank*N+m_beat]<=wq[wh];wh<=(wh+1)%8;
     end
     case({pushw,popw}) 2'b10:wn<=wn+1;2'b01:wn<=wn-1;default:;endcase
     if(pushr) begin
       if(inject_readback&&!inject_once&&capture_state==3&&m_bank==capture_bank) begin
         rq[rt]<=mem[m_bank*N+m_beat]^64'd1;inject_once<=1;
       end else rq[rt]<=mem[m_bank*N+m_beat];
       rt<=(rt+1)%128;
     end
     if(popr) rh<=(rh+1)%128;
     case({pushr,popr}) 2'b10:rn<=rn+1;2'b01:rn<=rn-1;default:;endcase
     if(fifo_wr_en) begin
       if(groups==0) group_bank<=play_bank;
       else if(group_bank!=play_bank) $fatal(1,"Mixed banks within one output frame");
       base=play_bank*N+groups*5;
       if(fifo_din!=={mem[base+4],mem[base+3],mem[base+2],mem[base+1],mem[base]})
         $fatal(1,"Wrong output data or order");
       if(groups==G-1) begin groups<=0;complete_frames<=complete_frames+1;end
       else groups<=groups+1;
     end
     if(take_pending&&(groups!=0||player.rd_ahead!=0||player.p1_valid||player.p2_valid))
       $fatal(1,"Old frame had unread/uncommitted beats at switch");
   end
 end
 task send_packet(input [1:0] tag,input [319:0] data);
   begin
     @(negedge clk);cap_dout={tag,data};cap_empty=0;
     @(posedge clk);while(!cap_ready) @(posedge clk);
     @(negedge clk);cap_empty=1;
   end
 endtask
 task start_candidate(input integer seed,input integer groups_to_send);
   integer i,j;
   reg [319:0] data;
   begin
     wait(arm);send_packet(1,0);
     for(i=0;i<groups_to_send;i=i+1) begin
       for(j=0;j<5;j=j+1) data[64*j+:64]=(64'd1*seed<<32)|(i*5+j);
       send_packet(0,data);
     end
   end
 endtask
 integer n;
 reg [1:0] prior_bank;
 initial begin
   repeat(5) @(negedge clk);reset=0;
   wait(memory_verified&&ram_read_frames>=1);
   start_candidate(100,G);send_packet(2,0);
   wait(live_switches==1&&live_read_frames>=2);@(negedge clk);
   if(capture_verified!=1||published_frames!=1||play_bank==0) $fatal(1,"First good frame not admitted");
   prior_bank=play_bank;n=live_read_frames;
   start_candidate(200,G/2);
   wait(live_read_frames>=n+3); // input stops mid-frame before BAD marker
   if(play_bank!=prior_bank||live_switches!=1||!capture_busy) $fatal(1,"Partial input disturbed freeze");
   send_packet(3,3);
   wait(capture_rejected==1);@(negedge clk);
   if(play_bank!=prior_bank||published_frames!=1) $fatal(1,"BAD candidate published");
   inject_readback=1;
   start_candidate(300,G);send_packet(2,0);
   wait(capture_ram_errors==1);@(negedge clk);inject_readback=0;
   if(!inject_once||play_bank!=prior_bank||published_frames!=1) $fatal(1,"Bad memory candidate published");
   start_candidate(400,G);send_packet(2,0);
   wait(live_switches==2&&play_bank!=prior_bank);@(negedge clk);
   n=live_read_frames;wait(live_read_frames>=n+3);@(negedge clk);
   if(capture_verified!=2||capture_attempts!=4||published_frames!=2||repeat_frames==0)
     $fatal(1,"Recovery counts failed");
   $display("PASS: verified switch, partial-input freeze, rejected CRC, readback mismatch rejection, recovery; complete output frames=%d",complete_frames);
   $finish;
 end
endmodule
