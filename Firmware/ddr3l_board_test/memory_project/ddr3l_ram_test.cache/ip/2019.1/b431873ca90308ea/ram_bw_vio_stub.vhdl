-- Copyright 1986-2019 Xilinx, Inc. All Rights Reserved.
-- --------------------------------------------------------------------------------
-- Tool Version: Vivado v.2019.1 (win64) Build 2552052 Fri May 24 14:49:42 MDT 2019
-- Date        : Sat Dec 19 08:17:39 2026
-- Host        : ParsaMalekpour running 64-bit major release  (build 9200)
-- Command     : write_vhdl -force -mode synth_stub -rename_top decalper_eb_ot_sdeen_pot_pi_dehcac_xnilix -prefix
--               decalper_eb_ot_sdeen_pot_pi_dehcac_xnilix_ ram_bw_vio_stub.vhdl
-- Design      : ram_bw_vio
-- Purpose     : Stub declaration of top-level module interface
-- Device      : xc7a35tcsg324-2
-- --------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity decalper_eb_ot_sdeen_pot_pi_dehcac_xnilix is
  Port ( 
    clk : in STD_LOGIC;
    probe_in0 : in STD_LOGIC_VECTOR ( 2 downto 0 );
    probe_in1 : in STD_LOGIC_VECTOR ( 31 downto 0 );
    probe_in2 : in STD_LOGIC_VECTOR ( 39 downto 0 );
    probe_in3 : in STD_LOGIC_VECTOR ( 39 downto 0 );
    probe_in4 : in STD_LOGIC_VECTOR ( 39 downto 0 );
    probe_in5 : in STD_LOGIC_VECTOR ( 39 downto 0 );
    probe_in6 : in STD_LOGIC_VECTOR ( 26 downto 0 );
    probe_in7 : in STD_LOGIC_VECTOR ( 26 downto 0 );
    probe_in8 : in STD_LOGIC_VECTOR ( 3 downto 0 );
    probe_in9 : in STD_LOGIC_VECTOR ( 28 downto 0 );
    probe_in10 : in STD_LOGIC_VECTOR ( 63 downto 0 );
    probe_in11 : in STD_LOGIC_VECTOR ( 63 downto 0 );
    probe_in12 : in STD_LOGIC_VECTOR ( 26 downto 0 );
    probe_in13 : in STD_LOGIC_VECTOR ( 0 to 0 );
    probe_in14 : in STD_LOGIC_VECTOR ( 6 downto 0 )
  );

end decalper_eb_ot_sdeen_pot_pi_dehcac_xnilix;

architecture stub of decalper_eb_ot_sdeen_pot_pi_dehcac_xnilix is
attribute syn_black_box : boolean;
attribute black_box_pad_pin : string;
attribute syn_black_box of stub : architecture is true;
attribute black_box_pad_pin of stub : architecture is "clk,probe_in0[2:0],probe_in1[31:0],probe_in2[39:0],probe_in3[39:0],probe_in4[39:0],probe_in5[39:0],probe_in6[26:0],probe_in7[26:0],probe_in8[3:0],probe_in9[28:0],probe_in10[63:0],probe_in11[63:0],probe_in12[26:0],probe_in13[0:0],probe_in14[6:0]";
attribute X_CORE_INFO : string;
attribute X_CORE_INFO of stub : architecture is "vio,Vivado 2019.1";
begin
end;
