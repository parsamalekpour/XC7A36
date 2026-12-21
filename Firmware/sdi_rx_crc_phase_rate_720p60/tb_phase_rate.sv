`timescale 1ns/1ps
// Mock PS engine and aligned-line events. All phases complete exactly
// 32 checks. Phases 8,9,10 have least errors; middle (9) wins.
module tb_phase_rate;
    reg clk=0; always #1 clk=~clk;
    wire des_reset_n,mmcm_reset,enable,psen,psincdec,user_led;
    reg mmcm_locked=0,psdone=0,heartbeat=0;
    reg [9:0] event_toggles=0;
    reg [1:0] qualified=0;
    reg [4:0] view_index=0;
    wire [31:0] lines_checked,y_crc_errors,c_crc_errors,crc_bad_lines,framing_errors;
    wire [31:0] view_lines,view_y_errors,view_c_errors,view_crc_bad,view_framing;
    wire [3:0] status_flags,state;
    wire [20:0] pass_mask,valid_mask;
    wire [8:0] phase_step;
    wire [4:0] selected_index;
    phase_scan #(.RESET_BIT(2),.SETTLE_BITS(4),.TIMEOUT_BITS(14),
                 .TARGET_LINES(32),.ACTIVITY_BITS(10)) dut(.*);
    reg [8:0] physical_phase=0;
    reg [3:0] div=0;
    reg [5:0] test_line=0;
    wire [4:0] idx=physical_phase[8:4];
    wire [5:0] bad_limit=idx==9?1:(idx==8||idx==10)?2:8;
    always @(posedge clk) begin
        mmcm_locked<=!mmcm_reset;
        psdone<=psen;
        if(mmcm_reset) physical_phase<=0;
        else if(psen) physical_phase<=psincdec?physical_phase+1'b1:physical_phase-1'b1;
        div<=div+1'b1;
        if(&div) heartbeat<=~heartbeat;
        qualified<=enable?2'b01:2'b00;
        if(state==3) begin
            if(&div && test_line<32) begin
                event_toggles[0]<=~event_toggles[0];
                if(test_line<bad_limit) event_toggles[3:1]<=~event_toggles[3:1];
                test_line<=test_line+1'b1;
            end
        end else test_line<=0;
        if(state==9 && &div) event_toggles[0]<=~event_toggles[0];
    end
    initial begin
        wait(state==9 || state==10);
        if(state!=9 || valid_mask!=21'h1fffff || pass_mask!=0 ||
            selected_index!=9 || phase_step!=144)
            $fatal(1,"bad scan: state %d valid %h clean %h selected %d",state,valid_mask,pass_mask,selected_index);
        view_index=9; repeat(4) @(negedge clk);
        if(view_lines!=32 || view_crc_bad!=1 || view_y_errors!=1 || view_c_errors!=1 || view_framing!=0)
            $fatal(1,"bad stored row");
        repeat(1500) @(negedge clk);
        if(lines_checked<10 || y_crc_errors!=0)
            $fatal(1,"bad run counter");
        $display("PASS: fixed sample counts and minimum-error phase"); $finish;
    end
    initial begin repeat(50000) @(posedge clk); $fatal(1,"scan timed out"); end
endmodule
