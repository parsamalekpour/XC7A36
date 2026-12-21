// Receiver-only status monitor. All status inputs are asynchronous, active as named.
module rx_status #(
    parameter integer RESET_BIT = 23,
    parameter integer SETTLE_BIT = 26,
    parameter integer SLOW_BIT = 25,
    parameter integer FAST_BIT = 23
)(
    input wire clk,
    input wire sfp_mod_abs,
    input wire sfp_los,
    input wire des_lock_n,
    output wire des_reset_n,
    output wire user_led
);
    reg [RESET_BIT:0] reset_timer = 0;
    reg [SETTLE_BIT:0] settle_timer = 0;
    reg [SLOW_BIT:0] blink_timer = 0;
    // All three status signals come from external hardware. Do not sample
    // them directly in synchronous state logic.
    (* ASYNC_REG = "TRUE" *) reg [1:0] mod_sync = 2'b11;
    (* ASYNC_REG = "TRUE" *) reg [1:0] los_sync = 2'b11;
    (* ASYNC_REG = "TRUE" *) reg [1:0] lock_sync = 2'b11;
    always @(posedge clk) begin
        mod_sync <= {mod_sync[0], sfp_mod_abs};
        los_sync <= {los_sync[0], sfp_los};
        lock_sync <= {lock_sync[0], des_lock_n};
        if (!reset_timer[RESET_BIT]) reset_timer <= reset_timer + 1'b1;
        if (reset_timer[RESET_BIT] && !settle_timer[SETTLE_BIT])
            settle_timer <= settle_timer + 1'b1;
        blink_timer <= blink_timer + 1'b1;
    end
    assign des_reset_n = reset_timer[RESET_BIT];
    // LED is active low. Priority: initialization, absent SFP, no light,
    // light with no CDR lock, light with CDR lock.
    assign user_led = !settle_timer[SETTLE_BIT] ? 1'b1 :
                      mod_sync[1]  ? blink_timer[FAST_BIT] :
                      los_sync[1]  ? 1'b1 :
                      lock_sync[1] ? blink_timer[SLOW_BIT] : 1'b0;
endmodule
