// All status logic and LED timing use independent internal config clock.
// Frame and clock heartbeat bits are asynchronous activity toggles.
module status_monitor #(
    parameter integer RESET_BIT=23,
    parameter integer SETTLE_BIT=26,
    parameter integer WINDOW_BIT=24,
    parameter integer TICK_BIT=24,
    parameter integer FAST_BIT=22,
    parameter integer ENABLE_3G=1
)(
    input wire clk,
    input wire [29:0] geometry_heartbeat,
    input wire clk_heartbeat,ref_heartbeat,
    input wire [2:0] rate,
    output wire des_reset_n,
    output reg user_led=1
);
    reg [RESET_BIT:0] reset_timer=0;
    reg [SETTLE_BIT:0] settle_timer=0;
    reg [TICK_BIT:0] timebase=0;
    reg [WINDOW_BIT-1:0] window=0;
    (* ASYNC_REG="TRUE" *) reg [31:0] h1=0,h2=0;
    (* ASYNC_REG="TRUE" *) reg [2:0] r1=0,r2=0;
    reg [31:0] last=0,seen=0,recent=0;
    wire [31:0] changed=h2^last;
    wire [14:0] candidate_geometry=recent[14:0]|recent[29:15];
    reg [3:0] geom;
    integer i;
    reg multiple;
    reg [4:0] code;
    always @* begin
        geom=0;
        multiple=0;
        for(i=0;i<15;i=i+1) if(candidate_geometry[i]) begin
            if(geom!=0) multiple=1;
            geom=i+1;
        end
        if(multiple) geom=0;
        // 0=off, 1..15 blink count, 30=fast unknown, 31=solid 3G rate only.
        code=30;
        if(!recent[30]) code=0;
        else if(recent[31]) begin
            case(r2)
                3'b001: if(geom==1 || geom==2) code={1'b0,geom};
                3'b010: if(geom>=3 && geom<=15) code={1'b0,geom};
                3'b100: begin
                    code=31;
                    if(ENABLE_3G!=0) begin
                        if(geom==8) code=10;
                        if(geom==9) code=11;
                    end
                end
                default: code=30;
            endcase
        end
    end
    reg [4:0] led_code=0;
    reg [5:0] step=0;
    wire [5:0] onoff_steps={led_code,1'b0};
    always @(posedge clk) begin
        h1<={ref_heartbeat,clk_heartbeat,geometry_heartbeat};
        h2<=h1;
        last<=h2;
        r1<=rate;
        r2<=r1;
        if(!reset_timer[RESET_BIT]) reset_timer<=reset_timer+1'b1;
        if(reset_timer[RESET_BIT] && !settle_timer[SETTLE_BIT]) settle_timer<=settle_timer+1'b1;
        if(!settle_timer[SETTLE_BIT]) begin
            window<=0; seen<=0; recent<=0;
        end else begin
            window<=window+1'b1;
            if(&window) begin recent<=seen|changed; seen<=0; end
            else seen<=seen|changed;
        end
        if(code!=led_code) begin
            led_code<=code;
            step<=0;
            timebase<=0;
        end else begin
            timebase<=timebase+1'b1;
            if(&timebase[TICK_BIT-1:0]) begin
                if(step>=onoff_steps+6'd7) step<=0;
                else step<=step+1'b1;
            end
        end
        // Active-low LED: short blink sequence followed by ~2 s pause.
        if(led_code==0) user_led<=1;
        else if(led_code==30) user_led<=timebase[FAST_BIT];
        else if(led_code==31) user_led<=0;
        else user_led<= (step<onoff_steps && !step[0]) ? 1'b0 : 1'b1;
    end
    assign des_reset_n=reset_timer[RESET_BIT];
endmodule
