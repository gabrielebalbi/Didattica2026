-- tb_lpc_synth.vhd - testbench self-checking: confronta ogni campione del sintetizzatore VHDL
-- con il modello bit-true Python (build/fisso/riferimento.txt). Deve coincidere bit per bit.
-- CYC_PER_SAMPLE ridotto a 64 per simulare in fretta (il calcolo di un campione ne usa ~40).

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.lpc_rom_pkg.all;

entity tb_lpc_synth is
  generic (RIFERIMENTO : string := "riferimento.txt"; USCITA : string := "uscita_vhdl.txt");
end entity;

architecture sim of tb_lpc_synth is
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal start, busy, valido : std_logic := '0';
  signal cmd : std_logic_vector(47 downto 0);
  signal cmd_valido, cmd_preso : std_logic;
  signal campione : signed(15 downto 0);
  signal fine : boolean := false;
begin
  -- la frase arriva come stream di comandi dalla ROM FRASE
  src : entity work.frase_rom
    port map (clk => clk, rst => rst, start => start, cmd => cmd,
              cmd_valido => cmd_valido, cmd_preso => cmd_preso);

  dut : entity work.lpc_synth
    generic map (CYC_PER_SAMPLE => 64)
    port map (clk => clk, rst => rst, cmd => cmd, cmd_valido => cmd_valido,
              cmd_preso => cmd_preso, busy => busy, campione => campione, valido => valido);

  clk <= not clk after 41.667 ns when not fine;

  process
    file fr : text open read_mode is RIFERIMENTO;
    file fo : text open write_mode is USCITA;
    variable lr, lo : line;
    variable atteso : integer;
    variable n, errori : integer := 0;
  begin
    wait for 200 ns;
    wait until rising_edge(clk);
    rst <= '0';
    wait until rising_edge(clk);
    start <= '1';
    wait until rising_edge(clk);
    start <= '0';
    while not endfile(fr) loop
      wait until rising_edge(clk) and valido = '1';
      readline(fr, lr); read(lr, atteso);
      write(lo, to_integer(campione)); writeline(fo, lo);
      if to_integer(campione) /= atteso then
        if errori < 10 then
          report "campione " & integer'image(n) & ": VHDL " & integer'image(to_integer(campione))
                 & " atteso " & integer'image(atteso) severity warning;
        end if;
        errori := errori + 1;
      end if;
      n := n + 1;
    end loop;
    wait until rising_edge(clk) and busy = '0' for 100 us;
    assert busy = '0' report "Errore: il sintetizzatore non ha finito la frase" severity failure;
    assert errori = 0
      report "Errore: " & integer'image(errori) & " campioni diversi su " & integer'image(n) severity failure;
    report "TEST SUPERATO: " & integer'image(n) & " campioni identici al modello bit-true" severity note;
    fine <= true;
    wait;
  end process;
end architecture;
