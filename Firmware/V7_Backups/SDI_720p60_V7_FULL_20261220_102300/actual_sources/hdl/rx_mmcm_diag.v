// Diagnostic only, status-clock domain. LOCKED is already synchronized
// by the guard. Capture pulse widths and phase command activity that
// Vivado Hardware Manager's JTAG polling cannot resolve.
module rx_mmcm_diag(
 input wire clk,raw_lock,qualified_lock,physical_reset,scanner_reset,
 input wire raw_input_stopped,raw_feedback_stopped,psen,psdone,
 output wire input_stopped,feedback_stopped,
 output reg [31:0] lock_last_cycles=0,lock_max_cycles=0,lock_current_cycles=0,
 output reg [31:0] ps_requests=0,ps_completions=0,scanner_resets=0,
 output reg [31:0] input_stop_events=0,feedback_stop_events=0,
 output reg [31:0] reset_asserts=0,qualified_drops=0
);
 (* ASYNC_REG="TRUE" *) reg in_s1=0,in_s2=0,fb_s1=0,fb_s2=0;
 always @(posedge clk) begin
  in_s1<=raw_input_stopped;in_s2<=in_s1;
  fb_s1<=raw_feedback_stopped;fb_s2<=fb_s1;
 end
 assign input_stopped=in_s2;
 assign feedback_stopped=fb_s2;
 reg last_in=0,last_fb=0,last_scan=0,last_reset=1,last_qual=0;
 always @(posedge clk) begin
  last_in<=in_s2;last_fb<=fb_s2;last_scan<=scanner_reset;
  last_reset<=physical_reset;last_qual<=qualified_lock;
  if(raw_lock) begin
   if(!(&lock_current_cycles)) lock_current_cycles<=lock_current_cycles+1'b1;
   if(lock_current_cycles>lock_max_cycles) lock_max_cycles<=lock_current_cycles;
  end else begin
   if(lock_current_cycles!=0) lock_last_cycles<=lock_current_cycles;
   if(lock_current_cycles>lock_max_cycles) lock_max_cycles<=lock_current_cycles;
   lock_current_cycles<=0;
  end
  if(psen&&!(&ps_requests)) ps_requests<=ps_requests+1'b1;
  if(psdone&&!(&ps_completions)) ps_completions<=ps_completions+1'b1;
  if(scanner_reset&&!last_scan&&!(&scanner_resets)) scanner_resets<=scanner_resets+1'b1;
  if(physical_reset&&!last_reset&&!(&reset_asserts)) reset_asserts<=reset_asserts+1'b1;
  if(!qualified_lock&&last_qual&&!(&qualified_drops)) qualified_drops<=qualified_drops+1'b1;
  // STOPPED flags can also be influenced by commanded resets. Count all
  // synchronized rising edges, not just independently established faults.
  if(in_s2&&!last_in&&!(&input_stop_events)) input_stop_events<=input_stop_events+1'b1;
  if(fb_s2&&!last_fb&&!(&feedback_stop_events)) feedback_stop_events<=feedback_stop_events+1'b1;
 end
endmodule
