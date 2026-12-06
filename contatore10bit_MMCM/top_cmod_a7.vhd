-- top_cmod_a7.vhd
-- Top level per Digilent Cmod A7-35T (xc7a35tcpg236-1).
-- Il quarzo della scheda e' a 12 MHz: un MMCM ricava i 10 MHz per il contatore
--   VCO = 12 MHz * 50 / 1 = 600 MHz ; CLKOUT0 = 600 / 60 = 10 MHz
-- L'uscita a 64 bit del contatore resta interna; sui pin escono i 10 bit utili
-- (i 54 bit alti sono costanti a zero e la scheda non ha 64 I/O liberi).
--   q(0..9) -> pio26..pio35
--   pio36   -> clock 10 MHz riportato fuori (per l'oscilloscopio)
--   led(0)  -> MMCM agganciato (locked)
--   led(1)  -> bit 9 del conteggio (9,77 kHz: appare acceso a meta' intensita')
--   btn(0)  -> reset

library ieee;
use ieee.std_logic_1164.all;

library unisim;
use unisim.vcomponents.all;

entity top_cmod_a7 is
  port (
    sysclk  : in  std_logic;                     -- 12 MHz
    btn0    : in  std_logic;                     -- reset (attivo alto)
    cnt_out : out std_logic_vector(9 downto 0);  -- pio26..pio35
    clk_mon : out std_logic;                     -- pio36
    led     : out std_logic_vector(1 downto 0)
  );
end entity;

architecture rtl of top_cmod_a7 is
  signal clkfb, clkfb_buf  : std_logic;
  signal clk10_mmcm, clk10 : std_logic;
  signal locked            : std_logic;
  signal rst_meta, rst_s   : std_logic := '1';
  signal q                 : std_logic_vector(63 downto 0);
begin

  mmcm_i : MMCME2_BASE
    generic map (
      CLKIN1_PERIOD    => 83.333,   -- 12 MHz
      DIVCLK_DIVIDE    => 1,
      CLKFBOUT_MULT_F  => 50.0,     -- VCO 600 MHz
      CLKOUT0_DIVIDE_F => 60.0      -- 10 MHz
    )
    port map (
      CLKIN1   => sysclk,
      CLKFBIN  => clkfb_buf,
      CLKFBOUT => clkfb,
      CLKOUT0  => clk10_mmcm,
      LOCKED   => locked,
      PWRDWN   => '0',
      RST      => '0',
      CLKFBOUTB => open, CLKOUT0B => open, CLKOUT1 => open, CLKOUT1B => open,
      CLKOUT2  => open, CLKOUT2B => open, CLKOUT3 => open, CLKOUT3B => open,
      CLKOUT4  => open, CLKOUT5  => open, CLKOUT6 => open
    );

  bufg_fb  : BUFG port map (I => clkfb,      O => clkfb_buf);
  bufg_clk : BUFG port map (I => clk10_mmcm, O => clk10);

  -- reset sincronizzato sul dominio a 10 MHz: attivo finche' l'MMCM non aggancia
  process (clk10)
  begin
    if rising_edge(clk10) then
      rst_meta <= btn0 or not locked;
      rst_s    <= rst_meta;
    end if;
  end process;

  cnt_i : entity work.contatore10bit
    port map (clk => clk10, rst => rst_s, en => '1', q => q);

  cnt_out <= q(9 downto 0);

  -- clock riportato su un pin tramite ODDR (modo corretto per portare fuori un clock)
  oddr_i : ODDR
    generic map (DDR_CLK_EDGE => "SAME_EDGE")
    port map (Q => clk_mon, C => clk10, CE => '1', D1 => '1', D2 => '0', R => '0', S => '0');

  led(0) <= locked;
  led(1) <= q(9);

end architecture;
