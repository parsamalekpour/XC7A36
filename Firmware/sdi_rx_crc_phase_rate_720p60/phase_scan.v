// Laboratory-only eye search, using line integrity as the phase score.
// 891MHz VCO, 1/(56*891MHz) ~20.04ps per PS step. 336 steps per 148.5MHz period; 21 samples, stride 16.
// Measure the same number of checked lines at every phase, with timeout.
// Prefer center of longest clean run; otherwise select by weighted error
// scores using adjacent phase results. No error-free phase is assumed.
module phase_scan #(
    parameter integer RESET_BIT=23,
    parameter integer SETTLE_BITS=16,
    parameter integer TIMEOUT_BITS=30,
    parameter integer TARGET_LINES=250000,
    parameter integer ACTIVITY_BITS=20
)(
    input wire clk,mmcm_locked,psdone,
    input wire [9:0] event_toggles,
    input wire [1:0] qualified,
    input wire heartbeat,
    input wire [4:0] view_index,
    output wire des_reset_n,mmcm_reset,enable,
    output reg psen=0,psincdec=0,
    output wire user_led,
    output reg [31:0] lines_checked=0,y_crc_errors=0,c_crc_errors=0,
    output reg [31:0] crc_bad_lines=0,framing_errors=0,
    output wire [3:0] status_flags,
    output reg [20:0] pass_mask=0,
    output reg [8:0] phase_step=0,
    output reg [3:0] state=0,
    output reg [4:0] selected_index=0,
    output reg [20:0] valid_mask=0,
    output reg [31:0] view_lines=0,view_y_errors=0,view_c_errors=0,
    output reg [31:0] view_crc_bad=0,view_framing=0
);
    localparam RESET=0, WAIT_LOCK=1, SETTLE=2, TEST=3, MOVE=4,
               WAIT_PS=5, SEARCH=6, CHOOSE=7, FINAL_SETTLE=8, RUN=9, FAIL=10,
               FIND_LOAD=11, FIND_SUM=12, FIND_COMPARE=13, FIND_TOTAL=14, STORE=15;
    reg [RESET_BIT:0] reset_timer=0;
    always @(posedge clk) if(!reset_timer[RESET_BIT]) reset_timer<=reset_timer+1'b1;
    assign des_reset_n=reset_timer[RESET_BIT];
    assign mmcm_reset=!des_reset_n || state==RESET;
    assign enable=(state==SETTLE || state==TEST || state==FINAL_SETTLE || state==RUN);
    (* ASYNC_REG="TRUE" *) reg [10:0] e1=0,e2=0;
    (* ASYNC_REG="TRUE" *) reg [1:0] q1=0,q2=0;
    (* ASYNC_REG="TRUE" *) reg l1=0,l2=0;
    reg [10:0] prev=0;
    wire [10:0] changes=e2^prev;
    wire [4:0] events=changes[4:0]|changes[9:5];
    wire unique_align=(q2==2'b01 || q2==2'b10);
    always @(posedge clk) begin
        e1<={heartbeat,event_toggles}; e2<=e1; prev<=e2;
        q1<=qualified; q2<=q1; l1<=mmcm_locked; l2<=l1;
    end
    reg [TIMEOUT_BITS-1:0] timer=0;
    reg [4:0] sample_index=0,search_idx=0,runlen=0,bestlen=0,bestend=0;
    reg [5:0] search_count=0;
    reg [8:0] target_step=0;
    reg final_move=0,test_ambiguous=0;
    reg [31:0] test_checked=0,test_y=0,test_c=0,test_bad=0,test_frame=0;
    reg [31:0] phase_lines[0:20],phase_y[0:20],phase_c[0:20],phase_bad[0:20],phase_frame[0:20];
    reg [35:0] scores[0:20];
    integer ii;
    initial for(ii=0;ii<21;ii=ii+1) begin
        phase_lines[ii]=0; phase_y[ii]=0; phase_c[ii]=0;
        phase_bad[ii]=0; phase_frame[ii]=0; scores[ii]=0;
    end
    wire [4:0] read_idx=view_index<=20?view_index:5'd0;
    always @(posedge clk) begin
        view_lines<=phase_lines[read_idx]; view_y_errors<=phase_y[read_idx];
        view_c_errors<=phase_c[read_idx]; view_crc_bad<=phase_bad[read_idx];
        view_framing<=phase_frame[read_idx];
    end
    wire [4:0] next_run=runlen==5'd21 ? 5'd21 : runlen+1'b1;
    wire [5:0] center_raw={1'b0,bestend}+6'd21-((bestlen-1'b1)>>1);
    wire [4:0] center_idx=center_raw>=21 ? center_raw-6'd21 : center_raw;
    // Rank nonzero-error points with equal line counts. A framing event
    // receives weight 16 (explicit diagnostic policy, not a BER estimate).
    reg [4:0] find_idx=0,best_single_idx=0,best_triple_idx=0;
    wire [4:0] prev_idx=find_idx==0?5'd20:find_idx-1'b1;
    wire [4:0] next_idx=find_idx==20?5'd0:find_idx+1'b1;
    reg [35:0] score_mid=0,score_prev=0,score_next=0;
    reg [36:0] neighbor_sum=0;
    reg [37:0] total_score=0,best_triple=0;
    reg [35:0] best_single=0,best_triple_mid=0;
    reg single_ok=0,triple_ok=0,have_single=0,have_triple=0;
    wire [4:0] chosen_idx=bestlen!=0?center_idx:
                             have_triple?best_triple_idx:best_single_idx;
    reg [24:0] blink=0;
    reg [ACTIVITY_BITS-1:0] activity_timer=0;
    reg seen_check=0,recent_check=0,had_error=0,seen_heartbeat=0,recent_heartbeat=0;
    always @(posedge clk) begin
        blink<=blink+1'b1;
        psen<=0;
        if(!des_reset_n || (!l2 && state!=RESET && state!=WAIT_LOCK)) begin
            state<=RESET; timer<=0; pass_mask<=0; valid_mask<=0; phase_step<=0;
            sample_index<=0; final_move<=0; selected_index<=0;
            lines_checked<=0; y_crc_errors<=0; c_crc_errors<=0;
            crc_bad_lines<=0; framing_errors<=0; had_error<=0;
            activity_timer<=0; seen_check<=0; recent_check<=0;
            seen_heartbeat<=0; recent_heartbeat<=0;
        end else case(state)
            RESET: begin
                // Hold reset long enough to make phase_step=0 physical.
                if(&timer[11:0]) begin timer<=0; state<=WAIT_LOCK; end
                else timer<=timer+1'b1;
            end
            WAIT_LOCK: if(l2) begin timer<=0; state<=SETTLE; end
            SETTLE: begin
                if(&timer[SETTLE_BITS-1:0]) begin
                    timer<=0; test_checked<=0; test_y<=0; test_c<=0;
                    test_bad<=0; test_frame<=0; test_ambiguous<=0; state<=TEST;
                end else timer<=timer+1'b1;
            end
            TEST: begin
                // Ignore samples without unique alignment when scoring a
                // complete measurement. Loss of framing is counted, but
                // timeout/multiple alignment invalidate a phase.
                if(q2==2'b11) test_ambiguous<=1;
                if(events[0]) test_checked<=test_checked+1'b1;
                if(events[1]) test_y<=test_y+1'b1;
                if(events[2]) test_c<=test_c+1'b1;
                if(events[3]) test_bad<=test_bad+1'b1;
                if(events[4]) test_frame<=test_frame+1'b1;
                if(&timer || (events[0] && test_checked==TARGET_LINES-1)) begin
                    state<=STORE; timer<=0;
                end else timer<=timer+1'b1;
            end
            STORE: begin
                // Registered counters include the last event in the window.
                phase_lines[sample_index]<=test_checked;
                phase_y[sample_index]<=test_y;
                phase_c[sample_index]<=test_c;
                phase_bad[sample_index]<=test_bad;
                phase_frame[sample_index]<=test_frame;
                scores[sample_index]<={4'b0,test_bad}+{test_frame,4'b0};
                valid_mask[sample_index]<=!test_ambiguous && test_checked==TARGET_LINES;
                pass_mask[sample_index]<=!test_ambiguous && test_checked==TARGET_LINES &&
                    test_bad==0 && test_y==0 && test_c==0 && test_frame==0;
                if(sample_index==20) begin
                    state<=SEARCH; search_idx<=0; search_count<=0;
                    runlen<=0; bestlen<=0; bestend<=0;
                    find_idx<=0; have_single<=0; have_triple<=0;
                end else begin
                    sample_index<=sample_index+1'b1;
                    target_step<={(sample_index+5'd1),4'b0000};
                    final_move<=0; state<=MOVE;
                end
            end
            MOVE: begin
                if(phase_step==target_step) begin
                    timer<=0; state<=final_move?FINAL_SETTLE:SETTLE;
                end else begin
                    psincdec<=phase_step<target_step;
                    psen<=1; state<=WAIT_PS; timer<=0;
                end
            end
            WAIT_PS: begin
                if(psdone) begin
                    phase_step<=psincdec?phase_step+1'b1:phase_step-1'b1;
                    state<=MOVE;
                end else if(&timer[11:0]) begin
                    // No acknowledgement: do not hang forever or guess phase.
                    state<=FAIL;
                end else timer<=timer+1'b1;
            end
            SEARCH: begin
                // Twice around the mask allows a clean run to cross phase zero.
                if(pass_mask[search_idx]) begin
                    runlen<=next_run;
                    if(next_run>bestlen) begin bestlen<=next_run; bestend<=search_idx; end
                end else runlen<=0;
                search_idx<=search_idx==20?0:search_idx+1'b1;
                if(search_count==41) begin
                    if(|pass_mask) state<=CHOOSE;
                    else state<=FIND_LOAD;
                end else search_count<=search_count+1'b1;
            end
            FIND_LOAD: begin
                score_mid<=scores[find_idx]; score_prev<=scores[prev_idx]; score_next<=scores[next_idx];
                single_ok<=valid_mask[find_idx];
                triple_ok<=valid_mask[find_idx] && valid_mask[prev_idx] && valid_mask[next_idx];
                state<=FIND_SUM;
            end
            FIND_SUM: begin
                neighbor_sum<={1'b0,score_prev}+{1'b0,score_next};
                state<=FIND_TOTAL;
            end
            FIND_TOTAL: begin
                total_score<={1'b0,neighbor_sum}+{1'b0,score_mid,1'b0};
                state<=FIND_COMPARE;
            end
            FIND_COMPARE: begin
                if(single_ok && (!have_single || score_mid<best_single)) begin
                    have_single<=1; best_single<=score_mid; best_single_idx<=find_idx;
                end
                if(triple_ok && (!have_triple || total_score<best_triple ||
                   (total_score==best_triple && score_mid<best_triple_mid))) begin
                    have_triple<=1; best_triple<=total_score;
                    best_triple_mid<=score_mid; best_triple_idx<=find_idx;
                end
                if(find_idx==20) state<=CHOOSE;
                else begin find_idx<=find_idx+1'b1; state<=FIND_LOAD; end
            end
            CHOOSE: begin
                if(bestlen==0 && !have_single) state<=FAIL;
                else begin
                    selected_index<=chosen_idx;
                    target_step<={chosen_idx,4'b0000};
                    final_move<=1; state<=MOVE;
                end
            end
            FINAL_SETTLE: begin
                if(&timer[SETTLE_BITS-1:0]) begin
                    state<=RUN; activity_timer<=0;
                    seen_check<=0; recent_check<=0;
                    seen_heartbeat<=0; recent_heartbeat<=0;
                end else timer<=timer+1'b1;
            end
            RUN: begin
                if(events[0] && !(&lines_checked)) lines_checked<=lines_checked+1'b1;
                if(events[1] && !(&y_crc_errors)) y_crc_errors<=y_crc_errors+1'b1;
                if(events[2] && !(&c_crc_errors)) c_crc_errors<=c_crc_errors+1'b1;
                if(events[3] && !(&crc_bad_lines)) crc_bad_lines<=crc_bad_lines+1'b1;
                if(events[4] && !(&framing_errors)) framing_errors<=framing_errors+1'b1;
                if(|events[4:1]) had_error<=1;
                activity_timer<=activity_timer+1'b1;
                if(&activity_timer) begin
                    recent_check<=seen_check|events[0]; seen_check<=0;
                    recent_heartbeat<=seen_heartbeat|changes[10]; seen_heartbeat<=0;
                end else begin
                    seen_check<=seen_check|events[0];
                    seen_heartbeat<=seen_heartbeat|changes[10];
                end
            end
            FAIL: ; // scan failed, keep mask readable; reprogram or relock to retry
            default: state<=RESET;
        endcase
    end
    assign status_flags={had_error,state==RUN && unique_align,recent_check,recent_heartbeat};
    // Active-low LED: off=no lock; fast=scan/no checks; slow=fail/error; solid=clean.
    assign user_led=(!l2 || state==RESET || state==WAIT_LOCK)?1'b1:
                    (state==FAIL || (state==RUN && had_error))?blink[24]:
                    (state!=RUN || !unique_align || !recent_check || !recent_heartbeat)?blink[21]:1'b0;
endmodule
