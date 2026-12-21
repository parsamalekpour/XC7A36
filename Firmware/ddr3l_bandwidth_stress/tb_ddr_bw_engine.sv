`timescale 1ns/1ps
// Small behavioral native-MIG model: independent command/WDF stalls,
// ordered delayed read returns, independent WDF FIFO and writable memory.
// Run in Vivado xsim with ddr_bw_engine.v. Does NOT model DDR PHY timing.
module tb_ddr_bw_engine;
    localparam B=8, C=3, N=1<<B;
    reg clk=0; always #5 clk=~clk;
    reg reset=1,calibrated=0,inject=0,force_stall=0;
    wire [28:0] addr;
    wire [2:0] cmd,state;
    wire en,wren,wdfend,pass,fail;
    wire [63:0] wd,expected,actual;
    wire [7:0] mask;
    wire [31:0] sweeps;
    wire [39:0] fc,vc,mc,wc;
    wire [26:0] writes,checked,coverage;
    wire [3:0] error_code;
    wire [28:0] badaddr;
    wire half;
    wire [6:0] pending;
    reg [31:0] rng=32'h5EEDCAFE;
    reg [63:0] mem [0:N-1],wq[0:7],rq[0:63];
    integer wh=0,wt=0,wn=0,rh=0,rt=0,rn=0;
    wire rdy=!force_stall && (rng[0]||rng[6]) && (cmd!=1 || rn<63);
    wire wrdy=!force_stall && (rng[1]||rng[8]) && wn<7;
    wire rdv=!force_stall && rn>0 && (rng[2]||rng[9]);
    wire [63:0] rd=rq[rh] ^ (inject ? 64'd1 : 64'd0);
    wire pushw=wren&&wrdy, popw=en&&rdy&&cmd==0;
    wire pushr=en&&rdy&&cmd==1, popr=rdv;
    ddr_bw_engine #(.REGION_BURST_BITS(B),.CHUNK_BITS(C),.TIMEOUT_BITS(9)) dut(
        .clk(clk),.reset(reset),.calibrated(calibrated),
        .app_rdy(rdy),.app_wdf_rdy(wrdy),.app_rd_data(rd),
        .app_rd_data_valid(rdv),.app_rd_data_end(rdv),
        .app_addr(addr),.app_cmd(cmd),.app_en(en),.app_wdf_data(wd),
        .app_wdf_mask(mask),.app_wdf_wren(wren),.app_wdf_end(wdfend),
        .test_state(state),.ram_pass(pass),.ram_fail(fail),.mixed_sweeps(sweeps),
        .fill_cycles(fc),.verify_cycles(vc),.mixed_cycles(mc),.worst_mixed_cycles(wc),
        .written_bursts(writes),.checked_bursts(checked),
        .error_code(error_code),.bad_address(badaddr),.bad_expected(expected),
        .bad_actual(actual),.region_bursts(coverage),.mixed_read_half(half),
        .pending_reads(pending));
    reg stalled_cmd=0,stalled_wdf=0;
    reg [31:0] held_cmd;
    reg [63:0] held_wdf;
    integer total_writes=0,total_reads=0,cycles=0;
    integer k;
    always @(posedge clk) begin
        cycles<=cycles+1;
        if(cycles>100000) $fatal(1,"Simulation timeout");
        rng<={rng[30:0],rng[31]^rng[21]^rng[1]^rng[0]};
        if(reset || !calibrated) begin
            wh<=0;wt<=0;wn<=0;rh<=0;rt<=0;rn<=0;
            stalled_cmd<=0;stalled_wdf<=0;total_writes<=0;total_reads<=0;
            for(k=0;k<N;k=k+1) mem[k]<=64'hEEEEEEEEEEEEEEEE;
        end else if(!fail) begin
            if(stalled_cmd && (!en || {cmd,addr}!==held_cmd)) $fatal(1,"Command not held during stall");
            if(stalled_wdf && (!wren || wd!==held_wdf)) $fatal(1,"WDF not held during stall");
            stalled_cmd<=en&&!rdy; held_cmd<={cmd,addr};
            stalled_wdf<=wren&&!wrdy; held_wdf<=wd;
            if(en && (addr[2:0]!=0 || addr[28:3]>=N || cmd>1)) $fatal(1,"Invalid address or command");
            if(wren && (!wdfend || mask!=0)) $fatal(1,"Invalid write mask/end");
            if(pushw) begin wq[wt]<=wd;wt<=(wt+1)%8;end
            if(popw) begin
                if(wn==0) $fatal(1,"Write command without prior WDF");
                mem[addr>>3]<=wq[wh];wh<=(wh+1)%8;total_writes<=total_writes+1;
            end
            case({pushw,popw})
                2'b10: wn<=wn+1;
                2'b01: wn<=wn-1;
                default: ;
            endcase
            if(pushr) begin rq[rt]<=mem[addr>>3];rt<=(rt+1)%64;end
            if(popr) begin rh<=(rh+1)%64;total_reads<=total_reads+1;end
            case({pushr,popr})
                2'b10: rn<=rn+1;
                2'b01: rn<=rn-1;
                default: ;
            endcase
        end
    end
    initial begin
        repeat(5) @(negedge clk);
        reset=0; calibrated=1;
        wait(sweeps==5); @(negedge clk);
        if(!pass || fail || error_code!=0 || coverage!=N || fc==0 || vc==0 || mc==0 || wc<mc)
            $fatal(1,"Unexpected clean-test state");
        if(total_writes!=N+5*N/2 || total_reads!=N+5*N/2)
            $fatal(1,"Incorrect complete-sweep traffic counters W=%d R=%d",total_writes,total_reads);
        $display("PASS clean sweep counters: W=%d R=%d fc=%d vc=%d mc=%d",total_writes,total_reads,fc,vc,mc);
        // Corrupt every response until the first bad one arrives.
        inject=1; wait(fail); @(negedge clk);
        if(error_code!=1 || expected===actual || pass) $fatal(1,"Data corruption was not captured");
        $display("PASS injected corruption at %h",badaddr);
        // Restart and simulate complete command/data starvation.
        reset=1;calibrated=0;inject=0;
        repeat(5) @(negedge clk);
        reset=0;calibrated=1;force_stall=1;
        wait(fail); @(negedge clk);
        if(error_code!=4 || pass) $fatal(1,"Timeout not reported");
        $display("PASS no-progress timeout");
        $finish;
    end
endmodule
