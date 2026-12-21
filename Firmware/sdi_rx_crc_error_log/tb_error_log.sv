`timescale 1ns/1ps
// Mock independent clocks and freeze. Does not exercise MMCM or physical I/O.
module tb_error_log;
    reg coreclk=0,status_clk=0;
    always #3 coreclk=~coreclk;
    always #5 status_clk=~status_clk;
    reg run_status=0,freeze_req=0;
    reg [1:0] diag_pulse=0;
    reg [87:0] diag_data0=0,diag_data1=0;
    reg [5:0] log_index=0;
    wire [127:0] log_data;
    wire [6:0] log_count;
    wire log_frozen;
    error_log dut(.*);
    task automatic event_record(input [1:0] p,input [87:0] d0,d1);
        begin
            @(negedge coreclk); diag_pulse=p; diag_data0=d0; diag_data1=d1;
            @(negedge coreclk); diag_pulse=0;
        end
    endtask
    initial begin
        repeat(5) @(negedge status_clk); run_status=1;
        repeat(8) @(negedge coreclk);
        event_record(2'b01,88'h1234,88'h0000);
        event_record(2'b10,88'h0000,88'h5678);
        event_record(2'b11,88'h9abc,88'h0000);
        repeat(6) @(negedge status_clk);
        freeze_req=1; wait(log_frozen); repeat(6) @(negedge status_clk);
        if(log_count!=3) $fatal(1,"wrong partial log count");
        log_index=0; repeat(3) @(negedge status_clk);
        if(log_data[87:0]!=88'h1234||log_data[120]) $fatal(1,"wrong first row");
        log_index=1; repeat(3) @(negedge status_clk);
        if(log_data[87:0]!=88'h5678||!log_data[120]) $fatal(1,"wrong second row");
        log_index=2; repeat(3) @(negedge status_clk);
        if(log_data[87:0]!=88'h9abc||!log_data[121]) $fatal(1,"wrong third row");
        event_record(2'b01,88'hffff,0);
        repeat(6) @(negedge status_clk);
        if(log_count!=3) $fatal(1,"freeze did not stop capture");
        run_status=0; freeze_req=0;
        repeat(10) @(negedge status_clk); run_status=1;
        repeat(8) @(negedge coreclk);
        repeat(64) event_record(2'b01,88'habcd,0);
        wait(log_frozen); repeat(6) @(negedge status_clk);
        if(log_count!=64) $fatal(1,"full log count wrong");
        log_index=63; repeat(3) @(negedge status_clk);
        if(log_data[87:0]!=88'habcd) $fatal(1,"last full row wrong");
        $display("PASS: async read after partial freeze, dual hypothesis flag, full freeze"); $finish;
    end
    initial begin repeat(20000) @(posedge status_clk); $fatal(1,"test timed out"); end
endmodule
