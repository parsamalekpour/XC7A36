// Same LVDS grouping and phase search as the previously working check.
module rx_probe(
    input wire rxclk,
    input wire [4:0] rise_data, fall_data,
    output wire [29:0] geometry_heartbeat,
    output wire clk_heartbeat,
    output wire rx_divided
);
    reg [15:0] clk_count=0;
    always @(posedge rxclk) clk_count<=clk_count+1'b1;
    assign clk_heartbeat=clk_count[15];
    // Bit 3 toggles every eight RX words: count both edges at 148.5 MHz ref.
    assign rx_divided=clk_count[3];
    wire [9:0] raw_forward = {fall_data,rise_data};
    wire [9:0] raw_reverse = {fall_data[0],fall_data[1],fall_data[2],fall_data[3],fall_data[4],
                              rise_data[0],rise_data[1],rise_data[2],rise_data[3],rise_data[4]};
    wire sav0,eav0,hd0,f0,v0,sav1,eav1,hd1,f1,v1;
    trs_scan u_scan0(.clk(rxclk),.raw(raw_forward),.sav(sav0),.eav(eav0),.eav_hd(hd0),.eav_f(f0),.eav_v(v0));
    trs_scan u_scan1(.clk(rxclk),.raw(raw_reverse),.sav(sav1),.eav(eav1),.eav_hd(hd1),.eav_f(f1),.eav_v(v1));
    format_geometry u_geom0(.clk(rxclk),.sav(sav0),.eav(eav0),.eav_hd(hd0),.eav_f(f0),.eav_v(v0),.frame_heartbeat(geometry_heartbeat[14:0]));
    format_geometry u_geom1(.clk(rxclk),.sav(sav1),.eav(eav1),.eav_hd(hd1),.eav_f(f1),.eav_v(v1),.frame_heartbeat(geometry_heartbeat[29:15]));
endmodule
