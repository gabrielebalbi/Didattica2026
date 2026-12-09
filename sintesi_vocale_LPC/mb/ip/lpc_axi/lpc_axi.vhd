-- lpc_axi.vhd - periferica AXI4-Lite del sintetizzatore vocale LPC per il MicroBlaze.
--
-- Il processore accoda comandi allofonici in una FIFO; il sintetizzatore (lpc_synth) li
-- pronuncia uno dopo l'altro e il modulatore PDM porta l'audio sul pin.
--
-- Registri (indirizzi in byte):
--   0x0 CMD_LO (W)  passo Q8 (31..16) | periodo di pitch Q8 (15..0)
--   0x4 CMD_HI (W)  id variante (15..8, 255 = pausa) | numero di frame (7..0)
--                   la scrittura accoda il comando {CMD_HI, CMD_LO}; ignorata se la FIFO e' piena
--   0x8 STATO  (R)  bit 0 occupato (parla o FIFO non vuota), bit 1 FIFO piena, bit 2 FIFO vuota,
--                   bit 24..16 posti liberi nella FIFO, bit 29..28 guadagno
--   0xC CTRL   (W)  bit 0 stop: svuota la FIFO e zittisce subito il sintetizzatore
--                   bit 15 = 1: imposta il guadagno ai bit 9..8 (0..3 = x1, x2, x4, x8; dopo il
--                   reset x4). Il campione amplificato satura a 16 bit invece di avvolgersi.
--
-- Uscite audio: audio (PDM) e audio_n (il suo complemento). Un buzzer o altoparlante tra
-- audio e audio_n vede il doppio dell'escursione (+6 dB) rispetto a audio verso massa.
--
-- Top in VHDL-93 (richiesto per l'uso come "module reference" nel block design).

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity lpc_axi is
  generic (
    CYC_PER_SAMPLE : positive := 6250;   -- f_clk / 8 kHz (50 MHz / 8 kHz)
    LOG2_FIFO      : positive := 8       -- FIFO da 2^8 = 256 comandi
  );
  port (
    s_axi_aclk    : in  std_logic;
    s_axi_aresetn : in  std_logic;
    s_axi_awaddr  : in  std_logic_vector(3 downto 0);
    s_axi_awprot  : in  std_logic_vector(2 downto 0);
    s_axi_awvalid : in  std_logic;
    s_axi_awready : out std_logic;
    s_axi_wdata   : in  std_logic_vector(31 downto 0);
    s_axi_wstrb   : in  std_logic_vector(3 downto 0);
    s_axi_wvalid  : in  std_logic;
    s_axi_wready  : out std_logic;
    s_axi_bresp   : out std_logic_vector(1 downto 0);
    s_axi_bvalid  : out std_logic;
    s_axi_bready  : in  std_logic;
    s_axi_araddr  : in  std_logic_vector(3 downto 0);
    s_axi_arprot  : in  std_logic_vector(2 downto 0);
    s_axi_arvalid : in  std_logic;
    s_axi_arready : out std_logic;
    s_axi_rdata   : out std_logic_vector(31 downto 0);
    s_axi_rresp   : out std_logic_vector(1 downto 0);
    s_axi_rvalid  : out std_logic;
    s_axi_rready  : in  std_logic;
    audio         : out std_logic;              -- PDM verso l'LM386 o il buzzer
    audio_n       : out std_logic;              -- PDM invertito (pilotaggio differenziale)
    busy          : out std_logic;              -- sta parlando (per un LED)
    campione      : out signed(15 downto 0);    -- solo per il testbench
    campione_amp  : out signed(15 downto 0);    -- solo per il testbench (dopo il guadagno)
    valido        : out std_logic               -- solo per il testbench
  );
end entity;

architecture rtl of lpc_axi is
  attribute X_INTERFACE_INFO : string;
  attribute X_INTERFACE_PARAMETER : string;
  attribute X_INTERFACE_INFO of s_axi_aclk : signal is "xilinx.com:signal:clock:1.0 s_axi_aclk CLK";
  attribute X_INTERFACE_PARAMETER of s_axi_aclk : signal is
    "ASSOCIATED_BUSIF s_axi, ASSOCIATED_RESET s_axi_aresetn";
  attribute X_INTERFACE_INFO of s_axi_aresetn : signal is "xilinx.com:signal:reset:1.0 s_axi_aresetn RST";
  attribute X_INTERFACE_PARAMETER of s_axi_aresetn : signal is "POLARITY ACTIVE_LOW";

  constant PROF : natural := 2 ** LOG2_FIFO;

  -- FIFO dei comandi (RAM distribuita, lettura combinatoria)
  type mem_t is array (0 to PROF - 1) of std_logic_vector(47 downto 0);
  signal mem    : mem_t;
  signal wr, rd : unsigned(LOG2_FIFO - 1 downto 0) := (others => '0');
  signal cnt    : integer range 0 to PROF := 0;

  -- interfaccia AXI
  signal aw_ok, w_ok, b_v, ar_ok, r_v : std_logic := '0';
  signal rdata_r : std_logic_vector(31 downto 0) := (others => '0');
  signal cmd_lo  : std_logic_vector(31 downto 0) := (others => '0');

  -- sintetizzatore
  signal rst_sint   : std_logic;
  signal stop_r     : std_logic := '0';
  signal cmd_valido : std_logic;
  signal cmd_testa  : std_logic_vector(47 downto 0);   -- comando in testa alla FIFO
  signal cmd_preso  : std_logic;
  signal sint_busy  : std_logic;
  signal camp       : signed(15 downto 0);
  signal guadagno   : unsigned(1 downto 0) := "10";        -- x4
  signal amp        : signed(15 downto 0);
  signal pdm_out    : std_logic;
  signal occupato, piena, vuota : std_logic;
begin
  piena    <= '1' when cnt = PROF else '0';
  vuota    <= '1' when cnt = 0 else '0';
  occupato <= sint_busy or not vuota;

  -- scrittura: indirizzo e dato accettati insieme, poi la risposta B
  s_axi_awready <= aw_ok;
  s_axi_wready  <= w_ok;
  s_axi_bvalid  <= b_v;
  s_axi_bresp   <= "00";
  s_axi_arready <= ar_ok;
  s_axi_rvalid  <= r_v;
  s_axi_rresp   <= "00";
  s_axi_rdata   <= rdata_r;

  process (s_axi_aclk)
    variable scrivi, leggi : boolean;
  begin
    if rising_edge(s_axi_aclk) then
      aw_ok  <= '0'; w_ok <= '0'; ar_ok <= '0';
      stop_r <= '0';
      if s_axi_aresetn = '0' then
        b_v <= '0'; r_v <= '0';
        guadagno <= "10";
        wr <= (others => '0'); rd <= (others => '0'); cnt <= 0;
      else
        scrivi := false;
        -- canale di scrittura
        if s_axi_awvalid = '1' and s_axi_wvalid = '1' and aw_ok = '0' and b_v = '0' then
          aw_ok <= '1'; w_ok <= '1'; b_v <= '1';
          case s_axi_awaddr(3 downto 2) is
            when "00" => cmd_lo <= s_axi_wdata;
            when "01" =>
              if piena = '0' then
                mem(to_integer(wr)) <= s_axi_wdata(15 downto 0) & cmd_lo;
                scrivi := true;
              end if;
            when "11" =>
              stop_r <= s_axi_wdata(0);
              if s_axi_wdata(15) = '1' then
                guadagno <= unsigned(s_axi_wdata(9 downto 8));
              end if;
            when others => null;
          end case;
        end if;
        if b_v = '1' and s_axi_bready = '1' then
          b_v <= '0';
        end if;
        -- canale di lettura
        if s_axi_arvalid = '1' and ar_ok = '0' and r_v = '0' then
          ar_ok <= '1'; r_v <= '1';
          if s_axi_araddr(3 downto 2) = "10" then
            rdata_r <= (others => '0');
            rdata_r(0) <= occupato;
            rdata_r(1) <= piena;
            rdata_r(2) <= vuota;
            rdata_r(16 + LOG2_FIFO downto 16) <= std_logic_vector(to_unsigned(PROF - cnt, LOG2_FIFO + 1));
            rdata_r(29 downto 28) <= std_logic_vector(guadagno);
          else
            rdata_r <= (others => '0');
          end if;
        end if;
        if r_v = '1' and s_axi_rready = '1' then
          r_v <= '0';
        end if;
        -- puntatori della FIFO
        leggi := cmd_preso = '1' and vuota = '0';
        if stop_r = '1' then
          wr <= (others => '0'); rd <= (others => '0'); cnt <= 0;
        else
          if scrivi then wr <= wr + 1; end if;
          if leggi then rd <= rd + 1; end if;
          if scrivi and not leggi then cnt <= cnt + 1;
          elsif leggi and not scrivi then cnt <= cnt - 1; end if;
        end if;
      end if;
    end if;
  end process;

  -- sintetizzatore e modulatore
  cmd_valido <= not vuota;
  cmd_testa  <= mem(to_integer(rd));
  rst_sint   <= (not s_axi_aresetn) or stop_r;

  sint : entity work.lpc_synth
    generic map (CYC_PER_SAMPLE => CYC_PER_SAMPLE)
    port map (clk => s_axi_aclk, rst => rst_sint, cmd => cmd_testa,
              cmd_valido => cmd_valido, cmd_preso => cmd_preso, busy => sint_busy,
              campione => camp, valido => valido);

  -- guadagno 2^g con saturazione a 16 bit
  process (camp, guadagno)
    variable x : signed(18 downto 0);
  begin
    x := shift_left(resize(camp, 19), to_integer(guadagno));
    if x > 32767 then
      amp <= to_signed(32767, 16);
    elsif x < -32768 then
      amp <= to_signed(-32768, 16);
    else
      amp <= resize(x, 16);
    end if;
  end process;

  mod_pdm : entity work.pdm
    port map (clk => s_axi_aclk, campione => amp, uscita => pdm_out);

  audio        <= pdm_out;
  audio_n      <= not pdm_out;
  busy         <= occupato;
  campione     <= camp;
  campione_amp <= amp;
end architecture;
