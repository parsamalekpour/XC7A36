`timescale 1ns/1ps
// Synthetic phase/line model; run with XSIM. No PCB timing model.
module seeded_case #(parameter CASE=0)(output reg done=0);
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
    localparam integer SEED=CASE==1?10:CASE==3?-1:2;
    phase_scan_v7 #(.RESET_BIT(2),.SETTLE_BITS(4),.TIMEOUT_BITS(14),
        .TARGET_LINES(16),.ACTIVITY_BITS(10),.FAST_LINES(4),.FAST_TIMEOUT_BITS(10),
        .WARM_SCAN_LINES(8),.WARM_POINT_TIMEOUT_BITS(9),
        .BOOT_PHASE_INDEX(SEED),.BOOT_VERIFY_LINES(8)) dut(.*);
    reg [8:0] physical_phase=0;
    reg [3:0] div=0;
    reg [5:0] test_line=0;
    reg delayed_bad=0, late_injected=0, force_unlock=0;
    reg saw_seed=0,saw_cold=0,saw_timeout=0,saw_warm_sweep=0;
    integer seed_checks=0;
    wire clean=physical_phase[8:4]<=4;
    always @(posedge clk) begin
        mmcm_locked<=!mmcm_reset&&!force_unlock; psdone<=psen;
        if(mmcm_reset) physical_phase<=0;
        else if(psen) physical_phase<=psincdec?physical_phase+1'b1:physical_phase-1'b1;
        div<=div+1'b1; if(&div) heartbeat<=~heartbeat;
        qualified<=enable?2'b01:2'b00;
        delayed_bad<=0;
        if(delayed_bad) event_toggles[3:1]<=~event_toggles[3:1];
        if(state==3||state==11) begin
            if(&div&&test_line<16) begin
                event_toggles[0]<=~event_toggles[0];
                if(!clean) delayed_bad<=1;
                test_line<=test_line+1'b1;
            end
        end else test_line<=0;
        if(state==14&&(&div)) begin
            event_toggles[0]<=~event_toggles[0];
            if(dut.seed_attempt) seed_checks<=seed_checks+1;
            if(!clean) delayed_bad<=1;
            else if(CASE==2&&dut.seed_attempt&&!late_injected&&dut.test_checked==7) begin
                delayed_bad<=1; late_injected<=1;
            end
        end
        if(dut.seed_attempt) saw_seed<=1;
        if(state==3&&!dut.warm_sweep) saw_cold<=1;
        if(dut.seed_attempt&&(&dut.fast_timer)) saw_timeout<=1;
        if(dut.warm_sweep) saw_warm_sweep<=1;
        if(state==10) $fatal(1,"Unexpected failure in case %d",CASE);
        if(state==9&&CASE==2&&seed_checks<16) $fatal(1,"Late CRC got admitted before renewed streak");
    end
    task unlock;
        begin
            @(negedge clk); force_unlock=1;
            repeat(8) @(negedge clk); force_unlock=0;
        end
    endtask
    initial begin
        if(CASE==4) begin
            wait(state==14&&dut.test_checked>=2); unlock();
        end
        wait(state==9); @(negedge clk);
        if(selected_index!=2||phase_step!=32||!dut.cache_valid||dut.seed_pending)
            $fatal(1,"Wrong admitted phase case %d",CASE);
        case(CASE)
          1: if(!saw_seed||!saw_timeout||!saw_cold||saw_warm_sweep||pass_mask!=21'h1f) $fatal(1,"Stale seed failed full cold fallback");
          3: if(saw_seed||!saw_cold||pass_mask!=21'h1f) $fatal(1,"Disabled seed changed cold path");
          default: begin
              if(!saw_seed||saw_cold||pass_mask!=21'h4||valid_mask!=21'h4||dut.phase_lines[2]!=8) $fatal(1,"Seed did not qualify correctly");
              if(CASE==2&&!late_injected) $fatal(1,"Late CRC test missed");
              unlock(); wait(state!=9); wait(state==9); @(negedge clk);
              if(dut.phase_lines[2]!=4||selected_index!=2||saw_cold||saw_warm_sweep) $fatal(1,"Warm reconnect did not reuse 4-line cache");
          end
        endcase
        done=1;
    end
endmodule
module tb_saved_phase;
    wire [4:0] done;
    genvar i;
    generate for(i=0;i<5;i=i+1) begin: cases
        seeded_case #(.CASE(i)) u_case(done[i]);
    end endgenerate
    initial begin wait(&done);$display("PASS: good seed, stale seed/full fallback, late CRC, disabled seed, interrupted initial seed and warm reuse");$finish;end
    initial begin #600000;$fatal(1,"Timeout");end
endmodule
