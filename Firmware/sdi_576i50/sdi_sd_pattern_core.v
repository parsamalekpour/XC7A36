// 625-line, 50-field SD-SDI bring-up raster (BT.656 timing).
// 27 MHz words, 10 bits/word, Cb Y Cr Y, LSB first on serial wire.
// EAV at x=0, SAV at x=284, active data x=288..1727.
// Optional EDH and other ANC packets not implemented.
module sdi_sd_pattern_core (
    input wire clk, input wire reset,
    output reg [9:0] encoded = 0,
    output wire [9:0] plain_word,
    output reg [10:0] x = 0,
    output reg [9:0] line = 1
);
    wire f = (line >= 313);
    wire v = (line <= 22 || (line >= 311 && line <= 335) || line >= 624);
    wire h = (x < 4); // Used only in EAV/SAV XYZ words.
    wire [9:0] xyz = {1'b1,f,v,h,(v^h),(f^h),(f^v),(f^v^h),2'b00};
    reg [9:0] y, word_now;
    // Eight 90-pixel bars. Each pixel consumes two 10-bit words.
    always @* begin
        if      (x < 468)  y = 10'd64;
        else if (x < 648)  y = 10'd189;
        else if (x < 828)  y = 10'd314;
        else if (x < 1008) y = 10'd439;
        else if (x < 1188) y = 10'd565;
        else if (x < 1368) y = 10'd690;
        else if (x < 1548) y = 10'd815;
        else              y = 10'd940;
    end
    always @* begin
        word_now = x[0] ? 10'd64 : 10'd512;
        case (x)
            0,284: word_now = 10'h3ff;
            1,2,285,286: word_now = 10'h000;
            3,287: word_now = xyz;
            default: if (x >= 288 && !v && x[0]) word_now = y;
        endcase
    end
    assign plain_word = word_now;
    always @(posedge clk) begin
        if (reset) begin x <= 0; line <= 1; end
        else if (x == 1727) begin
            x <= 0;
            line <= (line == 625) ? 10'd1 : line + 1'b1;
        end else x <= x + 1'b1;
    end
    // Continuous self-synchronizing SDI scrambler and NRZI encoder.
    // G1(x)=x^9+x^4+1, in this shift direction use delays 5 and 9.
    reg [8:0] history = 0;
    reg nrzi = 0;
    reg [8:0] hist_next;
    reg z, s;
    reg [9:0] next_encoded;
    integer k;
    always @* begin
        hist_next = history; z = nrzi;
        for (k=0;k<10;k=k+1) begin
            s = word_now[k] ^ hist_next[4] ^ hist_next[8];
            hist_next = {hist_next[7:0],s};
            z = z ^ s;
            next_encoded[k] = z;
        end
    end
    always @(posedge clk) begin
        if (reset) begin history <= 0; nrzi <= 0; encoded <= 0; end
        else begin history <= hist_next; nrzi <= z; encoded <= next_encoded; end
    end
endmodule
