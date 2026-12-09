-- lpc_synth.vhd
-- Sintetizzatore vocale LPC allofonico: riceve la frase come stream di comandi allofonici
-- (da frase_rom nella versione RTL, dalla FIFO della periferica AXI con il MicroBlaze),
-- ricostruisce i frame LPC dalla tabella e genera un campione a 16 bit ogni
-- CYC_PER_SAMPLE cicli (12 MHz / 1500 = 8 kHz).
-- Comando: id 8 | n frame 8 | passo Q8 16 | periodo Q8 16  (id 255 = pausa).
-- Parte da solo quando arriva un comando; tace quando lo stream si esaurisce a fine voce.
-- Aritmetica intera identica al modello bit-true tools/modello_fisso.py.
--
-- Per campione (n = 0..79 nel frame da 10 ms, frac = n*819 ~ n/80 in Q16):
--   G = Gp + ((Gc-Gp)*frac >> 16)               k_m = kp + ((kc-kp)*frac >> 16)
--   impulso di pitch: fase += 256; se fase >= periodo -> impulso = SQRT_LUT(periodo)
--   rumore: LFSR di Galois a 16 bit (maschera B400) - 32768
--   eu = av*imp + (an*rumore >> 11);  e = sat24((G*eu) >> SH_E)
--   traliccio m = 10..1: f = f - (k_m*b(m-1) >> 15);  b(m) = b(m-1) + (k_m*f >> 15);  b(0) = f
--   de-enfasi: d = d + f - (d >> 4);  uscita = sat16(d >> SH_O)

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.lpc_rom_pkg.all;

entity lpc_synth is
  generic (
    CYC_PER_SAMPLE : positive := 1500        -- 12 MHz / 8 kHz
  );
  port (
    clk      : in  std_logic;
    rst      : in  std_logic;                -- sincrono, attivo alto
    cmd        : in  std_logic_vector(47 downto 0);  -- comando allofonico
    cmd_valido : in  std_logic;                      -- c'e' un comando da leggere
    cmd_preso  : out std_logic;                      -- impulso: comando letto
    busy     : out std_logic;                -- '1' mentre parla
    campione : out signed(15 downto 0);      -- ultimo campione (tenuto)
    valido   : out std_logic                 -- impulso a ogni nuovo campione
  );
end entity;

architecture rtl of lpc_synth is
  type k_arr is array (1 to 10) of signed(15 downto 0);
  type b_arr is array (0 to 10) of signed(23 downto 0);

  function sat(x : signed; w : natural) return signed is
    constant MAXV : signed(x'length - 1 downto 0) := resize(to_signed(2 ** (w - 1) - 1, w + 1), x'length);
    constant MINV : signed(x'length - 1 downto 0) := resize(to_signed(-(2 ** (w - 1)), w + 1), x'length);
  begin
    if x > MAXV then return to_signed(2 ** (w - 1) - 1, w);
    elsif x < MINV then return to_signed(-(2 ** (w - 1)), w);
    else return resize(x, w); end if;
  end function;

  type stato_t is (IDLE, VOCE, INDIRIZZO, LEGGI, DECODIFICA, ATTESA,
                   S_G, S_EU, S_E, S_K, S_F, S_B, S_D, AVANZA);
  signal st : stato_t := IDLE;

  -- voce di frase corrente
  signal vid    : unsigned(7 downto 0) := (others => '0');
  signal nfr    : unsigned(7 downto 0) := (others => '0');
  signal passo  : unsigned(15 downto 0) := (others => '0');
  signal per    : unsigned(15 downto 0) := (others => '0');
  signal j      : unsigned(7 downto 0) := (others => '0');
  signal n      : integer range 0 to 79 := 0;

  -- frame precedente e corrente
  signal kp, kc : k_arr := (others => (others => '0'));
  signal gp, gc : unsigned(15 downto 0) := (others => '0');
  signal av, an : unsigned(8 downto 0) := (others => '0');
  signal addr   : unsigned(10 downto 0) := (others => '0');
  signal tab_q  : frame_t := (others => '0');
  signal pausa  : std_logic := '0';

  -- datapath
  signal frac   : signed(16 downto 0) := (others => '0');
  signal g      : signed(17 downto 0) := (others => '0');
  signal imp    : unsigned(7 downto 0) := (others => '0');
  signal rum    : signed(16 downto 0) := (others => '0');
  signal eu     : signed(19 downto 0) := (others => '0');
  signal k      : signed(16 downto 0) := (others => '0');
  signal f      : signed(23 downto 0) := (others => '0');
  signal b      : b_arr := (others => (others => '0'));
  signal d      : signed(23 downto 0) := (others => '0');
  signal m      : integer range 1 to 10 := 10;
  signal fase   : unsigned(16 downto 0) := (others => '0');
  signal lfsr   : unsigned(15 downto 0) := x"ACE1";

  signal tick_c : integer range 0 to CYC_PER_SAMPLE - 1 := 0;
  signal tick   : std_logic := '0';
  signal parla  : std_logic := '0';
