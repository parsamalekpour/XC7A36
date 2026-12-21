// 720p59.94/60 HD-SDI, fixed 1650 C/Y pairs per line.
// C/Y processed in parallel, one pair at 74.25 MHz. No learned length
// subtraction in the line controller's feedback path.
module line_crc20(
    input wire clk,valid,sav_end,eav_end,
    input wire [19:0] pair_in,
    output reg qualified=0,
    output reg [4:0] event_toggle=0,
    output wire line_complete,line_good
);
    wire [9:0] c=pair_in[9:0], y=pair_in[19:10];
    reg running=0;
    reg [11:0] pos=0;
    reg eav_seen=0,unexpected=0;
    reg [1:0] good_lines=0;
    wire structure_good=pos==12'd1649 && eav_seen && !unexpected;
    wire calc=valid && running && pos<12'd1286 && !sav_end;
    reg [17:0] crc_c=0,crc_y=0;
    wire [17:0] seed_c=pos==0 ? 18'b0 : crc_c;
    wire [17:0] seed_y=pos==0 ? 18'b0 : crc_y;
    wire [17:0] ca,cb,ya,yb;
    crc18_split u_crc_c(.crc(seed_c),.data(c),.part_a(ca),.part_b(cb));
    crc18_split u_crc_y(.crc(seed_y),.data(y),.part_a(ya),.part_b(yb));
    always @(posedge clk) if(calc) begin crc_c<=ca^cb; crc_y<=ya^yb; end
    reg bad_c=0,bad_y=0;
    assign line_complete=valid&&running&&sav_end&&structure_good;
    assign line_good=line_complete&&!bad_c&&!bad_y;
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
        end else if(pos==12'd1649) begin
            if(qualified) event_toggle[4]<=~event_toggle[4];
            qualified<=0; good_lines<=0; running<=0;
            pos<=0; eav_seen<=0; unexpected<=0; bad_c<=0; bad_y<=0;
        end else begin
            pos<=pos+1'b1;
            if(eav_end) begin
                if(pos==12'd1283) eav_seen<=1;
                else unexpected<=1;
            end
            case(pos)
                12'd1286: begin
                    bad_c<=c!={~crc_c[8],crc_c[8:0]};
                    bad_y<=y!={~crc_y[8],crc_y[8:0]};
                end
                12'd1287: begin
                    bad_c<=bad_c||(c!={~crc_c[17],crc_c[17:9]});
                    bad_y<=bad_y||(y!={~crc_y[17],crc_y[17:9]});
                end
                default: ;
            endcase
        end
    end
endmodule
