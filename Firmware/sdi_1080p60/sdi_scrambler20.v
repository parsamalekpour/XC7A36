// 20-bit parallel implementation of the proven SD/HD recurrence:
 // s[k] = d[k] ^ history[4] ^ history[8]; z[k] = z[k-1] ^ s[k].
 // Each output is a constant XOR mask of {history,data_in}. This avoids
 // a long serial logic chain in the 148.5 MHz fabric clock domain.
 // History bit 0 is newest; input bit 0 is sent first.
module sdi_scrambler20 (
    input wire clk, input wire reset,
    input wire [19:0] data_in,
    output reg [19:0] encoded = 0
);
    reg [8:0] history = 0;
    reg nrzi = 0;
    wire [28:0] a = {history,data_in};
    wire [8:0] history_next;
    wire [19:0] next_encoded;
    assign history_next[0] = ^(a & 29'h18984613);
    assign history_next[1] = ^(a & 29'h13342309);
    assign history_next[2] = ^(a & 29'h04721184);
    assign history_next[3] = ^(a & 29'h08e108c2);
    assign history_next[4] = ^(a & 29'h11c08461);
    assign history_next[5] = ^(a & 29'h01904230);
    assign history_next[6] = ^(a & 29'h03202118);
    assign history_next[7] = ^(a & 29'h0640108c);
    assign history_next[8] = ^(a & 29'h0c800846);
    assign next_encoded[0] = nrzi ^ (^(a & 29'h11000001));
    assign next_encoded[1] = nrzi ^ (^(a & 29'h19800003));
    assign next_encoded[2] = nrzi ^ (^(a & 29'h1dc00007));
    assign next_encoded[3] = nrzi ^ (^(a & 29'h1fe0000f));
    assign next_encoded[4] = nrzi ^ (^(a & 29'h1ef0001f));
    assign next_encoded[5] = nrzi ^ (^(a & 29'h0f70003e));
    assign next_encoded[6] = nrzi ^ (^(a & 29'h07b0007c));
    assign next_encoded[7] = nrzi ^ (^(a & 29'h03d000f8));
    assign next_encoded[8] = nrzi ^ (^(a & 29'h01e001f0));
    assign next_encoded[9] = nrzi ^ (^(a & 29'h11f003e1));
    assign next_encoded[10] = nrzi ^ (^(a & 29'h08f007c2));
    assign next_encoded[11] = nrzi ^ (^(a & 29'h04700f84));
    assign next_encoded[12] = nrzi ^ (^(a & 29'h02301f08));
    assign next_encoded[13] = nrzi ^ (^(a & 29'h01103e10));
    assign next_encoded[14] = nrzi ^ (^(a & 29'h00807c20));
    assign next_encoded[15] = nrzi ^ (^(a & 29'h1140f841));
    assign next_encoded[16] = nrzi ^ (^(a & 29'h19a1f083));
    assign next_encoded[17] = nrzi ^ (^(a & 29'h1dd3e107));
    assign next_encoded[18] = nrzi ^ (^(a & 29'h0ee7c20e));
    assign next_encoded[19] = nrzi ^ (^(a & 29'h167f841d));
    always @(posedge clk) begin
        if(reset) begin
            history<=0; nrzi<=0; encoded<=0;
        end else begin
            history<=history_next;
            nrzi<=next_encoded[19];
            encoded<=next_encoded;
        end
    end
endmodule
