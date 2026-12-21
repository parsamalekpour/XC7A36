// 720p60 active frame: 80 groups/line, 720 lines, 32 x 10b words/group.
// Each 16-pixel group repeats one Cb,Y,Cr,Y pair eight times. Eight color
// bars above; multicolor checker strips below. The low luma bits vary with
// row/column for more address sensitivity. All values in legal studio range.
module ddr_color_pattern(
    input wire [9:0] row,
    input wire [6:0] col,
    input wire [2:0] beat,
    output reg [63:0] data
);
    reg [2:0] bar_index;
    reg [9:0] y, cb, cr;
    wire [2:0] palette = (row >= 10'd512) ? (bar_index ^ row[6:4]) : bar_index;
    wire [9:0] shade = {6'd0,(row[3:0] ^ col[3:0])};
    wire [9:0] yy = y + shade;
    wire [39:0] pair = {yy,cr,yy,cb}; // low word is Cb
    wire [319:0] group = {8{pair}};
    always @* begin
        if      (col < 10) bar_index=0;
        else if (col < 20) bar_index=1;
        else if (col < 30) bar_index=2;
        else if (col < 40) bar_index=3;
        else if (col < 50) bar_index=4;
        else if (col < 60) bar_index=5;
        else if (col < 70) bar_index=6;
        else               bar_index=7;
    end
    always @* begin
        case(palette)
            0: begin y=10'd721;cb=10'd512;cr=10'd512;end // gray-white
            1: begin y=10'd674;cb=10'd176;cr=10'd543;end // yellow
            2: begin y=10'd581;cb=10'd589;cr=10'd176;end // cyan
            3: begin y=10'd534;cb=10'd253;cr=10'd207;end // green
            4: begin y=10'd251;cb=10'd771;cr=10'd817;end // magenta
            5: begin y=10'd204;cb=10'd435;cr=10'd848;end // red
            6: begin y=10'd111;cb=10'd848;cr=10'd481;end // blue
            default: begin y=10'd64;cb=10'd512;cr=10'd512;end // black
        endcase
    end
    always @* begin
        case(beat)
            0: data=group[63:0];
            1: data=group[127:64];
            2: data=group[191:128];
            3: data=group[255:192];
            4: data=group[319:256];
            default: data=64'd0;
        endcase
    end
endmodule
