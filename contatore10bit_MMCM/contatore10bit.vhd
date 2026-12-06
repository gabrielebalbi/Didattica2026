-- contatore10bit.vhd
-- Contatore binario a 10 bit (0..1023, poi riparte da 0).
-- Clock di ingresso: 10 MHz (periodo 100 ns) -> un giro completo ogni 102,4 us.
-- Uscita su 64 bit: i 10 bit del conteggio sono nei bit bassi, i 54 bit alti valgono 0.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity contatore10bit is
  port (
    clk  : in  std_logic;                      -- 10 MHz
    rst  : in  std_logic;                      -- reset sincrono, attivo alto
    en   : in  std_logic;                      -- abilitazione conteggio
    q    : out std_logic_vector(63 downto 0)   -- conteggio esteso a 64 bit
  );
end entity;

architecture rtl of contatore10bit is
  signal cnt : unsigned(9 downto 0) := (others => '0');
begin

  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        cnt <= (others => '0');
      elsif en = '1' then
        cnt <= cnt + 1;                        -- 1023 + 1 torna a 0 da solo
      end if;
    end if;
  end process;

  q <= std_logic_vector(resize(cnt, 64));      -- estensione con zeri a 64 bit

end architecture;
