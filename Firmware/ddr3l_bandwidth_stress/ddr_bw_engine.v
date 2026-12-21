// Native MIG 7-series: x8 DDR3L, BL8, 4:1, 64-bit app data.
// STRICT ordering is required by this test. No external RX/TX clocks.
// FILL -> VERIFY -> repeated disjoint-half mixed sweeps. Every response is
// compared to the full burst address and the generation of its memory half.
module ddr_bw_engine #(
    parameter integer REGION_BURST_BITS = 26, // 512 MiB; 21=16 MiB
    parameter integer CHUNK_BITS = 7,         // 128 BL8 bursts = 1024 bytes
    parameter integer TIMEOUT_BITS = 26
)(
    input wire clk, reset, calibrated,
    input wire app_rdy, app_wdf_rdy,
    input wire [63:0] app_rd_data,
    input wire app_rd_data_valid, app_rd_data_end,
    output wire [28:0] app_addr,
    output wire [2:0] app_cmd,
    output wire app_en,
    output wire [63:0] app_wdf_data,
    output wire [7:0] app_wdf_mask,
    output wire app_wdf_wren, app_wdf_end,

    output reg [2:0] test_state = 0,
    output reg ram_pass = 0, ram_fail = 0,
    output reg [31:0] mixed_sweeps = 0,
    output reg [39:0] fill_cycles = 0, verify_cycles = 0,
    output reg [39:0] mixed_cycles = 0, worst_mixed_cycles = 0,
    output reg [26:0] written_bursts = 0, checked_bursts = 0,
    output reg [3:0] error_code = 0,
    output reg [28:0] bad_address = 0,
    output reg [63:0] bad_expected = 0, bad_actual = 0,
    output reg [26:0] region_bursts=0,
    output wire mixed_read_half,
    output wire [6:0] pending_reads
);
    localparam [2:0] WAIT_CAL=0, FILL=1, VERIFY=2, MIX=3, DRAIN=4, ERROR=5;
    localparam [26:0] TOTAL = 27'd1 << REGION_BURST_BITS;
    localparam [26:0] HALF = TOTAL >> 1;
    localparam [6:0] MAX_READS = 32;
    localparam [2:0] MAX_WDF_AHEAD = 2;
    reg [26:0] data_count=0, read_requests=0;
    reg [2:0] wdf_ahead=0;
    reg [6:0] read_ahead=0;
    reg [1:0] generations=0;
    reg read_half=0, mix_write=1;
    reg [39:0] phase_cycles=0;
    reg [TIMEOUT_BITS-1:0] timeout_count=0;

    wire fill_mode = test_state==FILL;
    wire verify_mode = test_state==VERIFY;
    wire mix_mode = test_state==MIX;
    wire drain_mode = test_state==DRAIN;
    wire active = fill_mode || verify_mode || mix_mode || drain_mode;
    wire [26:0] target = (mix_mode || drain_mode) ? HALF : TOTAL;
    wire [25:0] write_base = (mix_mode && !read_half) ? HALF[25:0] : 26'd0;
    wire [25:0] read_base = ((mix_mode || drain_mode) && read_half) ? HALF[25:0] : 26'd0;
    wire [25:0] write_index = write_base | written_bursts[25:0];
    wire [25:0] data_index = write_base | data_count[25:0];
    wire [25:0] req_index = read_base | read_requests[25:0];
    wire [25:0] return_index = read_base | checked_bursts[25:0];

    function [63:0] pattern;
        input [25:0] idx;
        input generation;
        reg [31:0] p;
        begin
            p = {6'b101001,idx} ^ 32'h39C5A670;
            pattern = {~p,p} ^ {64{generation}};
        end
    endfunction
    wire write_gen = mix_mode ? !generations[!read_half] : 1'b0;
    wire read_gen = (mix_mode || drain_mode) ? generations[read_half] : 1'b0;
    wire [63:0] expected_data = pattern(return_index,read_gen);

    wire write_mode = (fill_mode || (mix_mode && mix_write));
    wire read_mode = (verify_mode || (mix_mode && !mix_write));
    // At most two WDF beats can get ahead of their commands. Do not send
    // WDF for the next chunk before the current group has been accepted.
    wire wdf_same_group = !mix_mode ||
        (data_count[26:CHUNK_BITS] == written_bursts[26:CHUNK_BITS]);
    assign app_wdf_wren=calibrated && !reset && write_mode &&
        data_count<target && wdf_ahead<MAX_WDF_AHEAD && wdf_same_group;
    assign app_wdf_end=app_wdf_wren;
    assign app_wdf_data=pattern(data_index,write_gen);
    assign app_wdf_mask=8'b0;
    // A write command is never presented unless its WDF beat is already
    // accepted. Reads can be outstanding during later write groups.
    assign app_en=calibrated && !reset &&
        ((write_mode && written_bursts<target && wdf_ahead!=0) ||
         (read_mode && read_requests<target && read_ahead<MAX_READS));
    assign app_cmd=read_mode ? 3'b001 : 3'b000;
    assign app_addr=read_mode ? {req_index,3'b000} : {write_index,3'b000};
    wire data_fire=app_wdf_wren && app_wdf_rdy;
    wire write_fire=app_en && app_rdy && write_mode;
    wire read_fire=app_en && app_rdy && read_mode;
    wire response=app_rd_data_valid;
    wire response_expected=(verify_mode || mix_mode || drain_mode) && read_ahead!=0;
    wire response_good=response && response_expected && app_rd_data_end &&
        (app_rd_data==expected_data);
    wire progress=data_fire || write_fire || read_fire || response_good;
    wire response_fault=response && (!response_expected || !app_rd_data_end ||
                                     app_rd_data!=expected_data);
    wire timeout_fault=active && (&timeout_count) && !progress;
    wire [39:0] elapsed=phase_cycles+40'd1;
    assign mixed_read_half=read_half;
    assign pending_reads=read_ahead;

    always @(posedge clk) begin
        if(reset || !calibrated) begin
            test_state<=WAIT_CAL; ram_pass<=0; ram_fail<=0;
            mixed_sweeps<=0; fill_cycles<=0; verify_cycles<=0;
            mixed_cycles<=0; worst_mixed_cycles<=0; region_bursts<=0;
            written_bursts<=0; checked_bursts<=0;
            data_count<=0; read_requests<=0; wdf_ahead<=0; read_ahead<=0;
            generations<=0; read_half<=0; mix_write<=1;
            phase_cycles<=0; timeout_count<=0;
            error_code<=0; bad_address<=0; bad_expected<=0; bad_actual<=0;
        end else if(test_state!=ERROR) begin
            // No counter or tag moves until its transaction is accepted.
            if(active) phase_cycles<=elapsed;
            if(!active || progress) timeout_count<=0;
            else timeout_count<=timeout_count+1'b1;
            if(data_fire) data_count<=data_count+1'b1;
            if(write_fire) written_bursts<=written_bursts+1'b1;
            if(read_fire) read_requests<=read_requests+1'b1;
            if(response_good) checked_bursts<=checked_bursts+1'b1;
            case({data_fire,write_fire})
                2'b10: wdf_ahead<=wdf_ahead+1'b1;
                2'b01: wdf_ahead<=wdf_ahead-1'b1;
                default: ;
            endcase
            case({read_fire,response_good})
                2'b10: read_ahead<=read_ahead+1'b1;
                2'b01: read_ahead<=read_ahead-1'b1;
                default: ;
            endcase

            // First error is sticky until reset/reconfiguration.
            if(response_fault || timeout_fault) begin
                test_state<=ERROR; ram_fail<=1; ram_pass<=0;
                if(response_fault) begin
                    error_code<=!response_expected ? 4'd3 :
                                !app_rd_data_end ? 4'd2 : 4'd1;
                    bad_address<={return_index,3'b000};
                    bad_expected<=expected_data; bad_actual<=app_rd_data;
                end else begin
                    error_code<=4'd4;
                    bad_address<=(read_ahead!=0) ? {return_index,3'b000} : app_addr;
                    bad_expected<=0; bad_actual<=0;
                end
            end else case(test_state)
                WAIT_CAL: begin
                    test_state<=FILL; phase_cycles<=0;
                end
                FILL: if(write_fire && written_bursts==TOTAL-1'b1) begin
                    fill_cycles<=elapsed; phase_cycles<=0; test_state<=VERIFY;
                    region_bursts<=written_bursts+1'b1;
                    // At this point all WDF and write commands were accepted.
                    read_requests<=0; checked_bursts<=0;
                end
                VERIFY: if(response_good && checked_bursts==TOTAL-1'b1) begin
                    verify_cycles<=elapsed; phase_cycles<=0; test_state<=MIX;
                    written_bursts<=0; data_count<=0;
                    read_requests<=0; checked_bursts<=0;
                    mix_write<=1; read_half<=0;
                end
                MIX: begin
                    // Sequential write and read chunks, not one command per
                    // turnaround. Responses may overlap subsequent writes.
                    if(write_fire && (&written_bursts[CHUNK_BITS-1:0]))
                        mix_write<=0;
                    if(read_fire && (&read_requests[CHUNK_BITS-1:0])) begin
                        if(read_requests==HALF-1'b1)
                            test_state<=DRAIN;
                        else
                            mix_write<=1;
                    end
                end
                DRAIN: if(response_good && checked_bursts==HALF-1'b1) begin
                    mixed_cycles<=elapsed;
                    if(elapsed>worst_mixed_cycles) worst_mixed_cycles<=elapsed;
                    if(!(&mixed_sweeps)) mixed_sweeps<=mixed_sweeps+1'b1;
                    // By sweep 3 both halves have been rewritten and their
                    // rewritten contents checked at least once.
                    if(mixed_sweeps>=2) ram_pass<=1;
                    generations[!read_half]<=!generations[!read_half];
                    read_half<=!read_half; mix_write<=1;
                    phase_cycles<=0; test_state<=MIX;
                    written_bursts<=0; data_count<=0;
                    read_requests<=0; checked_bursts<=0;
                end
                default: begin test_state<=ERROR; ram_fail<=1; ram_pass<=0; error_code<=4'd5; end
            endcase
        end
    end
endmodule
