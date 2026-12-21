// Independent configuration-clock domain. Every heartbeat bit is synchronized
// separately and is treated only as an activity flag, not a coherent bus.
module status_monitor #(
    parameter integer RESET_BIT=23,
    parameter integer SETTLE_BIT=26,
    parameter integer WINDOW_BIT=22,
    parameter integer FAST_BIT=23,
    parameter integer SLOW_BIT=25
)(
    input wire clk,
    input wire [7:0] heartbeat,
    output wire des_reset_n,
    output wire user_led
);
    reg [RESET_BIT:0] reset_timer=0;
    reg [SETTLE_BIT:0] settle_timer=0;
    reg [SLOW_BIT:0] blink_timer=0;
    (* ASYNC_REG="TRUE" *) reg [7:0] h1=0,h2=0;
    reg [7:0] last=0, seen=0, recent=0;
    reg [WINDOW_BIT-1:0] window=0;
    wire [7:0] changed=h2^last;
    always @(posedge clk) begin
        h1<=heartbeat;
        h2<=h1;
        last<=h2;
        if(!reset_timer[RESET_BIT]) reset_timer<=reset_timer+1'b1;
        if(reset_timer[RESET_BIT] && !settle_timer[SETTLE_BIT])
            settle_timer<=settle_timer+1'b1;
        blink_timer<=blink_timer+1'b1;
        if(!settle_timer[SETTLE_BIT]) begin
            window<=0;
            seen<=0;
            recent<=0;
        end else begin
            window<=window+1'b1;
            if (&window) begin
                recent<=seen|changed;
                seen<=0;
            end else seen<=seen|changed;
        end
    end
    assign des_reset_n=reset_timer[RESET_BIT];
    // Off: no recovered clock edges.
    // Fast: recovered clock present, one or more data lanes not active.
    // Slow: all lanes active, but no repeated valid SAV and EAV.
    // On: all lanes active and both types of valid timing words detected.
    assign user_led = !recent[0]       ? 1'b1 :
                      !(&recent[5:1])  ? blink_timer[FAST_BIT] :
                      !(&recent[7:6])  ? blink_timer[SLOW_BIT] : 1'b0;
endmodule
