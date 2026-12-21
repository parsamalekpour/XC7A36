// Copyright 1986-2019 Xilinx, Inc. All Rights Reserved.
// --------------------------------------------------------------------------------
// Tool Version: Vivado v.2019.1 (win64) Build 2552052 Fri May 24 14:49:42 MDT 2019
// Date        : Sun Dec 20 06:30:07 2026
// Host        : ParsaMalekpour running 64-bit major release  (build 9200)
// Command     : write_verilog -force -mode synth_stub -rename_top decalper_eb_ot_sdeen_pot_pi_dehcac_xnilix -prefix
//               decalper_eb_ot_sdeen_pot_pi_dehcac_xnilix_ sdi_rx_mmcm_vio_stub.v
// Design      : sdi_rx_mmcm_vio
// Purpose     : Stub declaration of top-level module interface
// Device      : xc7a35tcsg324-2
// --------------------------------------------------------------------------------

// This empty module with port declaration file causes synthesis tools to infer a black box for IP.
// The synthesis directives are for Synopsys Synplify support to prevent IO buffer insertion.
// Please paste the declaration into a Verilog source file or add the file as an additional source.
(* X_CORE_INFO = "vio,Vivado 2019.1" *)
module decalper_eb_ot_sdeen_pot_pi_dehcac_xnilix(clk, probe_in0, probe_in1, probe_in2, probe_in3, 
  probe_in4, probe_in5, probe_in6, probe_in7, probe_in8, probe_in9, probe_in10, probe_in11, 
  probe_in12, probe_in13, probe_in14, probe_in15, probe_in16, probe_in17, probe_in18, probe_in19, 
  probe_in20, probe_in21, probe_in22, probe_in23, probe_in24, probe_in25, probe_in26, probe_in27, 
  probe_in28, probe_in29, probe_out0, probe_out1)
/* synthesis syn_black_box black_box_pad_pin="clk,probe_in0[0:0],probe_in1[0:0],probe_in2[0:0],probe_in3[0:0],probe_in4[0:0],probe_in5[0:0],probe_in6[0:0],probe_in7[1:0],probe_in8[31:0],probe_in9[31:0],probe_in10[31:0],probe_in11[31:0],probe_in12[31:0],probe_in13[31:0],probe_in14[0:0],probe_in15[0:0],probe_in16[31:0],probe_in17[31:0],probe_in18[31:0],probe_in19[31:0],probe_in20[31:0],probe_in21[31:0],probe_in22[31:0],probe_in23[31:0],probe_in24[31:0],probe_in25[31:0],probe_in26[15:0],probe_in27[15:0],probe_in28[0:0],probe_in29[31:0],probe_out0[0:0],probe_out1[0:0]" */;
  input clk;
  input [0:0]probe_in0;
  input [0:0]probe_in1;
  input [0:0]probe_in2;
  input [0:0]probe_in3;
  input [0:0]probe_in4;
  input [0:0]probe_in5;
  input [0:0]probe_in6;
  input [1:0]probe_in7;
  input [31:0]probe_in8;
  input [31:0]probe_in9;
  input [31:0]probe_in10;
  input [31:0]probe_in11;
  input [31:0]probe_in12;
  input [31:0]probe_in13;
  input [0:0]probe_in14;
  input [0:0]probe_in15;
  input [31:0]probe_in16;
  input [31:0]probe_in17;
  input [31:0]probe_in18;
  input [31:0]probe_in19;
  input [31:0]probe_in20;
  input [31:0]probe_in21;
  input [31:0]probe_in22;
  input [31:0]probe_in23;
  input [31:0]probe_in24;
  input [31:0]probe_in25;
  input [15:0]probe_in26;
  input [15:0]probe_in27;
  input [0:0]probe_in28;
  input [31:0]probe_in29;
  output [0:0]probe_out0;
  output [0:0]probe_out1;
endmodule
