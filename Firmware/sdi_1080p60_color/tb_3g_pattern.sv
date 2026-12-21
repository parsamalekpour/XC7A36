`timescale 1ns/1ps
module tb_3g_pattern;
    reg clk=0, reset=1;
    always #3.36700337 clk=~clk;
    wire [19:0] encoded,plain;
    wire [11:0] x;
    wire [10:0] line;
    sdi_3g_pattern_core dut(.clk(clk),.reset(reset),.encoded_pair(encoded),
        .plain_pair(plain),.x(x),.line(line));
    // Independent MSB-shift model. Reverse its state for SDI packing.
    function automatic [17:0] model_crc(input [17:0] old_crc,input [9:0] d);
        reg [17:0] c;
        integer b;
        begin
            c=old_crc;
            for(b=0;b<10;b=b+1)
                c={c[16:0],1'b0} ^ ((c[17]^d[b]) ? 18'h00031 : 18'h0);
            model_crc=c;
        end
    endfunction
    function automatic [17:0] reverse18(input [17:0] c);
        integer b;
        begin
            for(b=0;b<18;b=b+1) reverse18[b]=c[17-b];
        end
    endfunction
    function automatic [9:0] crcpack(input [17:0] c,input high);
        reg [17:0] r;
        begin
            r=reverse18(c);
            if(high) crcpack={~r[17],r[17:9]};
            else crcpack={~r[8],r[8:0]};
        end
    endfunction
    function automatic [9:0] anc(input [7:0] d);
        anc={~(^d),^d,d};
    endfunction
    reg [17:0] cc=0,cy=0;
    reg [9:0] pkt[0:10];
    reg [9:0] y_bar[0:7], cb_bar[0:7], cr_bar[0:7];
    integer n,k,ex,el,active_pixels=0,anc_words=0,bar;
    reg [8:0] checksum;
    reg v,s,prev=0;
    reg [8:0] hist=0;
    reg [9:0] ec,ey;
    reg [19:0] expected,decoded,last_expected=0;
    initial begin
        // Expected quantized BT.709 100%-amplitude colors in Y/Cb/Cr order.
        {y_bar[0],cb_bar[0],cr_bar[0]}={10'd940,10'd512,10'd512};
        {y_bar[1],cb_bar[1],cr_bar[1]}={10'd877,10'd64, 10'd553};
        {y_bar[2],cb_bar[2],cr_bar[2]}={10'd754,10'd615,10'd64 };
        {y_bar[3],cb_bar[3],cr_bar[3]}={10'd691,10'd167,10'd105};
        {y_bar[4],cb_bar[4],cr_bar[4]}={10'd313,10'd857,10'd919};
        {y_bar[5],cb_bar[5],cr_bar[5]}={10'd250,10'd409,10'd960};
        {y_bar[6],cb_bar[6],cr_bar[6]}={10'd127,10'd960,10'd471};
        {y_bar[7],cb_bar[7],cr_bar[7]}={10'd64, 10'd512,10'd512};
        for(k=0;k<1920;k=k+1) begin
            cc=model_crc(cc,10'd512);
            cy=model_crc(cy,10'd64);
        end
        pkt[0]=0; pkt[1]=1023; pkt[2]=1023;
        pkt[3]=anc(8'h41); pkt[4]=anc(8'h01); pkt[5]=anc(8'h04);
        pkt[6]=anc(8'h89); pkt[7]=anc(8'hcb);
        pkt[8]=anc(8'h80); pkt[9]=anc(8'h01);
        checksum=0;
        for(k=3;k<=9;k=k+1) checksum=checksum+pkt[k][8:0];
        pkt[10]={~checksum[8],checksum};
        repeat(4) @(negedge clk);
        reset=0;
        // Full frame + next EAV/LN/CRC.
        for(n=0;n<2200*1125+8;n=n+1) begin
            ex=n%2200; el=(n/2200)%1125+1;
            v=(el<42 || el>1121);
            if(x!==ex || line!==el) $fatal(1,"Counter error %0d %0d",el,ex);
            ec=512; ey=64;
            case(ex)
                0,276: begin ec=1023;ey=1023;end
                1,2,277,278: begin ec=0;ey=0;end
                3: begin ec=v?10'h2d8:10'h274;ey=ec;end
                4: begin ec=((el&127)<<2)|((el&64)?0:512);ey=ec;end
                5: begin ec=512|((el>>7)<<2);ey=ec;end
                6,7: begin ec=crcpack(cc,ex==7);ey=crcpack(cy,ex==7);end
                279: begin ec=v?10'h2ac:10'h200;ey=ec;end
                default: begin
                    if(el==10 && ex>=8 && ex<=18) begin
                        ec=pkt[ex-8];ey=ec;anc_words=anc_words+2;
                    end else if(ex>=280 && !v) begin
                        bar=(ex-280)/240;
                        ey=y_bar[bar];
                        ec=ex[0] ? cr_bar[bar] : cb_bar[bar];
                    end
                end
            endcase
            expected={ey,ec};
            if(plain!==expected)
                $fatal(1,"Raster/CRC/ANC mismatch line %0d pair %0d got %h expected %h",el,ex,plain,expected);
            if(n<2200*1125 && !v && ex>=280) active_pixels=active_pixels+1;
            if(ex>=280 || ex<6) begin
                cc=model_crc(ex==280 ? 18'd0 : cc,ec);
                cy=model_crc(ex==280 ? 18'd0 : cy,ey);
            end
            @(posedge clk); #1;
            for(k=0;k<20;k=k+1) begin
                s=encoded[k]^prev;
                decoded[k]=s^hist[4]^hist[8];
                hist={hist[7:0],s}; prev=encoded[k];
            end
            if(decoded!==last_expected)
                $fatal(1,"Scramble pipeline mismatch line %0d pair %0d",el,ex);
            last_expected=expected;
            @(negedge clk);
        end
        if(active_pixels!=1080*1920 || anc_words!=22 || x!=8 || line!=1)
            $fatal(1,"Frame totals error");
        $display("PASS: color bars, Cb/Cr alternation, next EAV/CRC, VPID, 20-bit scramble");
        $finish;
    end
endmodule
