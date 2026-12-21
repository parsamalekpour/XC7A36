// Copyright 1986-2019 Xilinx, Inc. All Rights Reserved.
// --------------------------------------------------------------------------------
// Tool Version: Vivado v.2019.1 (win64) Build 2552052 Fri May 24 14:49:42 MDT 2019
// Date        : Sat Dec 19 08:59:11 2026
// Host        : ParsaMalekpour running 64-bit major release  (build 9200)
// Command     : write_verilog -force -mode synth_stub -rename_top decalper_eb_ot_sdeen_pot_pi_dehcac_xnilix -prefix
//               decalper_eb_ot_sdeen_pot_pi_dehcac_xnilix_ sdi_ddr_mem_vio_stub.v
// Design      : sdi_ddr_mem_vio
// Purpose     : Stub declaration of top-level module interface
// Device      : xc7a35tcsg324-2
// --------------------------------------------------------------------------------

// This empty module with port declaration file causes synthesis tools to infer a black box for IP.
// The synthesis directives are for Synopsys Synplify support to prevent IO buffer insertion.
// Please paste the declaration into a Verilog source file or add the file as an additional source.
(* X_CORE_INFO = "vio,Vivado 2019.1" *)
module decalper_eb_ot_sdeen_pot_pi_dehcac_xnilix(clk, probe_in0, probe_in1, probe_in2, probe_in3, 
  probe_in4, probe_in5, probe_in6, probe_in7, probe_in8, probe_in9, probe_in10)
/* synthesis syn_black_box black_box_pad_pin="clk,probe_in0[2:0],probe_in1[18:0],probe_in2[18:0],probe_in3[31:0],probe_in4[47:0],probe_in5[3:0],probe_in6[28:0],probe_in7[63:0],probe_in8[63:0],probe_in9[6:0],probe_in10[9:0]" */;
  input clk;
  input [2:0]probe_in0;
  input [18:0]probe_in1;
  input [18:0]probe_in2;
  input [31:0]probe_in3;
  input [47:0]probe_in4;
  input [3:0]probe_in5;
  input [28:0]probe_in6;
  input [63:0]probe_in7;
  input [63:0]probe_in8;
  input [6:0]probe_in9;
  input [9:0]probe_in10;
endmodule
