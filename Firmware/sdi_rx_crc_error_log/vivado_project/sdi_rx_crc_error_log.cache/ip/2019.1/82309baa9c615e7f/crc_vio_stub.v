// Copyright 1986-2019 Xilinx, Inc. All Rights Reserved.
// --------------------------------------------------------------------------------
// Tool Version: Vivado v.2019.1 (win64) Build 2552052 Fri May 24 14:49:42 MDT 2019
// Date        : Thu Dec 17 15:04:55 2026
// Host        : ParsaMalekpour running 64-bit major release  (build 9200)
// Command     : write_verilog -force -mode synth_stub -rename_top decalper_eb_ot_sdeen_pot_pi_dehcac_xnilix -prefix
//               decalper_eb_ot_sdeen_pot_pi_dehcac_xnilix_ crc_vio_stub.v
// Design      : crc_vio
// Purpose     : Stub declaration of top-level module interface
// Device      : xc7a35tcsg324-2
// --------------------------------------------------------------------------------

// This empty module with port declaration file causes synthesis tools to infer a black box for IP.
// The synthesis directives are for Synopsys Synplify support to prevent IO buffer insertion.
// Please paste the declaration into a Verilog source file or add the file as an additional source.
(* X_CORE_INFO = "vio,Vivado 2019.1" *)
module decalper_eb_ot_sdeen_pot_pi_dehcac_xnilix(clk, probe_in0, probe_in1, probe_in2, probe_in3, 
  probe_in4, probe_in5, probe_in6, probe_in7, probe_in8, probe_in9, probe_in10, probe_in11, 
  probe_in12, probe_in13, probe_in14, probe_in15, probe_in16, probe_in17, probe_in18, probe_out0, 
  probe_out1, probe_out2)
/* synthesis syn_black_box black_box_pad_pin="clk,probe_in0[31:0],probe_in1[31:0],probe_in2[31:0],probe_in3[31:0],probe_in4[31:0],probe_in5[3:0],probe_in6[20:0],probe_in7[7:0],probe_in8[3:0],probe_in9[4:0],probe_in10[20:0],probe_in11[31:0],probe_in12[31:0],probe_in13[31:0],probe_in14[31:0],probe_in15[31:0],probe_in16[127:0],probe_in17[6:0],probe_in18[0:0],probe_out0[4:0],probe_out1[5:0],probe_out2[0:0]" */;
  input clk;
  input [31:0]probe_in0;
  input [31:0]probe_in1;
  input [31:0]probe_in2;
  input [31:0]probe_in3;
  input [31:0]probe_in4;
  input [3:0]probe_in5;
  input [20:0]probe_in6;
  input [7:0]probe_in7;
  input [3:0]probe_in8;
  input [4:0]probe_in9;
  input [20:0]probe_in10;
  input [31:0]probe_in11;
  input [31:0]probe_in12;
  input [31:0]probe_in13;
  input [31:0]probe_in14;
  input [31:0]probe_in15;
  input [127:0]probe_in16;
  input [6:0]probe_in17;
  input [0:0]probe_in18;
  output [4:0]probe_out0;
  output [5:0]probe_out1;
  output [0:0]probe_out2;
endmodule
