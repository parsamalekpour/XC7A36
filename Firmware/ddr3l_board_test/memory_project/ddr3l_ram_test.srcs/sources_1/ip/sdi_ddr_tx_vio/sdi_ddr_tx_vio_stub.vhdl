-- Copyright 1986-2019 Xilinx, Inc. All Rights Reserved.
-- --------------------------------------------------------------------------------
-- Tool Version: Vivado v.2019.1 (win64) Build 2552052 Fri May 24 14:49:42 MDT 2019
-- Date        : Sat Dec 19 08:59:08 2026
-- Host        : ParsaMalekpour running 64-bit major release  (build 9200)
-- Command     : write_vhdl -force -mode synth_stub
--               d:/FPGA/ddr3l_board_test/memory_project/ddr3l_ram_test.srcs/sources_1/ip/sdi_ddr_tx_vio/sdi_ddr_tx_vio_stub.vhdl
-- Design      : sdi_ddr_tx_vio
-- Purpose     : Stub declaration of top-level module interface
-- Device      : xc7a35tcsg324-2
-- --------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity sdi_ddr_tx_vio is
  Port ( 
    clk : in STD_LOGIC;
    probe_in0 : in STD_LOGIC_VECTOR ( 31 downto 0 );
    probe_in1 : in STD_LOGIC_VECTOR ( 31 downto 0 );
    probe_in2 : in STD_LOGIC_VECTOR ( 31 downto 0 );
    probe_in3 : in STD_LOGIC_VECTOR ( 2 downto 0 );
    probe_in4 : in STD_LOGIC_VECTOR ( 9 downto 0 );
    probe_in5 : in STD_LOGIC_VECTOR ( 9 downto 0 );
    probe_in6 : in STD_LOGIC_VECTOR ( 47 downto 0 )
  );

end sdi_ddr_tx_vio;

architecture stub of sdi_ddr_tx_vio is
attribute syn_black_box : boolean;
attribute black_box_pad_pin : string;
attribute syn_black_box of stub : architecture is true;
attribute black_box_pad_pin of stub : architecture is "clk,probe_in0[31:0],probe_in1[31:0],probe_in2[31:0],probe_in3[2:0],probe_in4[9:0],probe_in5[9:0],probe_in6[47:0]";
attribute X_CORE_INFO : string;
attribute X_CORE_INFO of stub : architecture is "vio,Vivado 2019.1";
begin
end;
