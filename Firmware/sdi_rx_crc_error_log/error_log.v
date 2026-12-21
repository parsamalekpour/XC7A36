// Laboratory log. Write in recovered core clock domain, then freeze before
// JTAG reads through an independent configuration-clock domain.
// Timestamp unit = 1024 core cycles (~6.90us @148.5MHz), wraps modulo 2^32.
// First 64 records after RUN; never overwrite. VIO freeze can stop early.
module error_log(
    input wire coreclk,status_clk,
    input wire run_status,freeze_req,
    input wire [1:0] diag_pulse,
    input wire [87:0] diag_data0,diag_data1,
    input wire [5:0] log_index,
    output reg [127:0] log_data=0,
    output wire [6:0] log_count,
    output wire log_frozen
);
    (* ASYNC_REG="TRUE" *) reg [1:0] run_sync=0,freeze_sync=0;
    always @(posedge coreclk) begin
        run_sync<={run_sync[0],run_status};
        freeze_sync<={freeze_sync[0],freeze_req};
    end
    reg [9:0] prescale=0;
    reg [15:0] tick_lo=0,tick_hi=0;
    always @(posedge coreclk) begin
        if(!run_sync[1]) begin prescale<=0; tick_lo<=0; tick_hi<=0; end
        else begin
            prescale<=prescale+1'b1;
            if(&prescale) begin
                tick_lo<=tick_lo+1'b1;
                if(&tick_lo) tick_hi<=tick_hi+1'b1;
            end
        end
    end
    reg [6:0] write_count=0,count_gray=0;
    reg frozen=0;
    wire [6:0] next_count=write_count+1'b1;
    wire write_en=run_sync[1]&&!freeze_sync[1]&&!frozen&&write_count<64&&(|diag_pulse);
    (* ram_style="block" *) reg [127:0] memory[0:63];
    wire orient=!diag_pulse[0]&&diag_pulse[1];
    wire [87:0] chosen=orient?diag_data1:diag_data0;
    wire [127:0] record={6'd0,(&diag_pulse),orient,tick_hi,tick_lo,chosen};
    always @(posedge coreclk) if(write_en) memory[write_count[5:0]]<=record;
    always @(posedge coreclk) begin
        if(!run_sync[1]) begin write_count<=0; count_gray<=0; frozen<=0; end
        else if(freeze_sync[1]) frozen<=1;
        else if(write_en) begin
            write_count<=next_count;
            count_gray<=(next_count>>1)^next_count;
            if(write_count==63) frozen<=1;
        end
    end
    (* ASYNC_REG="TRUE" *) reg [6:0] g1=0,g2=0;
    (* ASYNC_REG="TRUE" *) reg f1=0,f2=0;
    always @(posedge status_clk) begin
        g1<=count_gray; g2<=g1; f1<=frozen; f2<=f1;
    end
    // Count is gray encoded in transit. Software only treats the
    // count and memory as authoritative after log_frozen is asserted.
    genvar i;
    generate for(i=0;i<7;i=i+1) begin: gray_decode
        assign log_count[i]=^g2[6:i];
    end endgenerate
    assign log_frozen=f2 && run_status;
    // Once frozen no further writes occur; no simultaneous read/write.
    always @(posedge status_clk) if(log_frozen) log_data<=memory[log_index];
endmodule
