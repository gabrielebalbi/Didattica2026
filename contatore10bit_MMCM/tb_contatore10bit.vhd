-- tb_contatore10bit.vhd
-- Testbench: clock a 10 MHz, verifica conteggio, wrap-around a 1023->0 e reset.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_contatore10bit is
end entity;

architecture sim of tb_contatore10bit is
  constant T_CLK : time := 100 ns;             -- 10 MHz
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal en  : std_logic := '0';
  signal q   : std_logic_vector(63 downto 0);
  signal fine : boolean := false;
begin

  dut : entity work.contatore10bit
    port map (clk => clk, rst => rst, en => en, q => q);

  clk <= not clk after T_CLK / 2 when not fine;

  stimoli : process
  begin
    -- reset per 2 cicli
    wait until rising_edge(clk);
    wait until rising_edge(clk);
    rst <= '0';
    en  <= '1';

    -- dopo il reset il conteggio deve valere 0
    wait for 1 ns;
    assert unsigned(q) = 0 report "Errore: q /= 0 dopo il reset" severity failure;

    -- 1024 fronti: il contatore deve fare un giro completo e tornare a 0
    for i in 1 to 1024 loop
      wait until rising_edge(clk);
      wait for 1 ns;
      assert unsigned(q) = to_unsigned(i mod 1024, 64)
        report "Errore al passo " & integer'image(i) &
               ": q = " & integer'image(to_integer(unsigned(q(31 downto 0))))
        severity failure;
      assert q(63 downto 10) = (63 downto 10 => '0')
        report "Errore: bit alti non nulli" severity failure;
    end loop;

    -- ancora 5 conteggi, poi en = 0: il conteggio deve fermarsi a 5
    for i in 1 to 5 loop
      wait until rising_edge(clk);
    end loop;
    wait for 1 ns;
    en <= '0';
    wait until rising_edge(clk);
    wait until rising_edge(clk);
    wait for 1 ns;
    assert unsigned(q) = 5 report "Errore: con en=0 il conteggio non si ferma" severity failure;

    -- reset sincrono
    rst <= '1';
    wait until rising_edge(clk);
    wait for 1 ns;
    assert unsigned(q) = 0 report "Errore: reset non funziona" severity failure;

    report "TEST SUPERATO: giro completo 0..1023 in " &
           time'image(1024 * T_CLK) severity note;
    fine <= true;
    wait;
  end process;

end architecture;
