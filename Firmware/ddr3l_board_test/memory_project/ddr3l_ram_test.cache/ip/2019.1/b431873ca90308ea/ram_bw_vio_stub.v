// Copyright 1986-2019 Xilinx, Inc. All Rights Reserved.
// --------------------------------------------------------------------------------
// Tool Version: Vivado v.2019.1 (win64) Build 2552052 Fri May 24 14:49:42 MDT 2019
// Date        : Sat Dec 19 08:17:39 2026
// Host        : ParsaMalekpour running 64-bit major release  (build 9200)
// Command     : write_verilog -force -mode synth_stub -rename_top decalper_eb_ot_sdeen_pot_pi_dehcac_xnilix -prefix
//               decalper_eb_ot_sdeen_pot_pi_dehcac_xnilix_ ram_bw_vio_stub.v
// Design      : ram_bw_vio
// Purpose     : Stub declaration of top-level module interface
// Device      : xc7a35tcsg324-2
// --------------------------------------------------------------------------------

// This empty module with port declaration file causes synthesis tools to infer a black box for IP.
// The synthesis directives are for Synopsys Synplify support to prevent IO buffer insertion.
// Please paste the declaration into a Verilog source file or add the file as an additional source.
(* X_CORE_INFO = "vio,Vivado 2019.1" *)
module decalper_eb_ot_sdeen_pot_pi_dehcac_xnilix(clk, probe_in0, probe_in1, probe_in2, probe_in3, 
  probe_in4, probe_in5, probe_in6, probe_in7, probe_in8, probe_in9, probe_in10, probe_in11, 
  probe_in12, probe_in13, probe_in14)
/* synthesis syn_black_box black_box_pad_pin="clk,probe_in0[2:0],probe_in1[31:0],probe_in2[39:0],probe_in3[39:0],probe_in4[39:0],probe_in5[39:0],probe_in6[26:0],probe_in7[26:0],probe_in8[3:0],probe_in9[28:0],probe_in10[63:0],probe_in11[63:0],probe_in12[26:0],probe_in13[0:0],probe_in14[6:0]" */;
  input clk;
  input [2:0]probe_in0;
  input [31:0]probe_in1;
  input [39:0]probe_in2;
  input [39:0]probe_in3;
  input [39:0]probe_in4;
  input [39:0]probe_in5;
  input [26:0]probe_in6;
  input [26:0]probe_in7;
  input [3:0]probe_in8;
  input [28:0]probe_in9;
  input [63:0]probe_in10;
  input [63:0]probe_in11;
  input [26:0]probe_in12;
  input [0:0]probe_in13;
  input [6:0]probe_in14;
endmodule
