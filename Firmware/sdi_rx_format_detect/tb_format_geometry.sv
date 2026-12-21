`timescale 1ns/1ps
// Event-level RTL test. Simulates real 10-bit word timings for 720p60.
module tb_format_geometry;
    reg clk=0; always #1 clk=~clk;
    reg sav=0,eav=0,eav_hd=1,eav_f=0,eav_v=0;
    wire [14:0] frame_heartbeat;
    format_geometry dut(.*);
    reg [14:0] previous=0;
    integer events=0;
    always @(negedge clk) begin
        if(frame_heartbeat!=previous) begin
            if((frame_heartbeat^previous)!=15'h0008)
                $fatal(1,"incorrect geometry code");
            events=events+1;
            previous=frame_heartbeat;
        end
    end
    task automatic line720(input bit v);
        begin
            @(negedge clk); eav=1; eav_v=v;
            @(negedge clk); eav=0;
            repeat(731) @(negedge clk); sav=1;
            @(negedge clk); sav=0;
            repeat(2566) @(negedge clk);
        end
    endtask
    integer frame,line;
    initial begin
        for(frame=0;frame<4;frame=frame+1)
            for(line=0;line<750;line=line+1)
                line720(line<30);
        repeat(5) @(negedge clk);
        if(events<2) $fatal(1,"no stable frame classification");
        $display("PASS: 720p60 family detected"); $finish;
    end
endmodule
