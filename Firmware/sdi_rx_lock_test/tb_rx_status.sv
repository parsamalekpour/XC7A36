`timescale 1ns/1ps
module tb_rx_status;
    reg clk=0;
    always #5 clk=~clk;
    reg sfp_mod_abs=1, sfp_los=1, des_lock_n=1;
    wire des_reset_n,user_led;
    rx_status #(.RESET_BIT(2),.SETTLE_BIT(3),.SLOW_BIT(3),.FAST_BIT(1)) dut (.*);
    task automatic tick(input integer n);
        repeat(n) @(negedge clk);
    endtask
    integer i, on_count;
    initial begin
        tick(1);
        if (des_reset_n !== 0 || user_led !== 1) $fatal(1,"startup");
        tick(15);
        if (des_reset_n !== 1) $fatal(1,"release reset");
        on_count=0;
        repeat(16) begin tick(1); if (user_led===0) on_count++; end
        if (on_count!=8) $fatal(1,"module absent blink");
        sfp_mod_abs=0; tick(3);
        repeat(16) begin tick(1); if(user_led!==1) $fatal(1,"no light"); end
        sfp_los=0; tick(3);
        on_count=0;
        repeat(16) begin tick(1); if(user_led===0) on_count++; end
        if(on_count!=8) $fatal(1,"light/no lock blink");
        des_lock_n=0; tick(3);
        repeat(16) begin tick(1); if(user_led!==0) $fatal(1,"lock solid"); end
        sfp_los=1; tick(3);
        if(user_led!==1) $fatal(1,"light loss takes precedence over lock");
        sfp_mod_abs=1; tick(3);
        on_count=0;
        repeat(16) begin tick(1); if(user_led===0) on_count++; end
        if(on_count!=8) $fatal(1,"absent after removal");
        $display("PASS: reset and all receiver LED states"); $finish;
    end
endmodule
