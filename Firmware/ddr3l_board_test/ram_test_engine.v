// MIG native interface: one x8 DDR3L rank, BL8, 4:1, 64-bit UI.
// Write an entire region before reading it to catch address aliasing.
// Every burst has address-derived content. Second sweep inverts it.
// Push WDF before its command, hold valid until accepted, one read pending.
module ram_test_engine #(
    parameter integer BURST_BITS=21 // 16 MiB default; 26 = entire 512 MiB
)(
    input wire clk,reset,calibrated,
    input wire app_rdy,app_wdf_rdy,
    input wire [63:0] app_rd_data,
    input wire app_rd_data_valid,app_rd_data_end,
    output wire [28:0] app_addr,
    output wire [2:0] app_cmd,
    output wire app_en,
    output wire [63:0] app_wdf_data,
    output wire [7:0] app_wdf_mask,
    output wire app_wdf_wren,app_wdf_end,
    output reg [2:0] state=0,
    output reg pass_done=0,fail=0,
    output reg [1:0] passes=0,
    output reg [26:0] written_bursts=0,checked_bursts=0,
    output reg [28:0] bad_address=0,
    output reg [63:0] bad_expected=0,bad_actual=0,
    output reg [1:0] error_code=0
);
    localparam WAIT_CAL=0,WRITE_DATA=1,WRITE_CMD=2,READ_CMD=3,
               READ_DATA=4,PASS=5,ERROR=6;
    reg [BURST_BITS-1:0] idx=0;
    wire [25:0] burst_index={{(26-BURST_BITS){1'b0}},idx};
    wire [31:0] pattern={6'b101001,burst_index}^32'h39C5A670;
    wire [63:0] data={~pattern,pattern}^{64{passes[0]}};
    reg [25:0] timeout_count=0; // 0.67s nominal UI rate, per stalled transaction.
    assign app_addr={burst_index,3'b000};
    assign app_cmd=state==READ_CMD?3'b001:3'b000;
    assign app_en=calibrated&&!reset&&(state==WRITE_CMD||state==READ_CMD);
    assign app_wdf_data=data;
    assign app_wdf_mask=8'b0;
    assign app_wdf_wren=calibrated&&!reset&&state==WRITE_DATA;
    assign app_wdf_end=app_wdf_wren;
    wire progress=(state==WRITE_DATA&&app_wdf_rdy)||(state==WRITE_CMD&&app_rdy)||
                  (state==READ_CMD&&app_rdy)||(state==READ_DATA&&app_rd_data_valid);
    always @(posedge clk) begin
        if(reset||!calibrated) begin
            state<=WAIT_CAL; idx<=0; passes<=0; pass_done<=0;fail<=0;
            written_bursts<=0; checked_bursts<=0; timeout_count<=0;
            bad_address<=0;bad_expected<=0;bad_actual<=0;error_code<=0;
        end else begin
            if(state==WAIT_CAL||state>=PASS||progress) timeout_count<=0;
            else timeout_count<=timeout_count+1'b1;
            if(state!=WAIT_CAL&&state<PASS&&(&timeout_count)&&!progress) begin
                state<=ERROR;fail<=1;error_code<=3;bad_address<=app_addr;
                bad_expected<=data;bad_actual<=app_rd_data;
            end else case(state)
                WAIT_CAL: state<=WRITE_DATA;
                WRITE_DATA: if(app_wdf_rdy) state<=WRITE_CMD;
                WRITE_CMD: if(app_rdy) begin
                    written_bursts<=written_bursts+1'b1;
                    if(&idx) begin idx<=0;state<=READ_CMD;end
                    else begin idx<=idx+1'b1;state<=WRITE_DATA;end
                end
                READ_CMD: if(app_rdy) begin
                    // Native read response normally has multi-cycle latency.
                    state<=READ_DATA;
                end
                READ_DATA: if(app_rd_data_valid) begin
                    if(!app_rd_data_end||app_rd_data!=data) begin
                        state<=ERROR;fail<=1;error_code<=!app_rd_data_end?2:1;
                        bad_address<=app_addr;bad_expected<=data;bad_actual<=app_rd_data;
                    end else begin
                        checked_bursts<=checked_bursts+1'b1;
                        if(&idx) begin
                            passes<=passes+1'b1;
                            if(passes==1) begin state<=PASS;pass_done<=1;end
                            else begin idx<=0;written_bursts<=0;checked_bursts<=0;
                                       state<=WRITE_DATA;end
                        end else begin idx<=idx+1'b1;state<=READ_CMD;end
                    end
                end
                PASS: ;
                ERROR: ;
                default: state<=WAIT_CAL;
            endcase
        end
    end
endmodule