begin

  busy <= parla;

  -- base dei tempi a 8 kHz
  process (clk)
  begin
    if rising_edge(clk) then
      tick <= '0';
      if rst = '1' or parla = '0' then
        tick_c <= 0;
      elsif tick_c = CYC_PER_SAMPLE - 1 then
        tick_c <= 0; tick <= '1';
      else
        tick_c <= tick_c + 1;
      end if;
    end if;
  end process;

  -- ROM della tabella (BRAM): lettura registrata
  process (clk)
  begin
    if rising_edge(clk) then
      tab_q <= TAB(to_integer(addr));
    end if;
  end process;

  process (clk)
    variable idxw   : std_logic_vector(15 downto 0);
    variable fw     : std_logic_vector(47 downto 0);
    variable ofs    : unsigned(23 downto 0);
    variable len    : unsigned(4 downto 0);
    variable p34    : signed(33 downto 0);
    variable p36    : signed(37 downto 0);
    variable p42    : signed(41 downto 0);
    variable s26    : signed(25 downto 0);
    variable fase_n : unsigned(16 downto 0);
    variable lf     : unsigned(15 downto 0);
  begin
    if rising_edge(clk) then
      valido <= '0';
      cmd_preso <= '0';
      if rst = '1' then
        st <= IDLE; parla <= '0';
        campione <= (others => '0');
      else
        case st is
          when IDLE =>                              -- il primo comando avvia la frase
            if cmd_valido = '1' then
              parla <= '1';
              kp <= (others => (others => '0')); gp <= (others => '0');
              b <= (others => (others => '0')); d <= (others => '0');
              fase <= (others => '0'); lfsr <= x"ACE1";
              st <= VOCE;
            end if;

          when VOCE =>                              -- legge il comando corrente
            fw := cmd;
            cmd_preso <= '1';
            vid <= unsigned(fw(47 downto 40)); nfr <= unsigned(fw(39 downto 32));
            passo <= unsigned(fw(31 downto 16)); per <= unsigned(fw(15 downto 0));
            j <= (others => '0');
            st <= INDIRIZZO;

          when INDIRIZZO =>                         -- indirizzo del frame in tabella
            if vid = 255 then
              pausa <= '1';
            else
              pausa <= '0';
              idxw := IDX(to_integer(vid));
              len := unsigned(idxw(4 downto 0));
              ofs := shift_right(j * passo, 8);
              if ofs > resize(len - 1, 24) then ofs := resize(len - 1, 24); end if;
              addr <= unsigned(idxw(15 downto 5)) + resize(ofs, 11);
            end if;
            st <= LEGGI;

          when LEGGI =>                             -- latenza della BRAM
            st <= DECODIFICA;

          when DECODIFICA =>
            if pausa = '1' then
              kc <= (others => (others => '0')); gc <= (others => '0');
              av <= (others => '0'); an <= (others => '0');
            else
              for i in 1 to 10 loop
                kc(i) <= signed(tab_q(16 * i - 1 downto 16 * (i - 1)));
              end loop;
              gc <= unsigned(tab_q(175 downto 160));
              av <= unsigned(tab_q(184 downto 176));
              an <= unsigned(tab_q(193 downto 185));
            end if;
            n <= 0;
            st <= ATTESA;

          when ATTESA =>                            -- aspetta l'istante di campionamento
            if tick = '1' then
              frac <= to_signed(n * 819, 17);
              st <= S_G;
            end if;

          when S_G =>                               -- guadagno, pitch, rumore
            p34 := (signed('0' & gc) - signed('0' & gp)) * frac;
            g <= resize(signed('0' & gp), 18) + resize(shift_right(p34, 16), 18);
            fase_n := fase + 256;
            if fase_n >= resize(per, 17) then
              fase <= fase_n - resize(per, 17);
              imp <= unsigned(SQRT_LUT(to_integer(per(14 downto 8))));
            else
              fase <= fase_n;
              imp <= (others => '0');
            end if;
            lf := shift_right(lfsr, 1);
            if lfsr(0) = '1' then lf := lf xor x"B400"; end if;
            lfsr <= lf;
            rum <= signed('0' & lf) - 32768;
            st <= S_EU;

          when S_EU =>                              -- eccitazione Q12
            eu <= resize(signed('0' & av) * signed('0' & imp), 20)
                  + resize(shift_right(signed('0' & an) * rum, 11), 20);
            st <= S_E;

          when S_E =>
            p36 := resize(g * eu, 38);
            f <= sat(shift_right(p36, SH_E), 24);
            m <= 10;
            st <= S_K;

          when S_K =>                               -- coefficiente interpolato k_m
            p34 := resize((resize(kc(m), 17) - resize(kp(m), 17)) * frac, 34);
            k <= resize(kp(m), 17) + resize(shift_right(p34, 16), 17);
            st <= S_F;

          when S_F =>
            p42 := resize(k * b(m - 1), 42);
            f <= sat(resize(f, 42) - shift_right(p42, 15), 24);
            st <= S_B;

          when S_B =>
            p42 := resize(k * f, 42);
            b(m) <= sat(resize(b(m - 1), 42) + shift_right(p42, 15), 24);
            if m = 1 then
              st <= S_D;
            else
              m <= m - 1;
              st <= S_K;
            end if;

          when S_D =>                               -- de-enfasi e uscita
            b(0) <= f;
            s26 := resize(f, 26) + resize(d, 26) - resize(shift_right(d, 4), 26);
            d <= sat(s26, 24);
            campione <= sat(shift_right(sat(s26, 24), SH_O), 16);
            valido <= '1';
            st <= AVANZA;

          when AVANZA =>                            -- campione successivo / frame / voce
            if n /= 79 then
              n <= n + 1;
              st <= ATTESA;
            else
              kp <= kc; gp <= gc;
              if j + 1 /= nfr then
                j <= j + 1;
                st <= INDIRIZZO;
              elsif cmd_valido = '1' then
                st <= VOCE;
              else
                parla <= '0';
                st <= IDLE;
              end if;
            end if;
        end case;
      end if;
    end if;
  end process;

end architecture;
