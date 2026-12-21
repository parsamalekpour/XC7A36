// 20-bit parallel descrambling, search all 20 C/Y pair phases.
module hd_align20(
    input wire clk, enable, input wire [19:0] raw,
    output reg [19:0] pair_out=0, output reg valid=0,
    output reg sav_end=0,eav_end=0
);
    reg [9:0] previous=0;
    wire [29:0] serial_bits={raw,previous};
    reg [19:0] decoded=0;
    genvar b;
    generate for(b=0;b<20;b=b+1) begin: descramble
        always @(posedge clk)
            decoded[b]<=serial_bits[b+10]^serial_bits[b+9]^
                        serial_bits[b+5]^serial_bits[b+4]^
                        serial_bits[b+1]^serial_bits[b];
    end endgenerate
    reg [99:0] history=0;
    reg [3:0] fill=0;
    always @(posedge clk) begin
        previous<=raw[19:10];
        history<={decoded,history[99:20]};
        if(!enable) fill<=0;
        else if(fill!=15) fill<=fill+1'b1;
    end
    function xyz_valid;
        input [9:0] w;
        reg f,v,h;
        begin
            f=w[8]; v=w[7]; h=w[6];
            xyz_valid=(w=={1'b1,f,v,h,(v^h),(f^h),(f^v),(f^v^h),2'b00});
        end
    endfunction
    reg [19:0] sav_phase=0,eav_phase=0;
    reg [38:0] candidates=0;
    always @(posedge clk) candidates<=history[98:60];
    genvar p;
    generate for(p=0;p<20;p=p+1) begin: phase_detect
        wire [79:0] hd=history[p+:80];
        wire [9:0] xyz=hd[69:60];
        wire m=(hd[59:0]=={40'b0,20'hfffff}) && (xyz==hd[79:70]) && xyz_valid(xyz);
        always @(posedge clk) begin
            sav_phase[p]<=enable&&(&fill)&&m&&!xyz[6];
            eav_phase[p]<=enable&&(&fill)&&m&&xyz[6];
        end
    end endgenerate
    reg phase_locked=0;
    reg [4:0] phase=0;
    reg [11:0] sav_watch=0;
    reg [4:0] choice;
    integer i;
    always @* begin
        choice=0;
        for(i=0;i<20;i=i+1) if(sav_phase[i]) choice=i;
    end
    always @(posedge clk) begin
        if(!enable) begin phase_locked<=0; sav_watch<=0; end
        else if(!phase_locked) begin
            sav_watch<=0;
            if(|sav_phase) begin phase<=choice; phase_locked<=1; end
        end else if(sav_phase[phase]) sav_watch<=0;
        else if(&sav_watch) begin phase_locked<=0; sav_watch<=0; end
        else sav_watch<=sav_watch+1'b1;
        pair_out<=candidates[phase+:20];
        valid<=phase_locked&&enable;
        sav_end<=phase_locked&&enable&&sav_phase[phase];
        eav_end<=phase_locked&&enable&&eav_phase[phase];
    end
endmodule
