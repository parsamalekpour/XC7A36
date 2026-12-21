// ST 292 CRC x^18+x^5+x^4+1, serialized LSB first.
// Linear XOR masks generated from reflected polynomial 0x23000.
// Each output is split into two partial parities for a two-stage feedback path.
module crc18_split(input wire [17:0] crc, input wire [9:0] data,
    output wire [17:0] part_a,part_b);
    wire [27:0] a={crc,data};
    assign part_a[0] = ^(a & 28'h0100000);
    assign part_b[0] = ^(a & 28'h0000000);
    assign part_a[1] = ^(a & 28'h0200000);
    assign part_b[1] = ^(a & 28'h0000000);
    assign part_a[2] = ^(a & 28'h0400000);
    assign part_b[2] = ^(a & 28'h0000000);
    assign part_a[3] = ^(a & 28'h0800001);
    assign part_b[3] = ^(a & 28'h0000400);
    assign part_a[4] = ^(a & 28'h1000401);
    assign part_b[4] = ^(a & 28'h0000802);
    assign part_a[5] = ^(a & 28'h2000802);
    assign part_b[5] = ^(a & 28'h0001004);
    assign part_a[6] = ^(a & 28'h4001004);
    assign part_b[6] = ^(a & 28'h0002008);
    assign part_a[7] = ^(a & 28'h8002008);
    assign part_b[7] = ^(a & 28'h0004010);
    assign part_a[8] = ^(a & 28'h0004021);
    assign part_b[8] = ^(a & 28'h0008410);
    assign part_a[9] = ^(a & 28'h0008042);
    assign part_b[9] = ^(a & 28'h0010820);
    assign part_a[10] = ^(a & 28'h0010084);
    assign part_b[10] = ^(a & 28'h0021040);
    assign part_a[11] = ^(a & 28'h0020108);
    assign part_b[11] = ^(a & 28'h0042080);
    assign part_a[12] = ^(a & 28'h0040210);
    assign part_b[12] = ^(a & 28'h0084100);
    assign part_a[13] = ^(a & 28'h0008020);
    assign part_b[13] = ^(a & 28'h0080200);
    assign part_a[14] = ^(a & 28'h0000040);
    assign part_b[14] = ^(a & 28'h0010000);
    assign part_a[15] = ^(a & 28'h0000080);
    assign part_b[15] = ^(a & 28'h0020000);
    assign part_a[16] = ^(a & 28'h0000100);
    assign part_b[16] = ^(a & 28'h0040000);
    assign part_a[17] = ^(a & 28'h0000200);
    assign part_b[17] = ^(a & 28'h0080000);
endmodule
