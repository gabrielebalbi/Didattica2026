-- frase_rom.vhd - sorgente di comandi allofonici per la versione RTL pura:
-- su start presenta in sequenza le voci FRASE(0..N_VOCI-1) del package generato,
-- con lo stesso protocollo della FIFO della periferica AXI:
--   cmd_valido = '1' quando cmd e' valido; il sintetizzatore alza cmd_preso per un ciclo
--   quando lo ha letto, e si passa alla voce successiva.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.lpc_rom_pkg.all;

entity frase_rom is
  port (
    clk        : in  std_logic;
    rst        : in  std_logic;                     -- sincrono, attivo alto
    start      : in  std_logic;                     -- impulso: ricomincia la frase
    cmd        : out std_logic_vector(47 downto 0); -- id 8 | n frame 8 | passo 16 | periodo 16
    cmd_valido : out std_logic;
    cmd_preso  : in  std_logic
  );
end entity;

architecture rtl of frase_rom is
  signal i      : integer range 0 to N_VOCI - 1 := 0;
  signal attivo : std_logic := '0';
begin
  cmd        <= FRASE(i);
  cmd_valido <= attivo;

  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        i <= 0; attivo <= '0';
      elsif start = '1' then
        i <= 0; attivo <= '1';
      elsif cmd_preso = '1' and attivo = '1' then
        if i = N_VOCI - 1 then
          attivo <= '0';                            -- frase finita
        else
          i <= i + 1;
        end if;
      end if;
    end if;
  end process;
end architecture;
