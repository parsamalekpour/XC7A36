`timescale 1ns/1ps
// Full SDI raster & FIFO consumer model with synthetic sequential group IDs.
// No Xilinx primitives needed. Asserts data order, active-word count and
// black fallback on a deliberate missing group.
module tb_tx_frame_unpack;
    localparam WORDS=1843200, GROUPS=57600;
    reg clk=0;always #3.367 clk=~clk;
    reg reset=1,empty=0;
    wire [11:0] x;wire [9:0] line,wordout,active_word,encoded;
    wire active_req,active_valid,rd,playing;
    wire [2:0] err;
    wire [31:0] frames,played,underruns;
    wire [47:0] words;
    wire [9:0] minlevel;
    integer group_id=0,consumed=0,k;
    reg [319:0] fifo_dout;
    function [9:0] sample;
        input integer n;
        begin sample=10'd64+(n%800);end
    endfunction
    always @* begin
        for(k=0;k<32;k=k+1) fifo_dout[k*10 +: 10]=sample(group_id*32+k);
    end
    tx_frame_unpack dut(.clk(clk),.reset(reset),.x(x),.line(line),.active_req(active_req),
        .mem_verified(1'b1),.mem_failed(1'b0),.fifo_empty(empty),.fifo_busy(1'b0),
        .fifo_level(10'd448),.fifo_dout(fifo_dout),.fifo_rd_en(rd),
        .active_word(active_word),.active_valid(active_valid),.playing(playing),
        .tx_fault_code(err),.tx_frames(frames),.played_frames(played),.tx_underruns(underruns),
        .played_words(words),.min_fifo_level(minlevel));
    sdi_hd_ddr_core raster(.clk(clk),.reset(reset),.active_word(active_word),
        .active_valid(active_valid),.active_req(active_req),.encoded(encoded),
        .plain_word(wordout),.x(x),.line(line));
    always @(posedge clk) begin
        if(!reset) begin
            if(rd)group_id<=(group_id==GROUPS-1)?0:group_id+1;
            if(active_valid) begin
                if(wordout!==sample(consumed%WORDS)) $fatal(1,"Bad sample at %d line=%d x=%d",consumed,line,x);
                consumed<=consumed+1;
            end else if(active_req) begin
                if(wordout!==(x[0]?10'd64:10'd512)) $fatal(1,"Not black on missing active data");
            end
        end
    end
    initial begin
        repeat(6) @(negedge clk);reset=0;
        wait(played==2);@(negedge clk);
        if(words!=2*WORDS||consumed!=2*WORDS||err!=0||underruns!=0) $fatal(1,"Unexpected playback counts");
        $display("PASS: two complete output frames in exact active-word order");
        // Force FIFO empty during active video; already prefetched group
        // is allowed to finish, then missing group must latch underrun.
        wait(line==30&&x==1000);@(negedge clk);empty=1;
        wait(err!=0);@(negedge clk);
        if(err!=1||underruns!=1||playing) $fatal(1,"Underrun not latched");
        repeat(500) @(negedge clk);
        if(playing||active_valid||rd) $fatal(1,"Playback incorrectly restarted");
        $display("PASS: black fallback and no misaligned restart");
        $finish;
    end
    initial begin #100000000;$fatal(1,"Simulation timeout");end
endmodule
