// Sparse per-line event toggles cross to the free-running configuration-clock
// domain; wide counters never run at the 297 MHz recovered clock rate.
module status_monitor #(
    parameter integer RESET_BIT=23,
    parameter integer SETTLE_BIT=26,
    parameter integer WINDOW_BIT=23,
    parameter integer FAST_BIT=22,
    parameter integer SLOW_BIT=25
)(
    input wire clk,
    input wire [9:0] event_toggles,
    input wire [1:0] qualified,
    input wire clk_heartbeat,
    output wire des_reset_n,
    output wire user_led,
    output reg [31:0] lines_checked=0,
    output reg [31:0] y_crc_errors=0,c_crc_errors=0,
    output reg [31:0] crc_bad_lines=0,framing_errors=0,
    output wire [3:0] status_flags
);
    reg [RESET_BIT:0] reset_timer=0;
    reg [SETTLE_BIT:0] settle_timer=0;
    (* ASYNC_REG="TRUE" *) reg [10:0] e1=0,e2=0;
    (* ASYNC_REG="TRUE" *) reg [1:0] q1=0,q2=0;
    reg [10:0] prev=0;
    wire [10:0] changed=e2^prev;
    wire [4:0] events=changed[4:0]|changed[9:5];
    reg [WINDOW_BIT-1:0] window=0;
    reg seen_clock=0,seen_checked=0,rx_recent=0,checked_recent=0;
    reg [SLOW_BIT:0] blink=0;
    reg had_error=0;
    always @(posedge clk) begin
        e1<={clk_heartbeat,event_toggles}; e2<=e1; prev<=e2;
        q1<=qualified; q2<=q1;
        if(!reset_timer[RESET_BIT]) reset_timer<=reset_timer+1'b1;
        if(reset_timer[RESET_BIT] && !settle_timer[SETTLE_BIT]) settle_timer<=settle_timer+1'b1;
        blink<=blink+1'b1;
        if(!settle_timer[SETTLE_BIT]) begin
            window<=0; seen_clock<=0; seen_checked<=0; rx_recent<=0; checked_recent<=0;
        end else begin
            if(events[0] && !(&lines_checked)) lines_checked<=lines_checked+1'b1;
            if(events[1] && !(&y_crc_errors)) y_crc_errors<=y_crc_errors+1'b1;
            if(events[2] && !(&c_crc_errors)) c_crc_errors<=c_crc_errors+1'b1;
            if(events[3] && !(&crc_bad_lines)) crc_bad_lines<=crc_bad_lines+1'b1;
            if(events[4] && !(&framing_errors)) framing_errors<=framing_errors+1'b1;
            if(|events[4:1]) had_error<=1;
            window<=window+1'b1;
            if(&window) begin
                rx_recent<=seen_clock|changed[10];
                checked_recent<=seen_checked|events[0];
                seen_clock<=0; seen_checked<=0;
            end else begin
                seen_clock<=seen_clock|changed[10];
                seen_checked<=seen_checked|events[0];
            end
        end
    end
    assign des_reset_n=reset_timer[RESET_BIT];
    wire align_ok=(q2==2'b01 || q2==2'b10);
    assign status_flags={had_error,align_ok,checked_recent,rx_recent};
    // No errors is sticky only in the positive direction: once an error
    // is recorded, never show clean again until the FPGA is reprogrammed.
    assign user_led=!rx_recent?1'b1:
                    (had_error && (checked_recent || align_ok))?blink[SLOW_BIT]:
                    (!checked_recent || !align_ok)?blink[FAST_BIT]:
                    1'b0;
endmodule
