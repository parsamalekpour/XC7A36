// Laboratory-only eye search, using line integrity as the phase score.
// 891MHz VCO, 1/(56*891MHz) ~20.04ps per PS step. 336 steps per 148.5MHz period; 21 samples, stride 16.
// Measure the same number of checked lines at every phase, with timeout.
// V7: try the bitstream seed first with fresh 512-line CRC verification.
// An unconfirmed seed failure falls back to the original long cold scan.
// V4: remember the last independently
// qualified phase across RX MMCM resets. Reapply it using acknowledged
// phase steps, then require a fresh 64-line clean streak + late-event drain.
// If that fails, perform a bounded short eye sweep and recheck its center.
// Never grant RUN solely from a cached phase or MMCM lock. The full RX
// frame parser and DDR readback remain independent publication gates.
// This is empirical calibration, NOT proof of external setup/hold closure.
module phase_scan_v7 #(
    parameter integer RESET_BIT=23,
    parameter integer SETTLE_BITS=16,
    parameter integer TIMEOUT_BITS=30,
    parameter integer TARGET_LINES=250000,
    parameter integer ACTIVITY_BITS=20,
    parameter integer MIN_CLEAN_POINTS=3,
    parameter integer EARLY_CLEAN_POINTS=5,
    parameter integer FAST_LINES=64,
    parameter integer FAST_TIMEOUT_BITS=25,
    parameter integer WARM_SCAN_LINES=512,
    parameter integer WARM_POINT_TIMEOUT_BITS=22,
    // -1 disables the seed; valid measured indices are 0..20.
    parameter integer BOOT_PHASE_INDEX=-1,
    parameter integer BOOT_VERIFY_LINES=512
)(
    input wire clk,mmcm_locked,psdone,
    input wire [9:0] event_toggles,
    input wire [1:0] qualified,
    input wire heartbeat,
    input wire [4:0] view_index,
    output wire des_reset_n,mmcm_reset,
    output reg enable=0,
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
               FINAL_VERIFY=11, FINAL_DRAIN=12, TEST_DRAIN=13, FAST_VERIFY=14, STORE=15;
    reg [RESET_BIT:0] reset_timer=0;
    always @(posedge clk) if(!reset_timer[RESET_BIT]) reset_timer<=reset_timer+1'b1;
    assign des_reset_n=reset_timer[RESET_BIT];
    assign mmcm_reset=!des_reset_n || state==RESET;
    // Register the state decoder before the existing core-clock sync.
    always @(posedge clk) enable<=(state==SETTLE || state==TEST || state==FINAL_SETTLE || state==FINAL_VERIFY || state==FINAL_DRAIN ||
                   state==TEST_DRAIN || state==FAST_VERIFY || state==RUN);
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
    reg [4:0] early_run=0;
    // Cache is configuration-lifetime state: never clear it on loss of RX
    // clock or a receiver-only reset. Only a successful independent final
    // qualification updates it. All downstream frame admission stays intact.
    reg cache_valid=0;
    reg [4:0] cached_index=0;
    // A bitstream seed is only a candidate, NOT a qualified cache entry.
    // Preserve it across an interrupted initial attempt, retire it on a
    // failed verification/PS handshake, or after successful qualification.
    localparam [4:0] BOOT_INDEX=BOOT_PHASE_INDEX;
    reg seed_pending=(BOOT_PHASE_INDEX>=0 && BOOT_PHASE_INDEX<=20);
    reg seed_attempt=0;
    wire [31:0] fast_target_lines=seed_attempt?BOOT_VERIFY_LINES:FAST_LINES;
    reg warm_attempt=0,warm_sweep=0,retry_sweep=0;
    reg [1:0] fast_align=0;
    reg [FAST_TIMEOUT_BITS-1:0] fast_timer=0;
    // Separate saturated budget for a warm attempt: errors may restart the
    // consecutive streak, but cannot extend the attempt indefinitely.
    always @(posedge clk) begin
        if(state==FAST_VERIFY || (state==FINAL_DRAIN && warm_attempt)) begin
            if(!(&fast_timer)) fast_timer<=fast_timer+1'b1;
        end else fast_timer<=0;
    end
    wire [31:0] scan_target_lines=warm_sweep?WARM_SCAN_LINES:TARGET_LINES;
    wire point_timeout=warm_sweep?(&timer[WARM_POINT_TIMEOUT_BITS-1:0]):(&timer);
    // Keep a record of a synchronized lock drop across scanner restarts.
    // Initialized at configuration; not cleared by the scan reset branch.
    reg lock_loss_seen=0;
    reg [31:0] test_checked=0,test_y=0,test_c=0,test_bad=0,test_frame=0;
    wire test_valid=!test_ambiguous && test_checked==scan_target_lines;
    wire test_clean=test_valid && test_bad==0 && test_y==0 && test_c==0 && test_frame==0;
    // Default early threshold=5; require at least the fallback threshold.
    localparam integer EARLY_THRESHOLD=(EARLY_CLEAN_POINTS<MIN_CLEAN_POINTS)?
                                      MIN_CLEAN_POINTS:EARLY_CLEAN_POINTS;
    localparam [4:0] EARLY_CENTER_OFFSET=(EARLY_THRESHOLD-1)/2;
    wire [4:0] early_center=sample_index-EARLY_CENTER_OFFSET;
    reg [31:0] phase_lines[0:20],phase_y[0:20],phase_c[0:20],phase_bad[0:20],phase_frame[0:20];

    integer ii;
    initial for(ii=0;ii<21;ii=ii+1) begin
        phase_lines[ii]=0; phase_y[ii]=0; phase_c[ii]=0;
        phase_bad[ii]=0; phase_frame[ii]=0;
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
    wire [4:0] chosen_idx=center_idx;
    // Choice remains experimental: sample centers are 16 fine steps apart.
    // Three adjacent zero-error samples span 32 steps (~0.641 ns).
    reg [24:0] blink=0;
    reg [ACTIVITY_BITS-1:0] activity_timer=0;
    reg seen_check=0,recent_check=0,had_error=0,seen_heartbeat=0,recent_heartbeat=0;
    always @(posedge clk) begin
        blink<=blink+1'b1;
        psen<=0;
        if(!des_reset_n || (!l2 && state!=RESET && state!=WAIT_LOCK)) begin
            state<=RESET; timer<=0; pass_mask<=0; valid_mask<=0; phase_step<=0;
            sample_index<=0; final_move<=0; selected_index<=0; early_run<=0;
            warm_attempt<=0;warm_sweep<=0;retry_sweep<=0;fast_align<=0;seed_attempt<=0;
            if(des_reset_n && !l2 && state!=RESET && state!=WAIT_LOCK) lock_loss_seen<=1;
            lines_checked<=0; y_crc_errors<=0; c_crc_errors<=0;
            crc_bad_lines<=0; framing_errors<=0; had_error<=0;
            activity_timer<=0; seen_check<=0; recent_check<=0;
            seen_heartbeat<=0; recent_heartbeat<=0;
        end else if(warm_attempt && (state==FAST_VERIFY||state==FINAL_DRAIN) && (&fast_timer)) begin
            // Clock may return before valid SDI; allow a bounded warm window.
            // If no clean streak appears, retire an unconfirmed boot seed
            // and use the original cold sweep; a qualified cache keeps
            // the existing bounded short-sweep recovery.
            state<=RESET;timer<=0;retry_sweep<=1;warm_attempt<=0;had_error<=1;
            if(seed_attempt) seed_pending<=0;
            seed_attempt<=0;
        end else case(state)
            RESET: begin
                // Explicit RX-only restarts use the same physical reset as
                // loss of LOCKED. A reset returns the programmable phase to
                // its initial setting; the retained cache is NOT phase_step.
                phase_step<=0;pass_mask<=0;valid_mask<=0;
                sample_index<=0;selected_index<=0;early_run<=0;final_move<=0;
                warm_attempt<=0;warm_sweep<=0;fast_align<=0;seed_attempt<=0;
                lines_checked<=0;y_crc_errors<=0;c_crc_errors<=0;crc_bad_lines<=0;framing_errors<=0;
                activity_timer<=0;seen_check<=0;recent_check<=0;seen_heartbeat<=0;recent_heartbeat<=0;
                if(&timer[11:0]) begin timer<=0; state<=WAIT_LOCK; end
                else timer<=timer+1'b1;
            end
            WAIT_LOCK: if(l2) begin
                timer<=0;
                if(cache_valid&&!retry_sweep) begin
                    selected_index<=cached_index;
                    target_step<={cached_index,4'b0000};
                    final_move<=1;warm_attempt<=1;state<=MOVE;
                end else if(seed_pending&&!retry_sweep) begin
                    selected_index<=BOOT_INDEX;
                    target_step<={BOOT_INDEX,4'b0000};
                    final_move<=1;warm_attempt<=1;seed_attempt<=1;state<=MOVE;
                end else begin
                    warm_sweep<=cache_valid&&retry_sweep;
                    retry_sweep<=0;state<=SETTLE;
                end
            end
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
                if(events[0] && test_checked==scan_target_lines-1) begin
                    state<=TEST_DRAIN; timer<=0;
                end else if(point_timeout) begin state<=STORE;timer<=0;end
                else timer<=timer+1'b1;
            end
            TEST_DRAIN: begin
                // Let independently synchronized final error toggles settle.
                // 8 status clocks are tiny relative to an HD-SDI line.
                if(q2==2'b11) test_ambiguous<=1;
                if(events[1]) test_y<=test_y+1'b1;
                if(events[2]) test_c<=test_c+1'b1;
                if(events[3]) test_bad<=test_bad+1'b1;
                if(events[4]) test_frame<=test_frame+1'b1;
                if(&timer[2:0]) begin state<=STORE;timer<=0;end
                else timer<=timer+1'b1;
            end
            STORE: begin
                // Registered counters include the last event in the window.
                phase_lines[sample_index]<=test_checked;
                phase_y[sample_index]<=test_y;
                phase_c[sample_index]<=test_c;
                phase_bad[sample_index]<=test_bad;
                phase_frame[sample_index]<=test_frame;

                valid_mask[sample_index]<=test_valid;
                pass_mask[sample_index]<=test_clean;
                if(test_clean) early_run<=early_run+1'b1;
                else early_run<=0;
                // The current clean point is included in this run. Select
                // its center, not the latest point; return there and recheck.
                // This stops the sweep before it can visit unneeded phases.
                if(test_clean && early_run >= EARLY_THRESHOLD-1) begin
                    selected_index<=early_center;
                    target_step<={early_center,4'b0000};
                    final_move<=1; state<=MOVE; timer<=0;
                end else if(sample_index==20) begin
                    state<=SEARCH; search_idx<=0; search_count<=0;
                    runlen<=0; bestlen<=0; bestend<=0;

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
                    if(warm_attempt) begin
                        state<=RESET;timer<=0;retry_sweep<=1;warm_attempt<=0;had_error<=1;
                        if(seed_attempt) seed_pending<=0;
                        seed_attempt<=0;
                    end else begin state<=FAIL;had_error<=1;end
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
                    state<=CHOOSE;
                end else search_count<=search_count+1'b1;
            end
            CHOOSE: begin
                // Never arm capture using a single clean point or fallback
                // minimum-error phase. Keep pass_mask readable on FAIL.
                if(bestlen<MIN_CLEAN_POINTS) begin state<=FAIL;had_error<=1;end
                else begin
                    selected_index<=chosen_idx;
                    target_step<={chosen_idx,4'b0000};
                    final_move<=1; state<=MOVE;
                end
            end
            FINAL_SETTLE: begin
                if(&timer[SETTLE_BITS-1:0]) begin
                    state<=warm_attempt?FAST_VERIFY:FINAL_VERIFY;timer<=0;test_checked<=0;fast_align<=0;
                    activity_timer<=0; seen_check<=0; recent_check<=0;
                    seen_heartbeat<=0; recent_heartbeat<=0;
                end else timer<=timer+1'b1;
            end
            FAST_VERIFY: begin
                // Require a stable UNIQUE lane hypothesis and a fresh streak
                // of complete, clean CRC line events. An error/qualification
                // change resets the streak but not the bounded time budget.
                // Events are synchronized; the final drain catches a late
                // error toggle after the last checked line.
                if(!unique_align || q2!=fast_align || (|events[4:1])) begin
                    test_checked<=0;fast_align<=unique_align?q2:2'b00;
                end else if(events[0]) begin
                    test_checked<=test_checked+1'b1;
                    if(test_checked==fast_target_lines-1) begin state<=FINAL_DRAIN;timer<=0;end
                end
            end
            FINAL_VERIFY: begin
                // Require a fresh full clean measurement at the selected
                // phase. Do not grant the top's state==RUN permission yet.
                if(!unique_align || (|events[4:1]) || point_timeout) begin
                    state<=FAIL; had_error<=1;
                end else if(events[0]) begin
                    test_checked<=test_checked+1'b1;
                    if(test_checked==scan_target_lines-1) begin state<=FINAL_DRAIN;timer<=0;end
                    else timer<=timer+1'b1;
                end else timer<=timer+1'b1;
            end
            FINAL_DRAIN: begin
                if(!unique_align || (|events[4:1]) || (warm_attempt&&q2!=fast_align)) begin
                    if(warm_attempt) begin
                        // Late error on the final counted line: try a new
                        // streak at the cached phase within the SAME budget.
                        state<=FAST_VERIFY;timer<=0;test_checked<=0;fast_align<=0;
                    end else begin state<=FAIL;had_error<=1;end
                end else if(&timer[2:0]) begin
                    state<=RUN;timer<=0;activity_timer<=0;
                    seen_check<=0;recent_check<=0;seen_heartbeat<=0;recent_heartbeat<=0;
                    cache_valid<=1;cached_index<=selected_index;
                    seed_pending<=0;seed_attempt<=0;
                    if(warm_attempt) begin
                        // Only the current cached point was tested this time.
                        // Report that one bit; do not claim a new full eye.
                        valid_mask<=21'd1<<selected_index;
                        pass_mask<=21'd1<<selected_index;
                        phase_lines[selected_index]<=fast_target_lines;
                        phase_y[selected_index]<=0;phase_c[selected_index]<=0;
                        phase_bad[selected_index]<=0;phase_frame[selected_index]<=0;
                    end
                    warm_attempt<=0;warm_sweep<=0;retry_sweep<=0;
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
            FAIL: begin
                // An established receiver is never stuck in FAIL simply
                // because the input clock returned before valid SDI. Keep
                // trying the cached point / bounded sweep until it recovers.
                // Cold initial calibration retains V3 FAIL behavior.
                if(cache_valid&&warm_sweep) begin
                    state<=RESET;timer<=0;retry_sweep<=0;
                end
            end
            default: state<=RESET;
        endcase
    end
    assign status_flags={had_error|lock_loss_seen,state==RUN && unique_align,recent_check,recent_heartbeat};
    // Active-low LED: off=no lock; fast=scan/no checks; slow=fail/error; solid=clean.
    assign user_led=(!l2 || state==RESET || state==WAIT_LOCK)?1'b1:
                    (state==FAIL || (state==RUN && had_error))?blink[24]:
                    (state!=RUN || !unique_align || !recent_check || !recent_heartbeat)?blink[21]:1'b0;
endmodule
