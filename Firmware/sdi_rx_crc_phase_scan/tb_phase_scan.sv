`timescale 1ns/1ps
// Mock dynamic PS acknowledgement and a circular clean window, independent
// of the physical MMCM. Tests scanning from zero and wrapping the mask.
module tb_phase_scan;
    reg clk=0; always #1 clk=~clk;
    wire des_reset_n,mmcm_reset,enable,psen,psincdec,user_led;
    reg mmcm_locked=0,psdone=0,heartbeat=0;
    reg [9:0] event_toggles=0;
    reg [1:0] qualified=0;
    wire [31:0] lines_checked,y_crc_errors,c_crc_errors,crc_bad_lines,framing_errors;
    wire [3:0] status_flags,state;
    wire [20:0] pass_mask;
    wire [7:0] phase_step;
    wire [4:0] selected_index;
    phase_scan #(.RESET_BIT(2),.SETTLE_BITS(4),.TEST_BITS(13),.MIN_GOOD(10)) dut(.*);
    localparam [20:0] EXPECT=21'b111000000000000000111;
    reg [7:0] physical_phase=0;
    reg [3:0] div=0;
    always @(posedge clk) begin
        mmcm_locked<=!mmcm_reset;
        psdone<=psen;
        if(mmcm_reset) physical_phase<=0;
        else if(psen) physical_phase<=psincdec?physical_phase+1'b1:physical_phase-1'b1;
        div<=div+1'b1;
        if(&div) heartbeat<=~heartbeat;
        if(enable && EXPECT[physical_phase[7:3]]) begin
            qualified<=2'b01;
            if(&div) event_toggles[0]<=~event_toggles[0];
        end else qualified<=0;
    end
    initial begin
        wait(state==9 || state==10);
        if(state!=9 || pass_mask!=EXPECT || selected_index!=0 || phase_step!=0)
            $fatal(1,"bad scan: state %d mask %h selected %d step %d",state,pass_mask,selected_index,phase_step);
        repeat(9000) @(posedge clk);
        if(lines_checked<10 || y_crc_errors!=0 || crc_bad_lines!=0)
            $fatal(1,"bad post-calibration counts");
        $display("PASS: mock scan and selected circular eye"); $finish;
    end
    initial begin repeat(300000) @(posedge clk); $fatal(1,"scan timed out"); end
endmodule
