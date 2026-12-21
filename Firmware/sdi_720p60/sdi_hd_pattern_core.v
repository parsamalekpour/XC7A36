// 1280x720/60p HD-SDI bring-up raster (ST 296 / ST 292-1).
// 148.5 MHz word clock, 3300 10-bit words per line, 750 lines.
// C then Y; each word serialized least significant bit first.
// Continuous scrambling and NRZI. One ST 352 VPID packet per frame.
// The plain_word output is the current raster word; encoded is pipelined.
module sdi_hd_pattern_core (
    input wire clk, input wire reset,
    output reg [9:0] encoded = 0,
    output wire [9:0] plain_word,
    output reg [11:0] x = 0,
    output reg [9:0] line = 1
);
    localparam [11:0] ACTIVE = 12'd740;
    wire v = (line <= 10'd25 || line >= 10'd746);
    // F=0 for all lines of progressive 720p.
    wire [9:0] eav_xyz = {1'b1,1'b0,v,1'b1,(v^1'b1),1'b1,v,(v^1'b1),2'b00};
    wire [9:0] sav_xyz = {1'b1,1'b0,v,1'b0,v,1'b0,v,v,2'b00};
    wire [9:0] ln0 = {~line[6],line[6:0],2'b00};
    wire [9:0] ln1 = {4'b1000,1'b0,line[9:7],2'b00};

    // 8 equal 160-pixel monochrome bars; studio-range 10-bit values.
    reg [9:0] y;
    always @* begin
        if      (x < 12'd1060) y = 10'd64;
        else if (x < 12'd1380) y = 10'd189;
        else if (x < 12'd1700) y = 10'd314;
        else if (x < 12'd2020) y = 10'd439;
        else if (x < 12'd2340) y = 10'd565;
        else if (x < 12'd2660) y = 10'd690;
        else if (x < 12'd2980) y = 10'd815;
        else                  y = 10'd940;
    end

    // CRC(X) = X^18 + X^5 + X^4 + 1, reflected/LSB-first.
    function [17:0] crc_word;
        input [17:0] initial_crc;
        input [9:0] data;
        reg [17:0] c;
        integer b;
        begin
            c = initial_crc;
            for (b=0;b<10;b=b+1)
                c = (c >> 1) ^ ((c[0]^data[b]) ? 18'h23000 : 18'h0);
            crc_word = c;
        end
    endfunction

    // At reset seed with the CRC of 1280 black samples from imaginary
    // preceding blank line 750; subsequent CRCs are calculated live.
    reg [17:0] crc_c = 18'h0E2B1;
    reg [17:0] crc_y = 18'h09056;
    wire [17:0] crc_selected = x[0] ? crc_y : crc_c;
    reg [9:0] base_word;
    always @* begin
        base_word = x[0] ? 10'd64 : 10'd512;
        case (x)
            0,1,732,733: base_word = 10'h3ff;
            2,3,4,5,734,735,736,737: base_word = 10'h000;
            6,7: base_word = eav_xyz;
            8,9: base_word = ln0;
            10,11: base_word = ln1;
            738,739: base_word = sav_xyz;
            default: if (x >= ACTIVE && !v && x[0]) base_word = y;
        endcase
    end

    // 720p60 VPID 84 4B 00 01, DID/SDID=41/01, DC=04,
    // carried on Y channel of line 10 immediately after YCR1.
    // 10-bit ANC parity and modulo-512 checksum precomputed.
    reg [9:0] word_now;
    always @* begin
        word_now = base_word;
        case (x)
            12,13: word_now = {~crc_selected[8],crc_selected[8:0]};
            14,15: word_now = {~crc_selected[17],crc_selected[17:9]};
            default: if (line == 10'd10) begin
                case (x)
                    17: word_now = 10'h000;
                    19,21: word_now = 10'h3ff;
                    23: word_now = 10'h241;
                    25: word_now = 10'h101;
                    27: word_now = 10'h104;
                    29: word_now = 10'h284;
                    31: word_now = 10'h24b;
                    33: word_now = 10'h200;
                    35: word_now = 10'h101;
                    37: word_now = 10'h216;
                    default: word_now = base_word;
                endcase
            end
        endcase
    end
    assign plain_word = word_now;

    always @(posedge clk) begin
        if (reset) begin
            x <= 0; line <= 1;
            crc_c <= 18'h0E2B1; crc_y <= 18'h09056;
        end else begin
            if (x == 12'd3299) begin
                x <= 0;
                line <= (line == 10'd750) ? 10'd1 : line + 1'b1;
            end else x <= x + 1'b1;

            // Each CRC spans the nominal active interval, then EAV and
            // LN0/LN1 at the start of the following numbered line.
            // Horizontal blanking, SAV, ANC and CRC fields are excluded.
            if (x >= ACTIVE || x < 12'd12) begin
                if (x[0])
                    crc_y <= crc_word(x == ACTIVE+1'b1 ? 18'd0 : crc_y,base_word);
                else
                    crc_c <= crc_word(x == ACTIVE ? 18'd0 : crc_c,base_word);
            end
        end
    end

    // Pipeline plain raster/CRC mux ahead of the scrambler for HD timing.
    reg [9:0] raw_pipe = 0;
    always @(posedge clk)
        if (reset) raw_pipe <= 0;
        else raw_pipe <= word_now;

    // Unchanged recurrence from the successful SD project (5,9 delays).
    reg [8:0] history = 0;
    reg nrzi = 0;
    reg [8:0] hist_next;
    reg z, s;
    reg [9:0] next_encoded;
    integer k;
    always @* begin
        hist_next = history;
        z = nrzi;
        for (k=0;k<10;k=k+1) begin
            s = raw_pipe[k] ^ hist_next[4] ^ hist_next[8];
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
