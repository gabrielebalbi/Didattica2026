-- breathing_leds.vhd
-- Gioco di luci "breathing" per Cmod A7-35T: un LED alla volta si accende e si
-- spegne dolcemente, in sequenza LED0 -> LED1 -> LED RGB (blu) -> LED0 ...
--
-- Clock 12 MHz (quarzo della scheda). Per ogni LED:
--   salita 256 passi + discesa 256 passi + pausa 128 passi, un passo ogni TICK_DIV cicli.
--   Con TICK_DIV = 46875: salita 1 s, discesa 1 s, pausa 0,5 s -> ciclo completo 7,5 s.
-- Luminosita' -> duty con correzione gamma (duty = b^2/256): l'occhio percepisce la
-- luminosita' in modo circa logaritmico, cosi' il respiro sembra uniforme.
-- PWM a 8 bit: 12 MHz / 256 = 46,9 kHz, nessuno sfarfallio visibile.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity breathing_leds is
  generic (
    TICK_DIV : positive := 46875        -- cicli di clock per passo di luminosita'
  );
  port (
    clk     : in  std_logic;             -- 12 MHz
    rst     : in  std_logic;             -- reset sincrono, attivo alto
    led     : out std_logic_vector(1 downto 0);  -- LED verdi, attivi alti
    rgb_r_n : out std_logic;             -- LED RGB ad anodo comune: attivi BASSI
    rgb_g_n : out std_logic;
    rgb_b_n : out std_logic
  );
end entity;

architecture rtl of breathing_leds is
  type fase_t is (SALITA, DISCESA, PAUSA);
  signal fase    : fase_t := SALITA;
  signal idx     : integer range 0 to 2 := 0;           -- LED attivo
  signal tick_c  : integer range 0 to TICK_DIV - 1 := 0;
  signal tick    : std_logic := '0';
  signal bright  : unsigned(7 downto 0) := (others => '0');
  signal pausa_c : unsigned(6 downto 0) := (others => '0');
  signal duty    : unsigned(7 downto 0);
  signal pwm_c   : unsigned(7 downto 0) := (others => '0');
  signal pwm     : std_logic := '0';
begin

  -- base dei tempi: un impulso ogni TICK_DIV cicli
  process (clk)
  begin
    if rising_edge(clk) then
      tick <= '0';
      if rst = '1' then
        tick_c <= 0;
      elsif tick_c = TICK_DIV - 1 then
        tick_c <= 0;
        tick   <= '1';
      else
        tick_c <= tick_c + 1;
      end if;
    end if;
  end process;

  -- macchina a stati del respiro: salita, discesa, pausa, poi LED successivo
  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        fase <= SALITA; idx <= 0; bright <= (others => '0'); pausa_c <= (others => '0');
      elsif tick = '1' then
        case fase is
          when SALITA =>
            if bright = 255 then fase <= DISCESA;
            else bright <= bright + 1; end if;
          when DISCESA =>
            if bright = 0 then fase <= PAUSA; pausa_c <= (others => '0');
            else bright <= bright - 1; end if;
          when PAUSA =>
            if pausa_c = 127 then
              fase <= SALITA;
              if idx = 2 then idx <= 0; else idx <= idx + 1; end if;
            else
              pausa_c <= pausa_c + 1;
            end if;
        end case;
      end if;
    end if;
  end process;

  -- correzione gamma: duty = bright^2 / 256
  duty <= resize(shift_right(bright * bright, 8), 8);

  -- PWM a 8 bit
  process (clk)
  begin
    if rising_edge(clk) then
      pwm_c <= pwm_c + 1;
      if duty /= 0 and pwm_c < duty then pwm <= '1'; else pwm <= '0'; end if;
    end if;
  end process;

  -- instradamento sul LED attivo (gli altri restano spenti)
  led(0)  <= pwm when idx = 0 else '0';
  led(1)  <= pwm when idx = 1 else '0';
  rgb_b_n <= not pwm when idx = 2 else '1';
  rgb_r_n <= '1';
  rgb_g_n <= '1';

end architecture;
