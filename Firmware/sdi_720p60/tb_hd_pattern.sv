`timescale 1ns/1ps
module tb_hd_pattern;
    reg clk=0, reset=1;
    always #3.36700337 clk=~clk;
    wire [9:0] encoded, plain_word, line;
    wire [11:0] x;
    sdi_hd_pattern_core dut(.clk(clk),.reset(reset),.encoded(encoded),
        .plain_word(plain_word),.x(x),.line(line));

    // Independent MSB-shifting CRC model; reverse the state for comparison.
    function automatic [17:0] model_crc(input [17:0] old_crc,input [9:0] d);
        reg [17:0] c;
        integer b;
        begin
            c=old_crc;
            for (b=0;b<10;b=b+1)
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
    function automatic [9:0] anc(input [7:0] d);
        anc={~(^d),^d,d};
    endfunction
    reg [17:0] cc=0,cy=0,crc_bits;
    reg [9:0] pkt[0:10];
    integer n,k,ex,el,active_words=0,anc_words=0,bar;
    reg [8:0] checksum;
    reg v,h,s,prev=0;
    reg [8:0] hist=0;
    reg [9:0] expected,decoded,last_expected=0;
    initial begin
        // At time zero use the nominal blank portion of line 750.
        for(k=0;k<1280;k=k+1) begin
            cc=model_crc(cc,10'd512);
            cy=model_crc(cy,10'd64);
        end
        pkt[0]=0; pkt[1]=1023; pkt[2]=1023;
        pkt[3]=anc(8'h41); pkt[4]=anc(8'h01); pkt[5]=anc(8'h04);
        pkt[6]=anc(8'h84); pkt[7]=anc(8'h4b);
        pkt[8]=anc(8'h00); pkt[9]=anc(8'h01);
        checksum=0;
        for(k=3;k<=9;k=k+1) checksum=checksum+pkt[k][8:0];
        pkt[10]={~checksum[8],checksum};
        repeat(4) @(negedge clk);
        reset=0;

        // Verify a full frame and the next line's EAV/LN/CRC.
        for(n=0;n<3300*750+16;n=n+1) begin
            ex=n%3300; el=(n/3300)%750+1;
            v=(el<26 || el>745); h=(ex<8);
            if(x!==ex || line!==el) $fatal(1,"Counter error %0d %0d",el,ex);
            expected=ex[0] ? 64 : 512;
            case(ex)
                0,1,732,733: expected=1023;
                2,3,4,5,734,735,736,737: expected=0;
                6,7: expected=v ? 10'h2d8 : 10'h274;
                738,739: expected=v ? 10'h2ac : 10'h200;
                8,9: expected=((el&127)<<2)|((el&64)?0:512);
                10,11: expected=512|((el>>7)<<2);
                12,13,14,15: begin
                    crc_bits=reverse18(ex[0]?cy:cc);
                    if(ex<14) expected={~crc_bits[8],crc_bits[8:0]};
                    else      expected={~crc_bits[17],crc_bits[17:9]};
                end
                default: begin
                    if(el==10 && ex>=17 && ex<=37 && ex[0]) begin
                        expected=pkt[(ex-17)/2];
                        anc_words=anc_words+1;
                    end else if(ex>=740 && !v && ex[0]) begin
                        bar=(ex-740)/320;
                        // 64,189,314,439,565,690,815,940.
                        expected=64+(bar*876+3)/7;
                    end
                end
            endcase
            if(plain_word!==expected)
                $fatal(1,"Raster/CRC/ANC mismatch line %0d word %0d got %h expected %h",el,ex,plain_word,expected);
            if(n<3300*750 && !v && ex>=740) active_words=active_words+1;
            if(ex>=740 || ex<12) begin
                if(ex[0]) cy=model_crc(ex==741 ? 18'd0 : cy,expected);
                else      cc=model_crc(ex==740 ? 18'd0 : cc,expected);
            end
            @(posedge clk); #1;
            for(k=0;k<10;k=k+1) begin
                s=encoded[k]^prev;
                decoded[k]=s^hist[4]^hist[8];
                hist={hist[7:0],s}; prev=encoded[k];
            end
            if(decoded!==last_expected)
                $fatal(1,"Scramble pipeline mismatch line %0d word %0d",el,ex);
            last_expected=expected;
            @(negedge clk);
        end
        if(active_words!=720*2560 || anc_words!=11 || x!=16 || line!=1)
            $fatal(1,"Frame totals error");
        $display("PASS: frame, next EAV/CRC, VPID and scramble/descramble");
        $finish;
    end
endmodule
