`timescale 1ns/1ps
module tb_sd_pattern;
    reg clk=0, reset=1;
    always #18.5185185 clk=~clk;
    wire [9:0] encoded, plain_word, line;
    wire [10:0] x;
    sdi_sd_pattern_core dut(.clk(clk),.reset(reset),.encoded(encoded),.plain_word(plain_word),.x(x),.line(line));
    integer n, k, ex, el, active_words=0;
    reg f,v,h,s,prev=0;
    reg [8:0] hist=0;
    reg [9:0] expected, decoded, xyz;
    initial begin
        repeat (4) @(negedge clk);
        reset=0;
        for(n=0;n<1728*625;n=n+1) begin
            ex=n%1728; el=n/1728+1;
            f=(el>=313); v=(el<=22 || (el>=311 && el<=335) || el>=624); h=(ex<4);
            xyz={1'b1,f,v,h,v^h,f^h,f^v,f^v^h,2'b00};
            if(x!==ex || line!==el) $fatal(1,"Raster counter mismatch");
            case(ex)
                0,284: expected=10'h3ff;
                1,2,285,286: expected=0;
                3,287: expected=xyz;
                default: begin
                    if(!ex[0]) expected=512;
                    else if(v || ex<288) expected=64;
                    else begin
                        case((ex-288)/180)
                            0: expected=64; 1: expected=189; 2: expected=314; 3: expected=439;
                            4: expected=565; 5: expected=690; 6: expected=815; 7: expected=940;
                            default: $fatal(1,"Bar index mismatch");
                        endcase
                    end
                end
            endcase
            if(plain_word!==expected) $fatal(1,"Plain word mismatch line %d x %d",el,ex);
            if(!v && ex>=288) active_words=active_words+1;
            @(posedge clk); #1;
            for(k=0;k<10;k=k+1) begin
                s=encoded[k]^prev;
                decoded[k]=s^hist[4]^hist[8];
                hist={hist[7:0],s}; prev=encoded[k];
            end
            if(decoded!==expected) $fatal(1,"Decoded word mismatch line %d x %d",el,ex);
            @(negedge clk);
        end
        if(active_words!=576*1440 || x!=0 || line!=1) $fatal(1,"Frame size mismatch");
        $display("PASS: full 625-line raster and scramble/descramble round trip");
        $finish;
    end
endmodule
