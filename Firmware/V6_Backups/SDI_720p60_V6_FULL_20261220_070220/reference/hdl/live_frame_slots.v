// UI clock only. Bank 0 is immutable startup bars. Banks 1..3 are live.
// Only a fully verified capture publishes. Player consumes a pending bank
// only after the OLD frame's final accepted response entered the TX FIFO.
module live_frame_slots(
 input wire clk,reset,
 input wire [1:0] play_bank,capture_bank,
 input wire capture_busy,publish,take_pending,
 output wire [1:0] free_bank,
 output reg [1:0] pending_bank=0,
 output reg pending_valid=0,
 output wire offer_valid,
 output reg [31:0] published_frames=0,superseded_frames=0,
 output reg owner_error=0
);
 wire free1=play_bank!=2'd1&&(!pending_valid||pending_bank!=2'd1);
 wire free2=play_bank!=2'd2&&(!pending_valid||pending_bank!=2'd2);
 wire free3=play_bank!=2'd3&&(!pending_valid||pending_bank!=2'd3);
 assign free_bank=free1?2'd1:free2?2'd2:free3?2'd3:2'd0;
 wire collision=capture_busy&&(capture_bank==0||capture_bank==play_bank||
                               (pending_valid&&capture_bank==pending_bank));
 wire invalid_pending=pending_valid&&(pending_bank==0||pending_bank==play_bank);
 wire publish_safe=capture_bank!=0&&capture_bank!=play_bank&&
                   (!pending_valid||capture_bank!=pending_bank)&&!capture_busy;
 assign offer_valid=pending_valid&&!owner_error&&!collision&&!invalid_pending;
 always @(posedge clk) begin
   if(reset) begin
     pending_bank<=0;pending_valid<=0;published_frames<=0;
     superseded_frames<=0;owner_error<=0;
   end else begin
     if(collision||invalid_pending||(take_pending&&!offer_valid)||
        (publish&&!publish_safe)||free_bank==0) owner_error<=1;
     if(take_pending&&offer_valid) pending_valid<=0;
     // Newest complete frame wins. If player takes the old pending bank
     // in this same cycle it becomes active; the new bank stays pending.
     if(publish&&publish_safe&&!owner_error&&!collision&&!invalid_pending) begin
       pending_bank<=capture_bank;pending_valid<=1;
       if(!(&published_frames)) published_frames<=published_frames+1'b1;
       if(pending_valid&&!take_pending&&!(&superseded_frames))
         superseded_frames<=superseded_frames+1'b1;
     end
   end
 end
endmodule
