`timescale 1ns/1ps
// Native-interface behavioral model; not a DDR3 PHY simulation.
module tb_ddr_frame_player;
    localparam N=288000, G=57600;
    reg clk=0;always #5 clk=~clk;
    reg reset=1,inject=0,force_full=0,inject_last_verify=0;
    wire [28:0] addr;
    wire [2:0] cmd,state;
    wire en,wren,wdfend,wr_fifo,verified,fail;
    wire [63:0] wd,expected,actual;
    wire [319:0] fifo_din;
    wire [7:0] mask;
    wire [18:0] written,checked;
    wire [31:0] frames;
    wire [47:0] bursts;
    wire [3:0] err;
    wire [28:0] badaddr;
    wire [6:0] pending;
    reg [31:0] rng=32'h5EEDCAFE;
    reg [63:0] mem[0:N-1],wq[0:7],rq[0:63];
    reg [18:0] rq_index[0:63];
    reg injected_seen=0;
    reg [28:0] first_bad_addr=0;
    integer wh=0,wt=0,wn=0,rh=0,rt=0,rn=0;
    integer group_id=0,groups_seen=0,cycles=0;
    wire rdy=(rng[0]||rng[6])&&(cmd!=1||rn<63);
    wire wrdy=(rng[1]||rng[8])&&wn<7;
    wire rdv=rn>0&&(rng[2]||rng[9]);
    wire corrupt=inject||(inject_last_verify&&state==2&&rq_index[rh]==N-1);
    wire [63:0] rd=rq[rh]^(corrupt?64'd1:64'd0);
    // Random backpressure mimics a FIFO high watermark going up/down,
    // including while a MIG command is stalled.
    wire progfull=rng[15:12]==0;
    wire pushw=wren&&wrdy,popw=en&&rdy&&cmd==0;
    wire pushr=en&&rdy&&cmd==1,popr=rdv;
    ddr_frame_player dut(.clk(clk),.reset(reset),
        .app_rdy(rdy),.app_wdf_rdy(wrdy),.app_rd_data(rd),
        .app_rd_data_valid(rdv),.app_rd_data_end(rdv),
        .app_addr(addr),.app_cmd(cmd),.app_en(en),.app_wdf_data(wd),
        .app_wdf_mask(mask),.app_wdf_wren(wren),.app_wdf_end(wdfend),
        .fifo_enable(1'b1),.fifo_prog_full(progfull),.fifo_full(force_full),
        .fifo_wr_en(wr_fifo),.fifo_din(fifo_din),.mem_state(state),
        .memory_verified(verified),.memory_fail(fail),.frame_written(written),
        .init_checked(checked),.ram_read_frames(frames),.play_bursts(bursts),
        .mem_error_code(err),.bad_address(badaddr),.bad_expected(expected),
        .bad_actual(actual),.pending_reads(pending));
    reg stalled_cmd=0,stalled_wdf=0;
    reg [31:0] held_cmd;
    reg [63:0] held_wdf;
    always @(posedge clk) begin
        cycles<=cycles+1;
        if(cycles>6000000) $fatal(1,"Timeout");
        rng<={rng[30:0],rng[31]^rng[21]^rng[1]^rng[0]};
        if(reset) begin
            wh<=0;wt<=0;wn<=0;rh<=0;rt<=0;rn<=0;
            stalled_cmd<=0;stalled_wdf<=0;group_id<=0;groups_seen<=0;injected_seen<=0;first_bad_addr<=0;
        end else if(!fail) begin
            if(stalled_cmd&&(!en||{cmd,addr}!==held_cmd)) $fatal(1,"Command not held during stall");
            if(stalled_wdf&&(!wren||wd!==held_wdf)) $fatal(1,"WDF not held during stall");
            stalled_cmd<=en&&!rdy;held_cmd<={cmd,addr};
            stalled_wdf<=wren&&!wrdy;held_wdf<=wd;
            if(en&&(addr[2:0]!=0||addr[28:3]>=N||cmd>1)) $fatal(1,"Invalid address or command");
            if(wren&&(!wdfend||mask!=0)) $fatal(1,"Invalid write mask/end");
            if(pushw) begin wq[wt]<=wd;wt<=(wt+1)%8;end
            if(popw) begin
                if(wn==0) $fatal(1,"Write command without prior WDF");
                mem[addr>>3]<=wq[wh];wh<=(wh+1)%8;
            end
            case({pushw,popw})
                2'b10:wn<=wn+1;
                2'b01:wn<=wn-1;
                default:;
            endcase
            if(pushr) begin rq[rt]<=mem[addr>>3];rq_index[rt]<=addr[21:3];rt<=(rt+1)%64;end
            if(popr&&corrupt&&!injected_seen) begin
                injected_seen<=1;first_bad_addr<={7'd0,rq_index[rh],3'b000};
            end
            if(popr) rh<=(rh+1)%64;
            case({pushr,popr})
                2'b10:rn<=rn+1;
                2'b01:rn<=rn-1;
                default:;
            endcase
            if(wr_fifo) begin
                if(fifo_din!=={mem[5*group_id+4],mem[5*group_id+3],mem[5*group_id+2],mem[5*group_id+1],mem[5*group_id]})
                    $fatal(1,"Incorrect group packing %d",group_id);
                groups_seen<=groups_seen+1;group_id<=(group_id==G-1)?0:group_id+1;
            end
        end
    end
    initial begin
        repeat(5) @(negedge clk);reset=0;
        wait(frames==2);@(negedge clk);
        if(!verified||fail||err!=0||written!=N||checked!=N||groups_seen!=2*G||bursts!=2*N)
            $fatal(1,"Unexpected completed-frame counts");
        $display("PASS: 2 full ordered packed frames. Inject corruption.");
        inject=1;wait(fail);@(negedge clk);
        if(err!=1||actual!==(expected^64'd1)||verified||badaddr!==first_bad_addr)
            $fatal(1,"Corruption/address tag not detected: reported=%h first=%h",badaddr,first_bad_addr);
        $display("PASS: mismatch at native addr %h",badaddr);
        // Corrupt the LAST initial verification response: must not enter
        // STREAM before the comparison pipeline has committed it.
        reset=1;inject=0;inject_last_verify=1;
        repeat(5) @(negedge clk);reset=0;
        wait(fail);@(negedge clk);
        if(err!=1||verified||checked!=N-1||badaddr!=(N-1)*8||
           actual!==(expected^64'd1)||groups_seen!=0||frames!=0)
            $fatal(1,"Last-verify failure committed an invalid frame");
        $display("PASS: final verify burst rejected at exact address; no color data released.");
        $finish;
    end
endmodule
