// One detector per possible lane ordering. All counters run in the recovered
// 10-bit-word clock domain. Use EAV and SAV positions, not image pixels.
module format_geometry(
    input wire clk, sav, eav, eav_hd, eav_f, eav_v,
    output reg [14:0] frame_heartbeat = 0
);
    reg [13:0] line_gap=0, active_gap=0;
    reg have_eav=0,have_sav=0;
    // 14 bits include all supported 720/1080 line lengths (max 8250 words).
    // Both gaps are in raw 10-bit words, not pixels.
    // SAV-to-EAV includes the preceding TRS width (SD 4, HD 8). 
    reg [3:0] line_kind=0;
    reg eav_q=0,f_q=0,v_q=0;
    always @(posedge clk) begin
        eav_q<=eav;
        if(eav) begin
            line_gap<=1;
            have_eav<=1;
            have_sav<=0;
            f_q<=eav_f;
            v_q<=eav_v;
            line_kind<=0;
            if(have_eav && have_sav) begin
                if(!eav_hd && active_gap==1444) begin
                    case(line_gap)
                        1728: line_kind<=1; // 625-line SD
                        1716: line_kind<=2; // 525-line SD
                        default: line_kind<=0;
                    endcase
                end else if(eav_hd && active_gap==2568) begin
                    case(line_gap)
                        3960: line_kind<=3; // 720p50
                        3300: line_kind<=4; // 720p60 family
                        8250: line_kind<=10; // 720p24 family
                        7920: line_kind<=11; // 720p25
                        6600: line_kind<=12; // 720p30 family
                        default: line_kind<=0;
                    endcase
                end else if(eav_hd && active_gap==3848) begin
                    case(line_gap)
                        5280: line_kind<=5; // 1080 50 family
                        4400: line_kind<=6; // 1080 60 family
                        5500: line_kind<=7; // 1080 24 family
                        default: line_kind<=0;
                    endcase
                end
            end
        end else if(!(&line_gap)) line_gap<=line_gap+1'b1;
        if(sav) begin
            active_gap<=1;
            have_sav<=1;
        end else if(!(&active_gap)) active_gap<=active_gap+1'b1;
    end
    // Require at least one frame worth of exact, uninterrupted line geometry.
    reg [3:0] previous_kind=0;
    reg [10:0] stable_lines=0;
    reg [10:0] f_lines=0,v_lines=0;
    reg previous_f=0,previous_v=0;
    reg f_primed=0,v_primed=0, f_seen=0;
    // Decode the observed frame cadence. Progressive: V rising to V rising
    // with no F=1. Interlaced/PsF: F falling to F falling (both fields).
    wire same_kind=(line_kind!=0 && line_kind==previous_kind);
    wire f_boundary=previous_f && !f_q;
    wire v_boundary=!previous_v && v_q;
    function [3:0] interlace_code;
        input [3:0] k;
        input [10:0] lines;
        begin
            interlace_code=0;
            case(k)
                1: if(lines==625) interlace_code=1;
                2: if(lines==525) interlace_code=2;
                5: if(lines==1125) interlace_code=5;
                6: if(lines==1125) interlace_code=6;
                7: if(lines==1125) interlace_code=15;
                default: interlace_code=0;
            endcase
        end
    endfunction
    function [3:0] progressive_code;
        input [3:0] k;
        input [10:0] lines;
        begin
            progressive_code=0;
            case(k)
                3: if(lines==750) progressive_code=3;
                4: if(lines==750) progressive_code=4;
                5: if(lines==1125) progressive_code=8; // p25 or p50 by rate
                6: if(lines==1125) progressive_code=9; // p30 or p60 by rate
                7: if(lines==1125) progressive_code=7;
                10: if(lines==750) progressive_code=12;
                11: if(lines==750) progressive_code=13;
                12: if(lines==750) progressive_code=14;
                default: progressive_code=0;
            endcase
        end
    endfunction
    // Register the frame classification; counters below update only on EAV.
    reg [3:0] emitted_code=0;
    always @(posedge clk) begin
        emitted_code<=0;
        if(eav_q) begin
            previous_f<=f_q;
            previous_v<=v_q;
            previous_kind<=line_kind;
            if(!same_kind) stable_lines<=line_kind!=0 ? 11'd1 : 11'd0;
            else if(!(&stable_lines)) stable_lines<=stable_lines+1'b1;
            if(f_boundary) begin
                if(f_primed && same_kind && stable_lines>=f_lines)
                    emitted_code<=interlace_code(line_kind,f_lines);
                f_lines<=1;
                f_primed<=1;
            end else if(!(&f_lines)) f_lines<=f_lines+1'b1;
            if(v_boundary) begin
                if(v_primed && same_kind && stable_lines>=v_lines && !f_seen && !f_q)
                    emitted_code<=progressive_code(line_kind,v_lines);
                v_lines<=1;
                v_primed<=1;
                f_seen<=f_q;
            end else begin
                if(!(&v_lines)) v_lines<=v_lines+1'b1;
                if(f_q) f_seen<=1;
            end
        end
        // Sparse updates (~one per frame), independent activity bits for CDC.
        if(emitted_code!=0)
            frame_heartbeat[emitted_code-1'b1]<=~frame_heartbeat[emitted_code-1'b1];
    end
endmodule
