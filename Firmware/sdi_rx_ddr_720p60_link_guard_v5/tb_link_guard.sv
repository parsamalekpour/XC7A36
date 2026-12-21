`timescale 1ns/1ps
module tb_link_guard;
 reg clk=0; always #5 clk=~clk;
 reg des_lock_n=1,sfp_los=1,raw_locked=0,scanner_reset=0,bypass_external=0;
 wire mmcm_reset,scanner_locked,cdr_locked,light_present,mmcm_raw_status,link_ready;
 wire [1:0] guard_state;
 wire [31:0] cdr_losses,light_losses,mmcm_losses,mmcm_retries,mmcm_attempts;
 rx_link_guard #(.LINK_BITS(3),.RESET_BITS(2),.LOCK_BITS(3),.ACQUIRE_BITS(6)) dut(.*);
 task ticks(input integer n); repeat(n) @(negedge clk); endtask
 task demand(input bit ok,input string what);
   if(!ok) $fatal(1,"%s",what);
 endtask
 initial begin
   ticks(20); demand(mmcm_reset&&!scanner_locked&&!link_ready,"disconnected hold");
   des_lock_n=0; sfp_los=0;
   ticks(5); demand(mmcm_reset&&!link_ready,"link debounce");
   ticks(15); demand(link_ready&&!mmcm_reset&&!scanner_locked,"first acquire");
   raw_locked=1; ticks(4); demand(!scanner_locked,"short lock not qualified");
   raw_locked=0; ticks(4); demand(mmcm_reset&&!scanner_locked&&mmcm_retries==1,"retry pulsed lock");
   ticks(6); demand(!mmcm_reset,"retry released");
   raw_locked=1; ticks(13); demand(scanner_locked&&guard_state==2,"stable lock qualifies");
   raw_locked=0; ticks(4); demand(!scanner_locked&&mmcm_reset&&mmcm_retries==2,"runtime lock drop");
   des_lock_n=1; sfp_los=1; ticks(20);
   demand(mmcm_reset&&!link_ready&&!scanner_locked&&cdr_losses==1&&light_losses==1,"link loss holds RX only");
   des_lock_n=0; sfp_los=0; ticks(20); raw_locked=1; ticks(13);
   demand(scanner_locked,"replug qualifies");
   scanner_reset=1; ticks(2); demand(mmcm_reset&&!scanner_locked,"scanner explicitly resets");
   raw_locked=0; ticks(5); scanner_reset=0; ticks(8);
   demand(!mmcm_reset&&!scanner_locked,"reset released, not yet qualified");
   ticks(70); demand(mmcm_attempts>=4&&mmcm_retries>=3&&!scanner_locked,"never-lock timeout retries");
   raw_locked=0;des_lock_n=1;sfp_los=1;ticks(10); bypass_external=1;ticks(20);
   demand(!mmcm_reset&&!scanner_locked,"bypass external indicators only");
   raw_locked=1;ticks(13);demand(scanner_locked,"bypass still needs stable MMCM");
   bypass_external=0;ticks(5);demand(mmcm_reset&&!scanner_locked,"bypass off restores gating");
   $display("PASS: receiver link guard");
   $finish;
 end
 initial begin #20000; $fatal(1,"timeout"); end
endmodule
