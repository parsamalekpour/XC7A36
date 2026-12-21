`timescale 1ns/1ps
// Mock native UI, NOT simulated MIG or DRAM PHY. Independent random
// backpressure on data and commands; 8-address region, two sweeps.
module tb_ram_test_engine;
    reg clk=0;always #5 clk=~clk;
    reg reset=1,calibrated=0,app_rdy=0,app_wdf_rdy=0;
    reg [63:0] app_rd_data=0;
    reg app_rd_data_valid=0,app_rd_data_end=0;
    wire [28:0] app_addr,bad_address;
    wire [2:0] app_cmd,state;
    wire app_en,app_wdf_wren,app_wdf_end,pass_done,fail;
    wire [63:0] app_wdf_data,bad_expected,bad_actual;
    wire [7:0] app_wdf_mask;
    wire [1:0] passes,error_code;
    wire [26:0] written_bursts,checked_bursts;
    ram_test_engine #(.BURST_BITS(3)) dut(.*);
    reg [63:0] mem[0:7];
    reg [63:0] pending_data=0;
    reg pending=0;
    reg [2:0] read_index=0;
    integer read_delay=0,write_count=0,read_count=0;
    reg inject=0;
    always @(posedge clk) begin
        app_rdy<=($urandom_range(0,3)!=0);
        app_wdf_rdy<=($urandom_range(0,3)!=0);
        app_rd_data_valid<=0;app_rd_data_end<=0;
        if(reset) begin pending<=0;read_delay<=0;write_count<=0;read_count<=0;end
        else begin
            if(app_wdf_rdy&&app_wdf_wren) begin
                if(pending||!app_wdf_end||app_wdf_mask!=0) $fatal(1,"bad write data");
                pending_data<=app_wdf_data;pending<=1;
            end
            if(app_rdy&&app_en) begin
                if(app_addr[2:0]!=0||app_addr>=64) $fatal(1,"bad address");
                if(app_cmd==0) begin
                    if(!pending) $fatal(1,"command before data");
                    mem[app_addr[5:3]]<=pending_data;pending<=0;write_count<=write_count+1;
                end else if(app_cmd==1) begin
                    if(read_delay!=0) $fatal(1,"multiple reads pending");
                    read_index<=app_addr[5:3];read_delay<=3;read_count<=read_count+1;
                end else $fatal(1,"bad command");
            end
            if(read_delay==1) begin
                app_rd_data<=mem[read_index]^(inject&&read_index==3?64'h1:64'h0);
                app_rd_data_valid<=1;app_rd_data_end<=1;read_delay<=0;
            end else if(read_delay>1) read_delay<=read_delay-1;
        end
    end
    initial begin
        repeat(5) @(negedge clk);reset=0;calibrated=1;
        wait(pass_done||fail);
        @(negedge clk);
        if(fail||!pass_done||passes!=2||write_count!=16||read_count!=16||checked_bursts!=8)
            $fatal(1,"wrong successful test");
        reset=1;repeat(3) @(negedge clk);reset=0;inject=1;
        wait(pass_done||fail);@(negedge clk);
        if(!fail||pass_done||bad_address!=24||error_code!=1||(bad_actual^bad_expected)!=64'h1)
            $fatal(1,"wrong injected error result");
        $display("PASS: mock native UI backpressure, two sweeps, injected compare error");
        $finish;
    end
    initial begin repeat(5000) @(posedge clk);$fatal(1,"test timed out");end
endmodule
