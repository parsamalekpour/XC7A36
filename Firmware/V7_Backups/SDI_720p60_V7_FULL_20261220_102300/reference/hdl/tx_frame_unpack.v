// 148.5MHz TX word domain. Load next 320-bit group into local registers
// during blanking or on the last word of the previous group, not in the
// SDI CRC combinational path. Never skip or repeat a word within a group.
// Any starvation/memory interruption after starting latches a fault and
// switches active samples to black. The raster, CRC and TX clock continue.
module tx_frame_unpack(
    input wire clk,reset,
    input wire [11:0] x,
    input wire [9:0] line,
    input wire active_req,
    input wire mem_verified,mem_failed,
    input wire fifo_empty,fifo_busy,
    input wire [9:0] fifo_level,
    input wire [319:0] fifo_dout,
    output wire fifo_rd_en,
    output wire [9:0] active_word,
    output wire active_valid,
    output reg playing=0,
    output reg [2:0] tx_fault_code=0,
    output reg [31:0] tx_frames=0,played_frames=0,tx_underruns=0,
    output reg [47:0] played_words=0,
    output reg [9:0] min_fifo_level=10'd1023
);
    reg [319:0] group_shift=0;
    reg have_group=0;
    reg [4:0] word_index=0;
    wire healthy=playing&&tx_fault_code==0&&!mem_failed&&mem_verified&&!fifo_busy&&!reset;
    wire last_word=active_req&&have_group&&word_index==31;
    // Do not pop a late group on a missed active-word deadline.
    assign fifo_rd_en=healthy&&!fifo_empty&&((!have_group&&!active_req)||last_word);
    assign active_valid=healthy&&have_group&&active_req;
    assign active_word=group_shift[9:0];
    wire frame_end=x==3299&&line==750;
    always @(posedge clk) begin
        if(reset) begin
            group_shift<=0;have_group<=0;word_index<=0;playing<=0;
            tx_fault_code<=0;tx_frames<=0;played_frames<=0;tx_underruns<=0;
            played_words<=0;min_fifo_level<=10'd1023;
        end else begin
            if(frame_end&&!(&tx_frames)) tx_frames<=tx_frames+1'b1;
            // Color playback begins only at an entire frame boundary with
            // >=128 complete groups (2048 pixels) buffered. Startup is black.
            if(!playing&&tx_fault_code==0&&x==0&&line==1&&
                    mem_verified&&!mem_failed&&!fifo_busy&&fifo_level>=128&& !fifo_empty)
                playing<=1;
            if(playing) begin
                if(fifo_level<min_fifo_level) min_fifo_level<=fifo_level;
                if(mem_failed||!mem_verified||fifo_busy) begin
                    tx_fault_code<=3'd2;playing<=0;have_group<=0;
                end else if(active_req&&!have_group) begin
                    tx_fault_code<=3'd1;playing<=0;have_group<=0;
                    if(!(&tx_underruns)) tx_underruns<=tx_underruns+1'b1;
                end else begin
                    if(active_valid) begin
                        if(!(&played_words)) played_words<=played_words+1'b1;
                        if(last_word) begin have_group<=0;word_index<=0;end
                        else begin group_shift<={10'd0,group_shift[319:10]};word_index<=word_index+1'b1;end
                    end
                    if(fifo_rd_en) begin group_shift<=fifo_dout;have_group<=1;word_index<=0;end
                    if(frame_end&&!(&played_frames)) played_frames<=played_frames+1'b1;
                end
            end
        end
    end
endmodule
