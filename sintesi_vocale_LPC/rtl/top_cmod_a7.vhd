-- top_cmod_a7.vhd - sintetizzatore vocale LPC allofonico su Cmod A7-35T
--   BTN0 = reset, BTN1 = pronuncia la frase (parla anche da sola all'accensione)
--   pio26 = uscita audio PDM verso l'ingresso IN del modulo LM386
--   LED0 = sta parlando, LED1 = acceso fisso (design caricato)

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity top_cmod_a7 is
  port (
    clk     : in  std_logic;                     -- 12 MHz
    btn     : in  std_logic_vector(1 downto 0);
    audio   : out std_logic;                     -- pio26
    led     : out std_logic_vector(1 downto 0);
    rgb_r_n : out std_logic;
    rgb_g_n : out std_logic;
    rgb_b_n : out std_logic
  );
end entity;

architecture rtl of top_cmod_a7 is
  signal b0_s, b1_s : std_logic_vector(1 downto 0) := (others => '0');
  signal b1_d       : std_logic := '0';
  signal rst        : std_logic;
  signal start      : std_logic := '0';
  signal avvio      : unsigned(23 downto 0) := (others => '0');   -- ~1,4 s dopo l'accensione
  signal busy       : std_logic;
  signal campione   : signed(15 downto 0);
  signal cmd        : std_logic_vector(47 downto 0);
  signal cmd_valido : std_logic;
  signal cmd_preso  : std_logic;
begin
  process (clk)
  begin
    if rising_edge(clk) then
      b0_s <= b0_s(0) & btn(0);
      b1_s <= b1_s(0) & btn(1);
      b1_d <= b1_s(1);
      start <= '0';
      if b1_s(1) = '1' and b1_d = '0' then start <= '1'; end if;   -- fronte di BTN1
      if avvio /= x"FFFFFF" then
        avvio <= avvio + 1;
        if avvio = x"FFFFFE" then start <= '1'; end if;            -- prima frase automatica
      end if;
    end if;
  end process;
  rst <= b0_s(1);

  -- la frase fissa in ROM diventa uno stream di comandi allofonici
  src : entity work.frase_rom
    port map (clk => clk, rst => rst, start => start, cmd => cmd,
              cmd_valido => cmd_valido, cmd_preso => cmd_preso);

  synth : entity work.lpc_synth
    port map (clk => clk, rst => rst, cmd => cmd, cmd_valido => cmd_valido,
              cmd_preso => cmd_preso, busy => busy, campione => campione, valido => open);

  mod_pdm : entity work.pdm
    port map (clk => clk, campione => campione, uscita => audio);

  led(0)  <= busy;
  led(1)  <= '1';
  rgb_r_n <= '1'; rgb_g_n <= '1'; rgb_b_n <= '1';
end architecture;
