// Copyright 1986-2019 Xilinx, Inc. All Rights Reserved.
// --------------------------------------------------------------------------------
// Tool Version: Vivado v.2019.1 (win64) Build 2552052 Fri May 24 14:49:42 MDT 2019
// Date        : Sat Dec 19 15:02:24 2026
// Host        : ParsaMalekpour running 64-bit major release  (build 9200)
// Command     : write_verilog -force -mode synth_stub -rename_top decalper_eb_ot_sdeen_pot_pi_dehcac_xnilix -prefix
//               decalper_eb_ot_sdeen_pot_pi_dehcac_xnilix_ sdi_rx_capture_vio_stub.v
// Design      : sdi_rx_capture_vio
// Purpose     : Stub declaration of top-level module interface
// Device      : xc7a35tcsg324-2
// --------------------------------------------------------------------------------

// This empty module with port declaration file causes synthesis tools to infer a black box for IP.
// The synthesis directives are for Synopsys Synplify support to prevent IO buffer insertion.
// Please paste the declaration into a Verilog source file or add the file as an additional source.
(* X_CORE_INFO = "vio,Vivado 2019.1" *)
module decalper_eb_ot_sdeen_pot_pi_dehcac_xnilix(clk, probe_in0, probe_in1, probe_in2, probe_in3, 
  probe_in4, probe_in5, probe_in6, probe_in7, probe_in8, probe_in9, probe_in10, probe_in11, 
  probe_in12, probe_in13, probe_in14, probe_in15)
/* synthesis syn_black_box black_box_pad_pin="clk,probe_in0[3:0],probe_in1[31:0],probe_in2[31:0],probe_in3[31:0],probe_in4[31:0],probe_in5[31:0],probe_in6[3:0],probe_in7[18:0],probe_in8[18:0],probe_in9[63:0],probe_in10[63:0],probe_in11[0:0],probe_in12[9:0],probe_in13[6:0],probe_in14[0:0],probe_in15[0:0]" */;
  input clk;
  input [3:0]probe_in0;
  input [31:0]probe_in1;
  input [31:0]probe_in2;
  input [31:0]probe_in3;
  input [31:0]probe_in4;
  input [31:0]probe_in5;
  input [3:0]probe_in6;
  input [18:0]probe_in7;
  input [18:0]probe_in8;
  input [63:0]probe_in9;
  input [63:0]probe_in10;
  input [0:0]probe_in11;
  input [9:0]probe_in12;
  input [6:0]probe_in13;
  input [0:0]probe_in14;
  input [0:0]probe_in15;
endmodule
