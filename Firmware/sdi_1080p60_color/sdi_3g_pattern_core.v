// 1920x1080p60, 10-bit YCbCr 4:2:2, 3G-SDI Level A.
// Pixel-pair clock = 148.5 MHz. Packed pair: {Y[9:0], C[9:0]}.
// Transmit bit 0 first; one pair per cycle, continuous serial coding.
module sdi_3g_pattern_core (
    input wire clk, input wire reset,
    output wire [19:0] plain_pair,
    output wire [19:0] encoded_pair,
    output reg [11:0] x = 0,
    output reg [10:0] line = 1
);
    localparam [11:0] ACTIVE = 12'd280;
    wire v = (line <= 11'd41 || line >= 11'd1122);
    // F=0 for progressive transport; H=1 EAV, H=0 SAV.
    wire [9:0] eav_xyz = {1'b1,1'b0,v,1'b1,~v,1'b1,v,~v,2'b00};
    wire [9:0] sav_xyz = {1'b1,1'b0,v,1'b0,v,1'b0,v,v,2'b00};
    wire [9:0] ln0 = {~line[6],line[6:0],2'b00};
    wire [9:0] ln1 = {4'b1000,line[10:7],2'b00};

    // Eight 240-pixel, 100%-amplitude BT.709 RGB color bars.
    // 10-bit narrow range: Y=64..940, Cb/Cr=64..960; neutral=512.
    // The constants are quantized from BT.709 R'G'B' conversion.
    // x=280 is the first active pixel and is even; Cb is transmitted
    // with even pixels and Cr with odd pixels. All bar edges are even.
    reg [9:0] y, cb, cr;
    always @* begin
        if      (x < 12'd520)  {y,cb,cr} = {10'd940,10'd512,10'd512}; // WHITE
        else if (x < 12'd760)  {y,cb,cr} = {10'd877,10'd64, 10'd553}; // YELLOW
        else if (x < 12'd1000) {y,cb,cr} = {10'd754,10'd615,10'd64 }; // CYAN
        else if (x < 12'd1240) {y,cb,cr} = {10'd691,10'd167,10'd105}; // GREEN
        else if (x < 12'd1480) {y,cb,cr} = {10'd313,10'd857,10'd919}; // MAGENTA
        else if (x < 12'd1720) {y,cb,cr} = {10'd250,10'd409,10'd960}; // RED
        else if (x < 12'd1960) {y,cb,cr} = {10'd127,10'd960,10'd471}; // BLUE
        else                   {y,cb,cr} = {10'd64, 10'd512,10'd512}; // BLACK
    end

    // CRC per virtual channel: x^18+x^5+x^4+1, LSB-first.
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
    // Seed for the preceding blank active interval (1920 black pixels).
    reg [17:0] crc_c = 18'h2a7f6;
    reg [17:0] crc_y = 18'h37cfe;
    reg [9:0] base_c, base_y;
    always @* begin
        base_c = 10'd512;
        base_y = 10'd64;
        case (x)
            0,276: begin base_c=10'h3ff; base_y=10'h3ff; end
            1,2,277,278: begin base_c=0; base_y=0; end
            3: begin base_c=eav_xyz; base_y=eav_xyz; end
            4: begin base_c=ln0; base_y=ln0; end
            5: begin base_c=ln1; base_y=ln1; end
            279: begin base_c=sav_xyz; base_y=sav_xyz; end
            default: if(x>=ACTIVE && !v) begin
                base_y=y;
                base_c=x[0] ? cr : cb;
            end
        endcase
    end

    // ST 352 / ST 425-1 Level A VPID: 89 CB 80 01
    // Progressive transport/picture, 60 Hz, 16:9, 1920 samples,
    // BT.709 SDR, 10-bit narrow range 4:2:2. DID=41 SDID=01 DC=04.
    // Send identical ANC packets in both virtual streams, line 10.
    reg [9:0] anc_word;
    always @* begin
        case(x)
            8:     anc_word=10'h000;
            9,10:  anc_word=10'h3ff;
            11:    anc_word=10'h241;
            12:    anc_word=10'h101;
            13:    anc_word=10'h104;
            14:    anc_word=10'h189;
            15:    anc_word=10'h1cb;
            16:    anc_word=10'h180;
            17:    anc_word=10'h101;
            18:    anc_word=10'h21b;
            default: anc_word=10'h200;
        endcase
    end
    reg [9:0] out_c, out_y;
    always @* begin
        out_c=base_c; out_y=base_y;
        case(x)
            6: begin
                out_c={~crc_c[8],crc_c[8:0]};
                out_y={~crc_y[8],crc_y[8:0]};
            end
            7: begin
                out_c={~crc_c[17],crc_c[17:9]};
                out_y={~crc_y[17],crc_y[17:9]};
            end
            default: if(line==11'd10 && x>=12'd8 && x<=12'd18) begin
                out_c=anc_word; out_y=anc_word;
            end
        endcase
    end
    assign plain_pair={out_y,out_c};

    always @(posedge clk) begin
        if(reset) begin
            x<=0; line<=1;
            crc_c<=18'h2a7f6; crc_y<=18'h37cfe;
        end else begin
            if(x==12'd2199) begin
                x<=0;
                line<=(line==11'd1125)?11'd1:line+1'b1;
            end else x<=x+1'b1;
            // Each CRC covers the previous active interval through
            // this EAV and LN1, excluding horizontal blanking and SAV.
            if(x>=ACTIVE || x<12'd6) begin
                crc_c<=crc_word(x==ACTIVE?18'd0:crc_c,base_c);
                crc_y<=crc_word(x==ACTIVE?18'd0:crc_y,base_y);
            end
        end
    end
    // Raster register before the parallel NRZI/scrambling transform.
    reg [19:0] raw_pipe = 0;
    always @(posedge clk)
        if(reset) raw_pipe<=0;
        else raw_pipe<=plain_pair;
    sdi_scrambler20 u_scramble(
        .clk(clk), .reset(reset), .data_in(raw_pipe), .encoded(encoded_pair));
endmodule
