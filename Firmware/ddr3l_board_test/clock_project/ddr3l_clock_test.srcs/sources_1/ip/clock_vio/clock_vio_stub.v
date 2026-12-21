// Copyright 1986-2019 Xilinx, Inc. All Rights Reserved.
// --------------------------------------------------------------------------------
// Tool Version: Vivado v.2019.1 (win64) Build 2552052 Fri May 24 14:49:42 MDT 2019
// Date        : Sat Dec 19 06:47:34 2026
// Host        : ParsaMalekpour running 64-bit major release  (build 9200)
// Command     : write_verilog -force -mode synth_stub
//               d:/FPGA/ddr3l_board_test/clock_project/ddr3l_clock_test.srcs/sources_1/ip/clock_vio/clock_vio_stub.v
// Design      : clock_vio
// Purpose     : Stub declaration of top-level module interface
// Device      : xc7a35tcsg324-2
// --------------------------------------------------------------------------------

// This empty module with port declaration file causes synthesis tools to infer a black box for IP.
// The synthesis directives are for Synopsys Synplify support to prevent IO buffer insertion.
// Please paste the declaration into a Verilog source file or add the file as an additional source.
(* X_CORE_INFO = "vio,Vivado 2019.1" *)
module clock_vio(clk, probe_in0, probe_in1, probe_in2, probe_in3)
/* synthesis syn_black_box black_box_pad_pin="clk,probe_in0[23:0],probe_in1[23:0],probe_in2[0:0],probe_in3[0:0]" */;
  input clk;
  input [23:0]probe_in0;
  input [23:0]probe_in1;
  input [0:0]probe_in2;
  input [0:0]probe_in3;
endmodule
