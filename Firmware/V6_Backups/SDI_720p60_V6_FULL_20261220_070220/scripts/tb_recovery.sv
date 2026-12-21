`timescale 1ns/1ps
module tb_recovery;
 reg clk=0; always #5 clk=~clk;
 reg des_lock_n=1,sfp_los=1,raw_locked=0,scanner_reset=0,bypass_external=0,force_hold=0;
 wire mmcm_reset,scanner_locked,cdr_locked,light_present,mmcm_raw_status,link_ready;
 wire [1:0] guard_state;
 wire [31:0] cdr_losses,light_losses,mmcm_losses,mmcm_retries,mmcm_attempts,qualified_entries;
 rx_link_guard_v6 #(.LINK_BITS(3),.RESET_BITS(3),.LOCK_BITS(3),.ACQUIRE_BITS(6)) dut(.*);
 task ticks(input integer n); repeat(n) @(negedge clk); endtask
 task demand(input bit ok,input string what);
   if(!ok) $fatal(1,"%s",what);
 endtask
 integer falling=0,rising=0;
 always @(posedge mmcm_reset) if($time>0) rising=rising+1;
 always @(negedge mmcm_reset) if($time>0) falling=falling+1;
 // A deliberately asynchronous raw LOCK signal does not drive reset
 // combinatorially. In physical implementation, a single FF drives RST.
 initial begin
   ticks(20); demand(mmcm_reset&&!scanner_locked&&!link_ready,"disconnected hold");
   des_lock_n=0;sfp_los=0;
   ticks(4); demand(mmcm_reset&&!link_ready,"link debounce");
   ticks(20); demand(link_ready&&!mmcm_reset&&!scanner_locked,"first acquire");
   raw_locked=1;ticks(4); demand(!scanner_locked&&!mmcm_reset,"short lock not qualified");
   raw_locked=0;ticks(4); demand(mmcm_reset&&!scanner_locked&&mmcm_retries==1,"failed raw lock retries");
   ticks(9); demand(!mmcm_reset&&!scanner_locked,"reset released");
   raw_locked=1;ticks(13);
   demand(scanner_locked&&guard_state==2&&qualified_entries==1&&!mmcm_reset,"stable lock qualifies");
   demand(rising==1,"no new reset pulse on ACQUIRE->QUALIFIED");
   ticks(15);demand(scanner_locked&&!mmcm_reset,"remain qualified");
   raw_locked=0;ticks(5);demand(mmcm_reset&&!scanner_locked&&mmcm_retries==2,"runtime lock drop");
   des_lock_n=1;sfp_los=1;ticks(20);demand(mmcm_reset&&!link_ready,"link loss holds RX only");
   des_lock_n=0;sfp_los=0;ticks(22);raw_locked=1;ticks(13);demand(scanner_locked,"replug qualifies");
   scanner_reset=1;ticks(2);demand(mmcm_reset&&!scanner_locked,"scanner explicitly resets");
   raw_locked=0;ticks(5);scanner_reset=0;ticks(10);demand(!mmcm_reset&&!scanner_locked,"acquire again");
   ticks(70);demand(mmcm_retries>=3&&!scanner_locked,"no-lock timeout retries");
   force_hold=1;ticks(15);demand(mmcm_reset&&!scanner_locked,"manual RX hold");
   force_hold=0;ticks(12);raw_locked=1;ticks(13);demand(scanner_locked,"manual release");
   $display("PASS: registered RX reset sequence and lock admission");$finish;
 end
 initial begin #20000; $fatal(1,"timeout"); end
endmodule
