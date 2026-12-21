`timescale 1ns/1ps
module phase_case #(parameter CASE=0)(output reg done=0);
    reg clk=0;always #1 clk=~clk;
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
    reg delayed_bad=0;
    wire [4:0] idx=physical_phase[8:4];
    wire clean=CASE==1?(idx==9):CASE==3?(idx==0||idx>=19):(idx<=4);
    reg force_unlock=0;
    initial if(CASE==4) begin
        wait(valid_mask==21'h7);
        @(negedge clk); force_unlock=1;
        repeat(8) @(negedge clk);
        force_unlock=0;
    end
    always @(posedge clk) begin
        mmcm_locked<=!mmcm_reset&&!force_unlock;psdone<=psen;
        if(mmcm_reset) physical_phase<=0;
        else if(psen) physical_phase<=psincdec?physical_phase+1'b1:physical_phase-1'b1;
        div<=div+1'b1;
        if(&div) heartbeat<=~heartbeat;
        qualified<=enable?2'b01:2'b00;
        delayed_bad<=0;
        if(delayed_bad) event_toggles[3:1]<=~event_toggles[3:1];
        if(state==3||state==11) begin
            if(&div&&test_line<32) begin
                event_toggles[0]<=~event_toggles[0];
                // Nonclean points have one error on the LAST test line.
                // Final verification case injects error one cycle after
                // final line event to exercise the guard drain.
                if(state==3&&!clean&&test_line==31) delayed_bad<=1;
                if(state==11&&CASE==2&&test_line==31) delayed_bad<=1;
                test_line<=test_line+1'b1;
            end
        end else test_line<=0;
        if(state==9&&(&div)) event_toggles[0]<=~event_toggles[0];
    end
    initial begin
        wait(state==9||state==10);
        case(CASE)
          0: if(state!=9||valid_mask!=21'h1f||pass_mask!=21'h1f||selected_index!=2||phase_step!=32||status_flags[3]) $fatal(1,"early clean eye rejected");
          1: if(state!=10||valid_mask!=21'h1fffff||pass_mask!=21'h200) $fatal(1,"narrow eye accepted");
          2: if(state!=10||valid_mask!=21'h1f||pass_mask!=21'h1f||selected_index!=2) $fatal(1,"late final CRC accepted");
          3: if(state!=9||valid_mask!=21'h1fffff||pass_mask!=21'h180001||selected_index!=20||phase_step!=320) $fatal(1,"wrapped fallback eye rejected");
          4: if(state!=9||valid_mask!=21'h1f||pass_mask!=21'h1f||selected_index!=2||phase_step!=32||!status_flags[3]) $fatal(1,"lock loss restart or sticky flag failed");
        endcase
        done=1;
    end
endmodule
module tb_phase_guard;
 wire a,b,c,d,e;
 phase_case #(.CASE(0)) u0(a);
 phase_case #(.CASE(1)) u1(b);
 phase_case #(.CASE(2)) u2(c);
 phase_case #(.CASE(3)) u3(d);
 phase_case #(.CASE(4)) u4(e);
 initial begin wait(a&&b&&c&&d&&e);$display("PASS: early eye, narrow rejection, late final CRC rejection, wrap fallback, lock restart");$finish;end
 initial begin #200000;$fatal(1,"timeout");end
endmodule
