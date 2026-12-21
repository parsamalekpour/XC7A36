`timescale 1ns/1ps
module tb_trs_scan;
    reg clk=0;
    always #5 clk=~clk;
    reg [9:0] raw=0;
    wire sav,eav;
    trs_scan dut(.clk(clk),.raw(raw),.sav(sav),.eav(eav));
    reg [8:0] hist=0;
    reg z=0;
    reg [9:0] packed_bits=0;
    integer n=0,savs=0,eavs=0;
    always @(negedge clk) begin
        if(sav) savs=savs+1;
        if(eav) eavs=eavs+1;
    end
    task automatic send_bit(input bit d);
        bit s;
        begin
            s=d ^ hist[4] ^ hist[8];
            hist={hist[7:0],s};
            z=z^s;
            packed_bits[n]=z;
            n=n+1;
            if(n==10) begin
                @(negedge clk); raw=packed_bits; n=0;
            end
        end
    endtask
    task automatic word10(input [9:0] w);
        integer i;
        begin for(i=0;i<10;i=i+1) send_bit(w[i]); end
    endtask
    task automatic sd_trs(input [9:0] xyz);
        begin word10(10'h3ff); word10(0); word10(0); word10(xyz); end
    endtask
    task automatic hd_trs(input [9:0] xyz);
        begin word10(10'h3ff); word10(10'h3ff);
            repeat(4) word10(0); word10(xyz); word10(xyz);
        end
    endtask
    integer offset,j;
    initial begin
        for(offset=0;offset<10;offset=offset+1) begin
            repeat(24) word10(10'h155);
            if(offset!=0) send_bit(1'b0);
            sd_trs(10'h200); // F=V=H=0
            repeat(20) word10(10'h155);
            sd_trs(10'h274); // F=V=0,H=1
            repeat(20) word10(10'h155);
            hd_trs(10'h200);
            repeat(20) word10(10'h155);
            hd_trs(10'h274);
            repeat(24) word10(10'h155);
        end
        while(n!=0) send_bit(1'b0);
        repeat(5) @(negedge clk);
        if(savs!=20 || eavs!=20)
            $fatal(1,"expected 20 SAV and 20 EAV, saw %0d and %0d",savs,eavs);
        $display("PASS: all ten offsets, both SD/HD, valid SAV/EAV");
        $finish;
    end
endmodule
