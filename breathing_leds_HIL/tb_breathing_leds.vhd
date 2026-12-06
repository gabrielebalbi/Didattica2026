-- tb_breathing_leds.vhd
-- Testbench self-checking (con TICK_DIV ridotto per simulare in fretta).
-- Misura il duty di ogni uscita su ogni periodo PWM (256 cicli) e verifica:
--  * mai due LED accesi nello stesso periodo PWM
--  * ordine LED0 -> LED1 -> RGB blu -> LED0
--  * ogni LED arriva al massimo (duty >= 250/256) e torna a 0
--  * rosso e verde dell'RGB sempre spenti

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_breathing_leds is
end entity;

architecture sim of tb_breathing_leds is
  constant T_CLK : time := 83.333 ns;   -- 12 MHz
  constant DIV   : positive := 256;     -- un passo di luminosita' per periodo PWM
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal led : std_logic_vector(1 downto 0);
  signal r_n, g_n, b_n : std_logic;
  signal fine : boolean := false;
begin

  dut : entity work.breathing_leds
    generic map (TICK_DIV => DIV)
    port map (clk => clk, rst => rst, led => led, rgb_r_n => r_n, rgb_g_n => g_n, rgb_b_n => b_n);

  clk <= not clk after T_CLK / 2 when not fine;

  verifica : process
    type int3 is array (0 to 2) of integer;
    variable cnt      : int3;
    variable picco    : int3 := (others => 0);
    variable attivo   : integer;
    variable atteso   : integer := 0;      -- prossimo LED che deve accendersi
    variable ultimo   : integer := -1;     -- LED acceso nell'ultimo respiro
    variable respiri  : integer := 0;
  begin
    wait for 10 * T_CLK;
    wait until rising_edge(clk);
    rst <= '0';

    -- 4 respiri completi = LED0, LED1, RGB, di nuovo LED0
    while respiri < 4 loop
      cnt := (others => 0);
      for c in 1 to 256 loop
        wait until rising_edge(clk);
        if led(0) = '1' then cnt(0) := cnt(0) + 1; end if;
        if led(1) = '1' then cnt(1) := cnt(1) + 1; end if;
        if b_n = '0'    then cnt(2) := cnt(2) + 1; end if;
        assert r_n = '1' and g_n = '1' report "Errore: rosso/verde RGB accesi" severity failure;
      end loop;

      attivo := -1;
      for k in 0 to 2 loop
        if cnt(k) > 0 then
          assert attivo = -1 report "Errore: due LED accesi insieme" severity failure;
          attivo := k;
          if cnt(k) > picco(k) then picco(k) := cnt(k); end if;
        end if;
      end loop;

      if attivo /= -1 and attivo /= ultimo then        -- inizia un nuovo respiro
        assert attivo = atteso
          report "Errore: acceso LED " & integer'image(attivo) &
                 " invece di " & integer'image(atteso) severity failure;
        if ultimo /= -1 then
          assert picco(ultimo) >= 250
            report "Errore: LED " & integer'image(ultimo) & " non ha raggiunto il massimo ("
                   & integer'image(picco(ultimo)) & ")" severity failure;
          picco(ultimo) := 0;
        end if;
        report "respiro " & integer'image(respiri) & ": LED " & integer'image(attivo) severity note;
        ultimo  := attivo;
        atteso  := (attivo + 1) mod 3;
        respiri := respiri + 1;
      end if;
    end loop;

    report "TEST SUPERATO: sequenza LED0 -> LED1 -> RGB -> LED0, ogni LED al massimo" severity note;
    fine <= true;
    wait;
  end process;

end architecture;
