// Status-clock-only receiver supervisor. Do not reset TX, DDR or LMH.
// External LOS/CDR status is synchronized before use. MMCM LOCKED
// must stay high before being passed to the existing V4 phase scanner.
// All timeouts are CFGMCLK cycles, not precise milliseconds.
module rx_link_guard #(
 parameter integer LINK_BITS=17,       // ~2 ms at typical 65 MHz
 parameter integer RESET_BITS=12,      // ~63 us
 parameter integer LOCK_BITS=16,       // ~1 ms continuously locked
 parameter integer ACQUIRE_BITS=21     // ~32 ms attempt, then pulse reset
)(
 input wire clk,des_lock_n,sfp_los,raw_locked,scanner_reset,bypass_external,
 output wire mmcm_reset,scanner_locked,
 output wire cdr_locked,light_present,mmcm_raw_status,
 output reg link_ready=0,
 output reg [1:0] guard_state=0,
 output reg [31:0] cdr_losses=0,light_losses=0,mmcm_losses=0,mmcm_retries=0,
 output reg [31:0] mmcm_attempts=0
);
 localparam HOLD=0,ACQUIRE=1,QUALIFIED=2;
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
 // Assertion can only affect the receive MMCM. No RX clock is required.
 assign mmcm_reset=scanner_reset||!link_ready||guard_state==HOLD;
 assign scanner_locked=guard_state==QUALIFIED&&link_ready&&lock_s2&&!scanner_reset;
 reg last_cdr=0,last_light=0,last_raw=0;
 always @(posedge clk) begin
  last_cdr<=cdr_locked;last_light<=light_present;last_raw<=lock_s2;
  if(last_cdr&&!cdr_locked&&!(&cdr_losses)) cdr_losses<=cdr_losses+1'b1;
  if(last_light&&!light_present&&!(&light_losses)) light_losses<=light_losses+1'b1;
  // Counts unlocked edges even if caused by commanded MMCM reset.
  if(last_raw&&!lock_s2&&!(&mmcm_losses)) mmcm_losses<=mmcm_losses+1'b1;
  if(scanner_reset||!link_ready) begin
   guard_state<=HOLD;reset_timer<=0;acquire_timer<=0;lock_timer<=0;saw_lock<=0;
  end else case(guard_state)
   HOLD: begin
    acquire_timer<=0;lock_timer<=0;saw_lock<=0;
    if(&reset_timer) begin
     guard_state<=ACQUIRE;reset_timer<=0;
     if(!(&mmcm_attempts)) mmcm_attempts<=mmcm_attempts+1'b1;
    end else reset_timer<=reset_timer+1'b1;
   end
   ACQUIRE: begin
    if(lock_s2) begin
     saw_lock<=1;
     if(&lock_timer) begin guard_state<=QUALIFIED;lock_timer<=0;end
     else lock_timer<=lock_timer+1'b1;
    end else lock_timer<=0;
    // Reset if LOCKED pulses then falls, or never qualifies before deadline.
    // The scanner remains WAIT_LOCK while this supervisor retries.
    if((saw_lock&&!lock_s2)||(&acquire_timer)) begin
     guard_state<=HOLD;reset_timer<=0;acquire_timer<=0;lock_timer<=0;saw_lock<=0;
     if(!(&mmcm_retries)) mmcm_retries<=mmcm_retries+1'b1;
    end else acquire_timer<=acquire_timer+1'b1;
   end
   QUALIFIED: if(!lock_s2) begin
    guard_state<=HOLD;reset_timer<=0;acquire_timer<=0;lock_timer<=0;saw_lock<=0;
    if(!(&mmcm_retries)) mmcm_retries<=mmcm_retries+1'b1;
   end
   default: guard_state<=HOLD;
  endcase
 end
endmodule
