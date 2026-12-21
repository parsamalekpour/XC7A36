`timescale 1ns/1ps
// Exercise the actual CRC checker with complete 2200-pair lines, not merely
// short artificial CRC packets. The HD aligner is tested by the Python model.
module tb_line_crc20;
    reg clk=0; always #1 clk=~clk;
    reg valid=1,sav_end=0,eav_end=0;
    reg [19:0] pair_in=20'h80200;
    wire qualified;
    wire [4:0] event_toggle;
    wire diag_pulse;
    wire [87:0] diag_data;
    line_crc20 dut(.*);
    // Reference using left-shifting, normal polynomial; reverse stored bits
    // to the SMPTE transmitted LSB-first CRC representation.
    function automatic [17:0] crc_ref(input [17:0] initial_ref,input [9:0] w);
        reg [17:0] r,t;
        integer b;
        begin
            for(b=0;b<18;b=b+1) r[17-b]=initial_ref[b];
            for(b=0;b<10;b=b+1)
                r=(r<<1)^((r[17]^w[b]) ? 18'h31 : 18'h0);
            for(b=0;b<18;b=b+1) t[b]=r[17-b];
            crc_ref=t;
        end
    endfunction
    task automatic send(input [9:0] c,input [9:0] y,input bit sav,input bit eav);
        begin @(negedge clk); pair_in={y,c}; sav_end=sav; eav_end=eav; end
    endtask
    task automatic pair(input [9:0] c,input [9:0] y);
        begin send(c,y,0,0); end
    endtask
    task automatic line(input bit flip_c,input bit flip_y,input bit flip_crc,input bit missing_eav,input integer lnum);
        reg [17:0] ccrc,ycrc;
        reg [9:0] c,y,t,ln0,ln1;
        integer p;
        begin
            ccrc=0; ycrc=0;
            for(p=0;p<1920;p=p+1) begin
                c=10'd64+(p*3)%850; y=10'd64+p%800;
                ccrc=crc_ref(ccrc,c); ycrc=crc_ref(ycrc,y);
                pair(c^((flip_c && p==5)?10'h001:0), y^((flip_y && p==27)?10'h002:0));
            end
            for(p=0;p<4;p=p+1) begin
                case(p) 0:t=10'h3ff; 1,2:t=0; default:t=10'h274; endcase
                ccrc=crc_ref(ccrc,t); ycrc=crc_ref(ycrc,t);
                send(t,t,0,p==3 && !missing_eav);
            end
            ln0={~lnum[6],lnum[6:0],2'b00}; ln1={4'b1000,lnum[10:7],2'b00};
            ccrc=crc_ref(ccrc,ln0); ycrc=crc_ref(ycrc,ln0); pair(ln0,ln0);
            ccrc=crc_ref(ccrc,ln1); ycrc=crc_ref(ycrc,ln1); pair(ln1,ln1);
            pair({~ccrc[8],ccrc[8:0]}, {~ycrc[8],ycrc[8:0]});
            pair({~ccrc[17],ccrc[17:9]}, {~ycrc[17],ycrc[17:9]}^(flip_crc?10'h200:0));
            repeat(268) pair(10'h200,10'h040);
            pair(10'h3ff,10'h3ff); pair(0,0); pair(0,0);
            send(10'h200,10'h200,1,0);
        end
    endtask
    reg [4:0] last=0;
    integer counts[0:4];
    integer k;
    always @(negedge clk) begin
        for(k=0;k<5;k=k+1) if(event_toggle[k]!=last[k]) counts[k]=counts[k]+1;
        last=event_toggle;
    end
    integer records=0;
    always @(negedge clk) if(diag_pulse) begin
        if(diag_data[22:12]!=records+5 || diag_data[33:23]!=records+5 ||
           !diag_data[34] || !diag_data[35] || !diag_data[80])
            $fatal(1,"wrong logged line or word validity");
        if(records==0 && (!diag_data[37] || diag_data[36] || !diag_data[39]))
            $fatal(1,"wrong C record");
        if(records==1 && (!diag_data[36] || diag_data[37] || !diag_data[39]))
            $fatal(1,"wrong Y record");
        if(records==2 && (!diag_data[36] || !diag_data[37] || !diag_data[39]))
            $fatal(1,"wrong both record");
        if(records==3 && (!diag_data[76] || diag_data[77] || !diag_data[39]))
            $fatal(1,"wrong complement record");
        if(records==4 && (!diag_data[38] || diag_data[39] || diag_data[78]))
            $fatal(1,"wrong framing record");
        records=records+1;
    end
    initial begin
        for(k=0;k<5;k=k+1) counts[k]=0;
        send(10'h200,10'h200,1,0);
        line(0,0,0,0,1); line(0,0,0,0,2); line(0,0,0,0,3); // qualification
        line(0,0,0,0,4); // clean
        line(1,0,0,0,5); // C error
        line(0,1,0,0,6); // Y error
        line(1,1,0,0,7); // both
        line(0,0,1,0,8); // bad CRC complement, Y
        line(0,0,0,1,9); // framing error, not counted as checked
        send(10'h200,10'h200,0,0); repeat(2) @(negedge clk);
        if(records!=5 || counts[0]!=5 || counts[1]!=3 || counts[2]!=2 || counts[3]!=4 || counts[4]!=1)
            $fatal(1,"wrong counters: %0d %0d %0d %0d %0d",counts[0],counts[1],counts[2],counts[3],counts[4]);
        $display("PASS: clean / C / Y / both / CRC formatting / framing cases"); $finish;
    end
endmodule
