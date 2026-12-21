// RX-only reset supervisor. All reset and qualification outputs are
// registered on the independent status clock. No FSM decode drives RST.
module rx_link_guard_v6 #(
 parameter integer LINK_BITS=17,       // ~2 ms at nominal 65 MHz
 parameter integer RESET_BITS=17,      // ~2 ms reset after stable link
 parameter integer LOCK_BITS=16,       // ~1 ms stable raw LOCKED
 parameter integer ACQUIRE_BITS=21     // ~32 ms attempt then reset
)(
 input wire clk,des_lock_n,sfp_los,raw_locked,scanner_reset,bypass_external,force_hold,
 output wire mmcm_reset,scanner_locked,
 output wire cdr_locked,light_present,mmcm_raw_status,
 output reg link_ready=0,
 output reg [1:0] guard_state=0,
 output reg [31:0] cdr_losses=0,light_losses=0,mmcm_losses=0,mmcm_retries=0,
 output reg [31:0] mmcm_attempts=0,qualified_entries=0
);
 localparam HOLD=0,ACQUIRE=1,QUALIFIED=2;
 // Keep these as dedicated FFs even if the state decoder is optimized.
 (* DONT_TOUCH="TRUE" *) reg mmcm_reset_q=1,scanner_locked_q=0;
 assign mmcm_reset=mmcm_reset_q;
 assign scanner_locked=scanner_locked_q;
 (* ASYNC_REG="TRUE" *) reg des_s1=1,des_s2=1;
 (* ASYNC_REG="TRUE" *) reg los_s1=1,los_s2=1;
 (* ASYNC_REG="TRUE" *) reg lock_s1=0,lock_s2=0;
 always @(posedge clk) begin
  des_s1<=des_lock_n;des_s2<=des_s1;
  los_s1<=sfp_los;los_s2<=los_s1;
  lock_s1<=raw_locked;lock_s2<=lock_s1;
 end
 assign cdr_locked=!des_s2;
 assign light_present=!los_s2;
 assign mmcm_raw_status=lock_s2;
 wire external_good=bypass_external||(cdr_locked&&light_present);
 reg [LINK_BITS-1:0] link_timer=0;
 always @(posedge clk) begin
  if(!external_good) begin link_timer<=0;link_ready<=0;end
  else if(!link_ready) begin
   if(&link_timer) link_ready<=1;
   else link_timer<=link_timer+1'b1;
  end
 end
 reg [RESET_BITS-1:0] reset_timer=0;
 reg [ACQUIRE_BITS-1:0] acquire_timer=0;
 reg [LOCK_BITS-1:0] lock_timer=0;
 reg saw_lock=0;
 reg last_cdr=0,last_light=0,last_raw=0;
 always @(posedge clk) begin
  last_cdr<=cdr_locked;last_light<=light_present;last_raw<=lock_s2;
  if(last_cdr&&!cdr_locked&&!(&cdr_losses)) cdr_losses<=cdr_losses+1'b1;
  if(last_light&&!light_present&&!(&light_losses)) light_losses<=light_losses+1'b1;
  if(last_raw&&!lock_s2&&!(&mmcm_losses)) mmcm_losses<=mmcm_losses+1'b1;
  // scanner_reset is the existing status-clock logic; it is sampled by
  // this FF, never attached combinatorially to the MMCM reset pin.
  if(scanner_reset||force_hold||!external_good||!link_ready) begin
   mmcm_reset_q<=1;scanner_locked_q<=0;
   guard_state<=HOLD;reset_timer<=0;acquire_timer<=0;lock_timer<=0;saw_lock<=0;
  end else case(guard_state)
   HOLD: begin
    scanner_locked_q<=0; acquire_timer<=0;lock_timer<=0;saw_lock<=0;
    mmcm_reset_q<=1;
    if(&reset_timer) begin
     mmcm_reset_q<=0;guard_state<=ACQUIRE;reset_timer<=0;
     if(!(&mmcm_attempts)) mmcm_attempts<=mmcm_attempts+1'b1;
    end else reset_timer<=reset_timer+1'b1;
   end
   ACQUIRE: begin
    mmcm_reset_q<=0;scanner_locked_q<=0;
    // AMD requires a reset when the MMCM loses LOCKED. Use a multi-ms
    // hold, not an immediately repeated short reset, after failed lock.
    if((saw_lock&&!lock_s2)||(&acquire_timer)) begin
     mmcm_reset_q<=1; guard_state<=HOLD;reset_timer<=0;acquire_timer<=0;lock_timer<=0;saw_lock<=0;
     if(!(&mmcm_retries)) mmcm_retries<=mmcm_retries+1'b1;
    end else begin
     acquire_timer<=acquire_timer+1'b1;
     if(lock_s2) begin
      saw_lock<=1;
      if(&lock_timer) begin
       // Both the ACQUIRE and QUALIFIED states leave RST registered LOW.
       guard_state<=QUALIFIED;scanner_locked_q<=1;lock_timer<=0;
       if(!(&qualified_entries)) qualified_entries<=qualified_entries+1'b1;
      end else lock_timer<=lock_timer+1'b1;
     end else lock_timer<=0;
    end
   end
   QUALIFIED: begin
    mmcm_reset_q<=0;scanner_locked_q<=1;
    if(!lock_s2) begin
     mmcm_reset_q<=1;scanner_locked_q<=0;
     guard_state<=HOLD;reset_timer<=0;acquire_timer<=0;lock_timer<=0;saw_lock<=0;
     if(!(&mmcm_retries)) mmcm_retries<=mmcm_retries+1'b1;
    end
   end
   default: begin guard_state<=HOLD;mmcm_reset_q<=1;scanner_locked_q<=0;reset_timer<=0;end
  endcase
 end
endmodule
