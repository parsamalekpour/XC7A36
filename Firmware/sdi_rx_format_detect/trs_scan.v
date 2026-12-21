// Input is 10 raw NRZI SDI bits at a time; bit 0 is earliest.
// Descramble without knowing 10-bit word boundaries. Search every bit phase.
module trs_scan(
    input wire clk,
    input wire [9:0] raw,
    output wire sav,
    output wire eav,
    output wire eav_hd, eav_f, eav_v
);
    reg [9:0] previous = 0;
    wire [19:0] serial_bits = {raw,previous};
    reg [9:0] decoded = 0;
    genvar b;
    generate for (b=0;b<10;b=b+1) begin: descramble
        // d[n] = (z[n]^z[n-1]) ^ (z[n-5]^z[n-6]) ^ (z[n-9]^z[n-10])
        always @(posedge clk)
            decoded[b] <= serial_bits[b+10] ^ serial_bits[b+9] ^
                          serial_bits[b+5] ^ serial_bits[b+4] ^
                          serial_bits[b+1] ^ serial_bits[b];
    end endgenerate
    reg [89:0] history = 0;
    reg [3:0] fill = 0;
    always @(posedge clk) begin
        previous <= raw;
        history <= {decoded, history[89:10]};
        if (fill != 4'd15) fill <= fill + 1'b1;
    end
    function xyz_valid;
        input [9:0] w;
        reg f,v,h;
        begin
            f=w[8]; v=w[7]; h=w[6];
            xyz_valid = (w == {1'b1,f,v,h,(v^h),(f^h),(f^v),(f^v^h),2'b00});
        end
    endfunction
    reg [9:0] sav_phase=0, eav_phase=0;
    reg [9:0] hd_phase=0, f_phase=0, v_phase=0;
    genvar p;
    generate for(p=0;p<10;p=p+1) begin: phase
        // SD: 3FF 000 000 XYZ
        wire [39:0] sd = history[40+p +: 40];
        wire [9:0] sd_xyz = sd[39:30];
        wire sd_match = (sd[29:0] == {20'b0,10'h3ff}) && xyz_valid(sd_xyz);
        // HD: interleaved C/Y timing words, 3FF 3FF 000 000 000 000 XYZ XYZ
        wire [79:0] hd = history[p +: 80];
        wire [9:0] hd_xyz = hd[69:60];
        wire hd_match = (hd[59:0] == {40'b0,20'hfffff}) &&
                        (hd_xyz == hd[79:70]) && xyz_valid(hd_xyz);
        always @(posedge clk) begin
            sav_phase[p] <= (&fill) && ((sd_match && !sd_xyz[6]) || (hd_match && !hd_xyz[6]));
            eav_phase[p] <= (&fill) && ((sd_match &&  sd_xyz[6]) || (hd_match &&  hd_xyz[6]));
            hd_phase[p] <= (&fill) && hd_match && hd_xyz[6];
            f_phase[p] <= (&fill) && ((sd_match && sd_xyz[6] && sd_xyz[8]) || (hd_match && hd_xyz[6] && hd_xyz[8]));
            v_phase[p] <= (&fill) && ((sd_match && sd_xyz[6] && sd_xyz[7]) || (hd_match && hd_xyz[6] && hd_xyz[7]));
        end
    end endgenerate
    assign sav = |sav_phase;
    assign eav = |eav_phase;
    assign eav_hd = |hd_phase;
    assign eav_f = |f_phase;
    assign eav_v = |v_phase;
endmodule
