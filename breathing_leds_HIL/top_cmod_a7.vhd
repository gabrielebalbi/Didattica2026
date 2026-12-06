-- top_cmod_a7.vhd - top level breathing_leds per Cmod A7-35T
-- Il pulsante BTN0 (asincrono) passa da un sincronizzatore a 2 FF e fa da reset.

library ieee;
use ieee.std_logic_1164.all;

entity top_cmod_a7 is
  port (
    clk     : in  std_logic;                     -- 12 MHz
    btn0    : in  std_logic;
    led     : out std_logic_vector(1 downto 0);
    rgb_r_n : out std_logic;
    rgb_g_n : out std_logic;
    rgb_b_n : out std_logic
  );
end entity;

architecture rtl of top_cmod_a7 is
  signal s1, s2 : std_logic := '1';
begin
  process (clk)
  begin
    if rising_edge(clk) then
      s1 <= btn0;
      s2 <= s1;
    end if;
  end process;

  core : entity work.breathing_leds
    port map (clk => clk, rst => s2, led => led,
              rgb_r_n => rgb_r_n, rgb_g_n => rgb_g_n, rgb_b_n => rgb_b_n);
end architecture;
