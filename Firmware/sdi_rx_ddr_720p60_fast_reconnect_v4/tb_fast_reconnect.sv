`timescale 1ns/1ps
// Real scanner RTL with synthetic MMCM handshakes and line-error toggles.
// Timing values scaled down. This is not a PCB or SDI source model.
module reconnect_case #(parameter CASE=0)(output reg done=0);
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
                 .TARGET_LINES(32),.ACTIVITY_BITS(10),.FAST_LINES(4),
                 .FAST_TIMEOUT_BITS(9),.WARM_SCAN_LINES(8),
                 .WARM_POINT_TIMEOUT_BITS(8)) dut(.*);
    reg [8:0] physical_phase=0;
    reg [3:0] div=0;
    reg [5:0] test_line=0;
    reg [3:0] prev_state=0;
    reg delayed_bad=0;
    wire [4:0] idx=physical_phase[8:4];
    reg force_unlock=0,shift_eye=0,no_video=0,resumed=0,late_injected=0;
    reg budget_expired=0,sweep_seen=0;
    integer fast_events=0;
    wire clean=CASE==1?(idx==9):CASE==3?(idx==0||idx>=19):
                 shift_eye?(idx>=8&&idx<=12):(idx<=4);
    // Cold and warm sample targets; fast verify keeps receiving lines until
    // it succeeds or expires. Drive error toggles a cycle after line toggle
    // to exercise the independently synchronized drain.
    wire [31:0] target=dut.warm_sweep?8:32;
    always @(posedge clk) begin
        mmcm_locked<=!mmcm_reset&&!force_unlock;psdone<=psen;
        if(mmcm_reset) physical_phase<=0;
        else if(psen) physical_phase<=psincdec?physical_phase+1'b1:physical_phase-1'b1;
        div<=div+1'b1;
        if(&div) heartbeat<=~heartbeat;
        qualified<=enable&&!no_video?2'b01:2'b00;
        delayed_bad<=0;prev_state<=state;
        if(delayed_bad) event_toggles[3:1]<=~event_toggles[3:1];
        if(state==3||state==11) begin
            if(&div&&test_line<target&&!no_video) begin
                event_toggles[0]<=~event_toggles[0];
                if(state==3&&!clean&&test_line==target-1) delayed_bad<=1;
                if(state==11&&CASE==2&&test_line==target-1) delayed_bad<=1;
                test_line<=test_line+1'b1;
            end
        end else test_line<=0;
        if(state==14&&(&div)&&!no_video) begin
            event_toggles[0]<=~event_toggles[0];
            fast_events<=fast_events+1;
            if(!clean) delayed_bad<=1;
            // Last line of initial warm streak: late error must prohibit
            // RUN until a new full clean streak completes.
            else if(CASE==6&&!late_injected&&dut.test_checked==3) begin
                delayed_bad<=1;late_injected<=1;
            end
        end
        if(state==9&&(&div)) event_toggles[0]<=~event_toggles[0];
        if(resumed&&dut.warm_sweep) sweep_seen<=1;
        if(resumed&&state==14&&(&dut.fast_timer)) budget_expired<=1;
        if(resumed&&state==9&&CASE==6&&late_injected&&fast_events<8)
            $fatal(1,"Late warm CRC reached RUN before fresh streak");
    end
    task unlock;
        begin
            @(negedge clk);force_unlock=1;
            repeat(8) @(negedge clk);
            force_unlock=0;
        end
    endtask
    initial begin
        if(CASE==4) begin
            wait(valid_mask==21'h7); unlock();
        end
        wait(state==9||state==10);
        @(negedge clk);
        case(CASE)
          1: begin
            if(state!=10||valid_mask!=21'h1fffff||pass_mask!=21'h200||dut.cache_valid) $fatal(1,"Narrow cold eye accepted");
            done=1;
          end
          2: begin
            if(state!=10||valid_mask!=21'h1f||pass_mask!=21'h1f||selected_index!=2||dut.cache_valid) $fatal(1,"Late cold CRC accepted");
            done=1;
          end
          3: begin
            if(state!=9||valid_mask!=21'h1fffff||pass_mask!=21'h180001||selected_index!=20||phase_step!=320) $fatal(1,"Wrapped cold fallback rejected");
            done=1;
          end
          default: begin
            if(state!=9||valid_mask!=21'h1f||pass_mask!=21'h1f||selected_index!=2||phase_step!=32||!dut.cache_valid) $fatal(1,"Cold eye rejected");
            if(CASE==4) begin
                if(!status_flags[3]) $fatal(1,"Cold restart missing lock-loss flag");
                done=1;
            end else begin
                resumed=1;
                if(CASE==5) shift_eye=1;
                if(CASE==7) no_video=1;
                unlock();
                wait(state!=9);
                if(CASE==7) begin
                    wait(dut.warm_sweep);
                    // No valid signal during the short cached attempt;
                    // allow it to return during bounded short scanning.
                    repeat(200) @(negedge clk);no_video=0;
                end
                wait(state==9);@(negedge clk);
                if(CASE==5) begin
                    if(!sweep_seen||!budget_expired||selected_index!=10||phase_step!=160||pass_mask!=21'h1f00)
                        $fatal(1,"Changed eye not recovered by short sweep");
                end else if(CASE==7) begin
                    if(!sweep_seen||!budget_expired||!dut.cache_valid||state!=9)
                        $fatal(1,"Delayed source did not recover");
                end else begin
                    if(sweep_seen||selected_index!=2||phase_step!=32||valid_mask!=21'h4||pass_mask!=21'h4||!status_flags[3])
                        $fatal(1,"Warm reuse incorrectly scanned or wrong phase");
                    if(CASE==6&&!late_injected) $fatal(1,"Late CRC test failed to inject");
                end
                done=1;
            end
          end
        endcase
    end
endmodule
module tb_fast_reconnect;
    wire [7:0] done;
    genvar i;
    generate for(i=0;i<8;i=i+1) begin: cases
        reconnect_case #(.CASE(i)) u_case(done[i]);
    end endgenerate
    initial begin wait(&done);$display("PASS: cold admission/rejection, cached warm recovery, changed eye, late CRC retry, delayed source");$finish;end
    initial begin #600000;$fatal(1,"Timeout");end
endmodule
