// 1080p59.94/60, Level A, fixed 2200 C/Y pairs per line.
// C/Y processed in parallel, one pair at 148.5 MHz. No learned length
// subtraction in the line controller's feedback path.
module line_crc20(
    input wire clk,valid,sav_end,eav_end,
    input wire [19:0] pair_in,
    output reg qualified=0,
    output reg [4:0] event_toggle=0,
    output reg diag_pulse=0,
    output reg [87:0] diag_data=0
);
    wire [9:0] c=pair_in[9:0], y=pair_in[19:10];
    reg running=0;
    reg [11:0] pos=0;
    reg eav_seen=0,unexpected=0;
    reg [1:0] good_lines=0;
    wire structure_good=pos==12'd2199 && eav_seen && !unexpected;
    wire calc=valid && running && pos<12'd1926 && !sav_end;
    reg [17:0] crc_c=0,crc_y=0;
    wire [17:0] seed_c=pos==0 ? 18'b0 : crc_c;
    wire [17:0] seed_y=pos==0 ? 18'b0 : crc_y;
    wire [17:0] ca,cb,ya,yb;
    crc18_split u_crc_c(.crc(seed_c),.data(c),.part_a(ca),.part_b(cb));
    crc18_split u_crc_y(.crc(seed_y),.data(y),.part_a(ya),.part_b(yb));
    always @(posedge clk) if(calc) begin crc_c<=ca^cb; crc_y<=ya^yb; end
    reg bad_c=0,bad_y=0;
    // Diagnostic only. Existing detector and CRC state are unchanged.
    // LN0/LN1 follow EAV at pair positions 1924/1925. Their R bits
    // and inverted bit 8 are checked, and legal 1080 line numbers
    // are 1..1125. Corrupted/missing line fields are marked invalid.
    reg [10:0] ln_y=0,ln_c=0;
    reg low_y_ok=0,low_c_ok=0,ln_y_ok=0,ln_c_ok=0;
    reg [17:0] syn_y=0,syn_c=0;
    reg fmt_y=0,fmt_c=0,crc_seen=0;
    wire [10:0] full_ln_y={y[5:2],ln_y[6:0]};
    wire [10:0] full_ln_c={c[5:2],ln_c[6:0]};
    always @(posedge clk) begin
        if(!valid || !running || sav_end) begin
            ln_y<=0; ln_c<=0; low_y_ok<=0; low_c_ok<=0;
            ln_y_ok<=0; ln_c_ok<=0;
            syn_y<=0; syn_c<=0; fmt_y<=0; fmt_c<=0; crc_seen<=0;
        end else begin
            case(pos)
                12'd1924: begin
                    ln_y[6:0]<=y[8:2]; ln_c[6:0]<=c[8:2];
                    low_y_ok<=(y[9]!=y[8]) && y[1:0]==0;
                    low_c_ok<=(c[9]!=c[8]) && c[1:0]==0;
                end
                12'd1925: begin
                    ln_y[10:7]<=y[5:2]; ln_c[10:7]<=c[5:2];
                    ln_y_ok<=low_y_ok && y[9] && y[8:6]==0 && y[1:0]==0 &&
                             full_ln_y!=0 && full_ln_y<=11'd1125;
                    ln_c_ok<=low_c_ok && c[9] && c[8:6]==0 && c[1:0]==0 &&
                             full_ln_c!=0 && full_ln_c<=11'd1125;
                end
                12'd1926: begin
                    syn_y[8:0]<=y[8:0]^crc_y[8:0];
                    syn_c[8:0]<=c[8:0]^crc_c[8:0];
                    fmt_y<=y[9]==y[8]; fmt_c<=c[9]==c[8];
                end
                12'd1927: begin
                    syn_y[17:9]<=y[8:0]^crc_y[17:9];
                    syn_c[17:9]<=c[8:0]^crc_c[17:9];
                    fmt_y<=fmt_y||(y[9]==y[8]);
                    fmt_c<=fmt_c||(c[9]==c[8]); crc_seen<=1;
                end
                default: ;
            endcase
        end
    end
    // Same predicates as the original event toggles: one record for
    // a CRC-bad qualified complete line or a qualified framing loss.
    wire crc_event=valid&&running&&sav_end&&structure_good&&qualified&&(bad_y||bad_c);
    wire frame_event=qualified&&(!valid||(running&&
                     ((sav_end&&!structure_good)||(!sav_end&&pos==12'd2199))));
    wire [87:0] payload;
    assign payload[11:0]=pos;
    assign payload[22:12]=ln_y;
    assign payload[33:23]=ln_c;
    assign payload[34]=ln_y_ok;
    assign payload[35]=ln_c_ok;
    assign payload[36]=bad_y;
    assign payload[37]=bad_c;
    assign payload[38]=frame_event;
    assign payload[39]=crc_event;
    assign payload[57:40]=syn_y;
    assign payload[75:58]=syn_c;
    assign payload[76]=fmt_y;
    assign payload[77]=fmt_c;
    assign payload[78]=eav_seen;
    assign payload[79]=unexpected;
    assign payload[80]=crc_seen;
    assign payload[87:81]=7'd0;
    always @(posedge clk) begin
        diag_pulse<=crc_event||frame_event;
        if(crc_event||frame_event) diag_data<=payload;
    end
    always @(posedge clk) begin
        if(!valid) begin
            if(qualified) event_toggle[4]<=~event_toggle[4];
            running<=0; qualified<=0; good_lines<=0; pos<=0;
            eav_seen<=0; unexpected<=0; bad_c<=0; bad_y<=0;
        end else if(!running) begin
            if(sav_end) begin
                running<=1; pos<=0; eav_seen<=0; unexpected<=0;
                bad_c<=0; bad_y<=0;
            end
        end else if(sav_end) begin
            if(structure_good) begin
                if(qualified) begin
                    event_toggle[0]<=~event_toggle[0];
                    if(bad_y) event_toggle[1]<=~event_toggle[1];
                    if(bad_c) event_toggle[2]<=~event_toggle[2];
                    if(bad_y||bad_c) event_toggle[3]<=~event_toggle[3];
                end else if(good_lines==2) qualified<=1;
                else good_lines<=good_lines+1'b1;
            end else begin
                if(qualified) event_toggle[4]<=~event_toggle[4];
                qualified<=0; good_lines<=0;
            end
            pos<=0; eav_seen<=0; unexpected<=0; bad_c<=0; bad_y<=0;
        end else if(pos==12'd2199) begin
            if(qualified) event_toggle[4]<=~event_toggle[4];
            qualified<=0; good_lines<=0; running<=0;
            pos<=0; eav_seen<=0; unexpected<=0; bad_c<=0; bad_y<=0;
        end else begin
            pos<=pos+1'b1;
            if(eav_end) begin
                if(pos==12'd1923) eav_seen<=1;
                else unexpected<=1;
            end
            case(pos)
                12'd1926: begin
                    bad_c<=c!={~crc_c[8],crc_c[8:0]};
                    bad_y<=y!={~crc_y[8],crc_y[8:0]};
                end
                12'd1927: begin
                    bad_c<=bad_c||(c!={~crc_c[17],crc_c[17:9]});
                    bad_y<=bad_y||(y!={~crc_y[17],crc_y[17:9]});
                end
                default: ;
            endcase
        end
    end
endmodule
