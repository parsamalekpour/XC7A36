// MIG native x8/BL8/4:1. One packed 2,304,000-byte active frame at address 0.
// Fill the frame, read/verify it, then read continuously in raster order.
// 5 x 64-bit responses form a 320-bit group (32 consecutive SDI words).
// V2 timing correction: raw response capture and registered compare are
// separate stages, before the group assembler / FIFO write / counters.
// Data forwarded to FIFO is actual captured app_rd_data, never expected.
// Live extension: one complete frame per bank; drain every read and the
// checker/group pipeline before changing bank. Thus queued FIFO data is
// always concatenated whole frames; TX raster and async FIFO are unchanged.
module ddr_live_player #(parameter [18:0] FRAME_BURSTS=19'd288000)(
    input wire clk, reset,
    input wire app_rdy,app_wdf_rdy,
    input wire [63:0] app_rd_data,
    input wire app_rd_data_valid,app_rd_data_end,
    output wire [28:0] app_addr,
    output wire [2:0] app_cmd,
    output wire app_en,
    output wire [63:0] app_wdf_data,
    output wire [7:0] app_wdf_mask,
    output wire app_wdf_wren,app_wdf_end,
    input wire fifo_enable,fifo_prog_full,fifo_full,
    output wire fifo_wr_en,
    output wire [319:0] fifo_din,
    output reg [2:0] mem_state=0,
    output reg memory_verified=0, memory_fail=0,
    output reg [18:0] frame_written=0, init_checked=0,
    output reg [31:0] ram_read_frames=0,
    output reg [47:0] play_bursts=0,
    output reg [3:0] mem_error_code=0,
    output reg [28:0] bad_address=0,
    output reg [63:0] bad_expected=0,bad_actual=0,
    output wire [6:0] pending_reads,
    input wire next_valid,input wire [1:0] next_bank,
    output wire take_pending,
    output reg [1:0] play_bank=0,
    output reg [31:0] live_switches=0,live_read_frames=0,repeat_frames=0
);
    localparam [2:0] WAIT_READY=0,FILL=1,VERIFY=2,STREAM=3,ERROR=4;
    reg [18:0] data_index=0,req_index=0,resp_index=0;
    reg [2:0] wdf_ahead=0;
    reg [6:0] rd_ahead=0;
    reg read_hold=0;
    reg [9:0] wrow=0,rrow=0;
    reg [6:0] wcol=0,rcol=0;
    reg [2:0] wbeat=0,rbeat=0;
    reg [255:0] group_partial=0;
    reg [25:0] watchdog=0;
    wire fill_mode=(mem_state==FILL);
    wire verify_mode=(mem_state==VERIFY);
    wire stream_mode=(mem_state==STREAM);
    wire read_mode=verify_mode||stream_mode;
    wire [63:0] expected;
    ddr_color_pattern u_write(.row(wrow),.col(wcol),.beat(wbeat),.data(app_wdf_data));
    ddr_color_pattern u_compare(.row(rrow),.col(rcol),.beat(rbeat),.data(expected));
    // WDF must be accepted before its write command; at most 2 ahead.
    assign app_wdf_wren=!reset&&fill_mode&&data_index<FRAME_BURSTS&&wdf_ahead<2;
    assign app_wdf_end=app_wdf_wren;
    assign app_wdf_mask=8'd0;
    wire can_read=rd_ahead<32 && (verify_mode ? (req_index<FRAME_BURSTS) :
                                (stream_mode && req_index<FRAME_BURSTS && fifo_enable && !fifo_prog_full));
    // A stalled native command must remain presented even when FIFO watermark
    // rises. 64 groups of reserve exceed all 32 pending beats + one held command.
    assign app_en=!reset&&((fill_mode&&frame_written<FRAME_BURSTS&&wdf_ahead!=0)||
                          (read_mode&&(can_read||read_hold)));
    assign app_cmd=read_mode?3'b001:3'b000;
    // Bank stride 4 MiB. Bank zero is always the startup pattern.
    assign app_addr=read_mode?{5'd0,play_bank,req_index,3'b000}:{7'd0,frame_written,3'b000};
    wire data_fire=app_wdf_wren&&app_wdf_rdy;
    wire write_fire=fill_mode&&app_en&&app_rdy;
    wire read_fire=read_mode&&app_en&&app_rdy;
    wire response=app_rd_data_valid;
    wire response_expected=read_mode&&rd_ahead!=0;
    wire native_response=response&&response_expected;

    // STAGE 1: sample data, computed expectation and metadata together.
    // The response coordinate advances on the NATIVE response, not the
    // delayed comparison. This preserves back-to-back responses at 100MHz.
    reg p1_valid=0,p1_expected_response=0,p1_end=0,p1_stream=0,p1_last=0,p1_check_pattern=0;
    reg [2:0] p1_beat=0;
    (* KEEP="TRUE" *) reg [63:0] p1_expected=0,p1_actual=0;
    reg [28:0] p1_addr=0;
    // STAGE 2: register the comparison result. Avoid the V1 critical path
    // through color generation, 64-bit comparison, address counters,
    // group-partial enable and XPM BRAM write enable in a single cycle.
    reg p2_valid=0,p2_stream=0,p2_last=0;
    reg [2:0] p2_beat=0;
    (* KEEP="TRUE" *) reg [3:0] p2_error=0;
    reg [63:0] p2_expected=0,p2_actual=0;
    reg [28:0] p2_addr=0;
    always @(posedge clk) begin
        if(reset||mem_state==ERROR) begin
            p1_valid<=0;p2_valid<=0;
        end else begin
            p1_valid<=response;
            if(response) begin
                p1_expected_response<=response_expected;p1_end<=app_rd_data_end;
                p1_stream<=stream_mode;p1_last<=(resp_index==FRAME_BURSTS-1'b1);
                p1_beat<=rbeat;p1_addr<={5'd0,play_bank,resp_index,3'b000};
                p1_check_pattern<=!stream_mode||play_bank==0;
                p1_actual<=app_rd_data;p1_expected<=expected;
            end
            p2_valid<=p1_valid;
            if(p1_valid) begin
                p2_stream<=p1_stream;p2_last<=p1_last;p2_beat<=p1_beat;
                p2_addr<=p1_addr;p2_expected<=p1_expected;p2_actual<=p1_actual;
                p2_error<=!p1_expected_response?4'd3:!p1_end?4'd2:
                          (p1_check_pattern&&p1_actual!=p1_expected)?4'd1:4'd0;
            end
        end
    end

    // COMMIT: only the registered comparison result can enable the
    // partial-group registers and async FIFO. Metadata stays with data.
    wire commit_good=p2_valid&&(p2_error==0)&&read_mode&&
                     (p2_stream==stream_mode);
    wire group_done=stream_mode&&commit_good&&p2_beat==4;
    wire fifo_blocked=group_done&&(!fifo_enable||fifo_full);
    assign fifo_wr_en=!reset&&group_done&&fifo_enable&&!fifo_full;
    assign fifo_din={p2_actual,group_partial};
    // Credits count actual MIG requests not yet returned, separately
    // from the two-stage checker. FIFO reserve covers 32 outstanding
    // native beats + 2 checker beats + one held command (<=7 groups,
    // plus any partial group); 64 groups remain reserved as before.
    assign pending_reads=rd_ahead;
    wire progress=data_fire||write_fire||read_fire||native_response;
    wire waiting=fill_mode||verify_mode||(stream_mode&&(rd_ahead!=0||read_hold||
                                      (fifo_enable&&!fifo_prog_full)));
    wire error_response=p2_valid&&((p2_error!=0)||!read_mode||
                                  (p2_stream!=stream_mode));
    wire stalled=waiting&&(&watchdog)&&!progress;
    // req_index reaches the sentinel N rather than wrapping at the last
    // request. rd_ahead includes the arbiter slot and all unreturned reads.
    // Wait until both checker stages are empty AND all N native responses
    // have returned. The old bank is then safe to write even if its final
    // groups are still queued in the TX FIFO (they no longer use DDR).
    wire boundary=stream_mode&&req_index==FRAME_BURSTS&&resp_index==FRAME_BURSTS&&
                  rd_ahead==0&&!read_hold&&!p1_valid&&!p2_valid&&!response&&!stalled;
    assign take_pending=!reset&&boundary&&next_valid&&next_bank!=0&&next_bank!=play_bank;
    always @(posedge clk) begin
        if(reset) begin
            mem_state<=WAIT_READY;memory_verified<=0;memory_fail<=0;
            frame_written<=0;init_checked<=0;ram_read_frames<=0;play_bursts<=0;
            mem_error_code<=0;bad_address<=0;bad_expected<=0;bad_actual<=0;
            data_index<=0;req_index<=0;resp_index<=0;wdf_ahead<=0;rd_ahead<=0;
            read_hold<=0;wrow<=0;rrow<=0;wcol<=0;rcol<=0;wbeat<=0;rbeat<=0;
            group_partial<=0;watchdog<=0;play_bank<=0;
            live_switches<=0;live_read_frames<=0;repeat_frames<=0;
        end else if(mem_state!=ERROR) begin
            read_hold<=read_mode&&app_en&&!app_rdy;
            if(!waiting||progress) watchdog<=0;else watchdog<=watchdog+1'b1;
            case({data_fire,write_fire})
                2'b10:wdf_ahead<=wdf_ahead+1'b1;
                2'b01:wdf_ahead<=wdf_ahead-1'b1;
                default:;
            endcase
            case({read_fire,native_response})
                2'b10:rd_ahead<=rd_ahead+1'b1;
                2'b01:rd_ahead<=rd_ahead-1'b1;
                default:;
            endcase
            if(data_fire) begin
                data_index<=data_index+1'b1;
                if(wbeat==4) begin
                    wbeat<=0;
                    if(wcol==79) begin wcol<=0;wrow<=(wrow==719)?0:wrow+1'b1;end
                    else wcol<=wcol+1'b1;
                end else wbeat<=wbeat+1'b1;
            end
            if(write_fire) frame_written<=frame_written+1'b1;
            if(read_fire) req_index<=req_index+1'b1;
            if(native_response) begin
                resp_index<=resp_index+1'b1;
                if(rbeat==4) begin
                    rbeat<=0;
                    if(rcol==79) begin rcol<=0;rrow<=(rrow==719)?0:rrow+1'b1;end
                    else rcol<=rcol+1'b1;
                end else rbeat<=rbeat+1'b1;
            end
            if(commit_good) begin
                if(!p2_stream) init_checked<=init_checked+1'b1;
                if(p2_stream) begin
                    if(!(&play_bursts)) play_bursts<=play_bursts+1'b1;
                    case(p2_beat)
                      0:group_partial[63:0]<=p2_actual;
                      1:group_partial[127:64]<=p2_actual;
                      2:group_partial[191:128]<=p2_actual;
                      3:group_partial[255:192]<=p2_actual;
                      default:;
                    endcase
                    if(p2_last) begin
                        if(!(&ram_read_frames)) ram_read_frames<=ram_read_frames+1'b1;
                        if(play_bank!=0&&!(&live_read_frames)) live_read_frames<=live_read_frames+1'b1;
                    end
                end
            end
            if(error_response||fifo_blocked||stalled) begin
                mem_state<=ERROR;memory_fail<=1;memory_verified<=0;
                mem_error_code<=error_response?(p2_error!=0?p2_error:4'd3):
                                (fifo_blocked?4'd5:4'd4);
                bad_address<=(error_response||fifo_blocked)?p2_addr:app_addr;
                bad_expected<=(error_response||fifo_blocked)?p2_expected:64'd0;
                bad_actual<=(error_response||fifo_blocked)?p2_actual:64'd0;
            end else case(mem_state)
                WAIT_READY: if(fifo_enable) mem_state<=FILL;
                FILL: if(write_fire&&frame_written==FRAME_BURSTS-1'b1) begin
                    mem_state<=VERIFY;req_index<=0;resp_index<=0;
                end
                VERIFY: if(commit_good&&p2_last&&!p2_stream) begin
                    mem_state<=STREAM;memory_verified<=1;req_index<=0;resp_index<=0;
                    rrow<=0;rcol<=0;rbeat<=0;group_partial<=0;
                end
                STREAM: if(boundary) begin
                    req_index<=0;resp_index<=0;rrow<=0;rcol<=0;rbeat<=0;group_partial<=0;
                    if(take_pending) begin
                        play_bank<=next_bank;
                        if(!(&live_switches)) live_switches<=live_switches+1'b1;
                    end else if(play_bank!=0&&!(&repeat_frames)) repeat_frames<=repeat_frames+1'b1;
                end
                default:begin mem_state<=ERROR;memory_fail<=1;memory_verified<=0;mem_error_code<=4'd6;end
            endcase
        end
    end
endmodule
