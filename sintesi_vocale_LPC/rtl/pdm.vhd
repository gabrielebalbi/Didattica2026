-- pdm.vhd - modulatore sigma-delta del primo ordine (uscita a 1 bit, PDM).
-- Il campione a 16 bit con segno viene portato in binario offset (0 = 50% di "1");
-- l'accumulatore somma a ogni ciclo di clock e il riporto e' il bit d'uscita.
-- A 12 MHz il rumore di quantizzazione finisce sopra i MHz, fuori dalla banda dell'LM386.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity pdm is
  port (
    clk      : in  std_logic;
    campione : in  signed(15 downto 0);
    uscita   : out std_logic
  );
end entity;

architecture rtl of pdm is
  signal acc : unsigned(16 downto 0) := (others => '0');
begin
  process (clk)
    variable u : unsigned(15 downto 0);
  begin
    if rising_edge(clk) then
      u := unsigned(not campione(15) & std_logic_vector(campione(14 downto 0)));  -- +32768
      acc <= ('0' & acc(15 downto 0)) + ('0' & u);
      uscita <= acc(16);
    end if;
  end process;
end architecture;
