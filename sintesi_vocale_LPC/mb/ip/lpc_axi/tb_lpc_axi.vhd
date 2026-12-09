-- tb_lpc_axi.vhd - testbench self-checking della periferica AXI4-Lite lpc_axi.
--  1) accoda via AXI tutte le voci FRASE(i) del package: ogni campione deve coincidere con
--     il modello bit-true (riferimento.txt); a fine frase STATO = non occupato, FIFO vuota,
--     256 posti liberi;
--  2) accoda 300 pause di fila: la FIFO deve segnalare "piena" e i posti liberi restare in 0..256;
--  3) durante il caso 2 scrive CTRL.stop: entro 10 cicli la periferica tace e la FIFO e' vuota.
--  4) guadagno: dopo il reset vale 2 (x4); CTRL con bit 15 lo cambia, lo stop no; con x8 la
--     frase satura senza avvolgersi. Sempre: campione_amp = sat16(campione * 2^g) e
--     audio_n = not audio.
-- CYC_PER_SAMPLE ridotto a 64 per simulare in fretta.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.lpc_rom_pkg.all;

entity tb_lpc_axi is
  generic (RIFERIMENTO : string := "riferimento.txt");
end entity;

architecture sim of tb_lpc_axi is
  constant A_CMD_LO : std_logic_vector(3 downto 0) := x"0";
  constant A_CMD_HI : std_logic_vector(3 downto 0) := x"4";
  constant A_STATO  : std_logic_vector(3 downto 0) := x"8";
  constant A_CTRL   : std_logic_vector(3 downto 0) := x"C";

  signal clk     : std_logic := '0';
  signal aresetn : std_logic := '0';
  signal awaddr, araddr   : std_logic_vector(3 downto 0) := (others => '0');
  signal awvalid, wvalid, bready, arvalid, rready : std_logic := '0';
  signal awready, wready, bvalid, arready, rvalid : std_logic;
  signal wdata, rdata : std_logic_vector(31 downto 0) := (others => '0');
  signal bresp, rresp : std_logic_vector(1 downto 0);
  signal audio, audio_n, busy, valido : std_logic;
  signal campione, campione_amp : signed(15 downto 0);
  signal g_atteso : integer range 0 to 3 := 2;
  signal in_reset : boolean := true;
  signal n_saturati, errori_amp : integer := 0;
  signal fine, frase_ok : boolean := false;
  signal errori_campioni, n_campioni : integer := 0;
begin
  dut : entity work.lpc_axi
    generic map (CYC_PER_SAMPLE => 64, LOG2_FIFO => 8)
    port map (
      s_axi_aclk => clk, s_axi_aresetn => aresetn,
      s_axi_awaddr => awaddr, s_axi_awprot => "000", s_axi_awvalid => awvalid, s_axi_awready => awready,
      s_axi_wdata => wdata, s_axi_wstrb => "1111", s_axi_wvalid => wvalid, s_axi_wready => wready,
      s_axi_bresp => bresp, s_axi_bvalid => bvalid, s_axi_bready => bready,
      s_axi_araddr => araddr, s_axi_arprot => "000", s_axi_arvalid => arvalid, s_axi_arready => arready,
      s_axi_rdata => rdata, s_axi_rresp => rresp, s_axi_rvalid => rvalid, s_axi_rready => rready,
      audio => audio, audio_n => audio_n, busy => busy, campione => campione,
      campione_amp => campione_amp, valido => valido);

  clk <= not clk after 10 ns when not fine;     -- 50 MHz

  -- controllo dei campioni della frase (caso 1), in parallelo alle transazioni AXI
  monitor : process
    file fr : text open read_mode is RIFERIMENTO;
    variable lr : line;
    variable atteso : integer;
  begin
    while not endfile(fr) loop
      wait until rising_edge(clk) and valido = '1';
      readline(fr, lr); read(lr, atteso);
      if to_integer(campione) /= atteso then
        if errori_campioni < 10 then
          report "campione " & integer'image(n_campioni) & ": VHDL " & integer'image(to_integer(campione))
                 & " atteso " & integer'image(atteso) severity warning;
        end if;
        errori_campioni <= errori_campioni + 1;
      end if;
      n_campioni <= n_campioni + 1;
    end loop;
    frase_ok <= true;
    wait;
  end process;

  -- controllo continuo del guadagno e dell'uscita differenziale
  amp : process
    variable x : integer;
  begin
    wait until rising_edge(clk);
    if not in_reset then
      x := to_integer(campione) * 2 ** g_atteso;
      if x > 32767 then x := 32767; n_saturati <= n_saturati + 1; end if;
      if x < -32768 then x := -32768; n_saturati <= n_saturati + 1; end if;
      if to_integer(campione_amp) /= x then
        if errori_amp < 5 then
          report "campione_amp " & integer'image(to_integer(campione_amp)) & " atteso "
                 & integer'image(x) severity warning;
        end if;
        errori_amp <= errori_amp + 1;
      end if;
      assert audio_n = not audio report "Errore: audio_n /= not audio" severity failure;
    end if;
  end process;

  principale : process
    variable stato : std_logic_vector(31 downto 0);
    variable fw : std_logic_vector(47 downto 0);
    variable vista_piena : boolean := false;
    variable liberi : integer;

    procedure axi_scrivi(addr : std_logic_vector(3 downto 0); dato : std_logic_vector(31 downto 0)) is
    begin
      awaddr <= addr; wdata <= dato; awvalid <= '1'; wvalid <= '1'; bready <= '1';
      loop
        wait until rising_edge(clk);
        if awready = '1' then awvalid <= '0'; end if;
        if wready = '1' then wvalid <= '0'; end if;
        exit when (awvalid = '0' or awready = '1') and (wvalid = '0' or wready = '1');
      end loop;
      while bvalid /= '1' loop wait until rising_edge(clk); end loop;
      wait until rising_edge(clk);
      bready <= '0';
    end procedure;

    procedure axi_leggi(addr : std_logic_vector(3 downto 0); dato : out std_logic_vector(31 downto 0)) is
    begin
      araddr <= addr; arvalid <= '1'; rready <= '1';
      loop
        wait until rising_edge(clk);
        if arready = '1' then arvalid <= '0'; end if;
        exit when rvalid = '1';
      end loop;
      dato := rdata;
      arvalid <= '0';
      wait until rising_edge(clk);
      rready <= '0';
    end procedure;

    procedure accoda(c : std_logic_vector(47 downto 0)) is
    begin
      axi_scrivi(A_CMD_LO, c(31 downto 0));
      axi_scrivi(A_CMD_HI, x"0000" & c(47 downto 32));
    end procedure;
  begin
    wait for 200 ns;
    wait until rising_edge(clk);
    aresetn <= '1';
    wait until rising_edge(clk);
    in_reset <= false;

    -- caso 1: frase obiettivo, bit-true
    for i in 0 to N_VOCI - 1 loop
      accoda(FRASE(i));
    end loop;
    while not frase_ok loop wait until rising_edge(clk); end loop;
    wait until rising_edge(clk) and busy = '0' for 2 ms;
    assert errori_campioni = 0
      report "Errore: " & integer'image(errori_campioni) & " campioni diversi su "
             & integer'image(n_campioni) severity failure;
    axi_leggi(A_STATO, stato);
    assert stato(0) = '0' report "Errore caso 1: STATO.busy dopo la frase" severity failure;
    assert stato(2) = '1' report "Errore caso 1: FIFO non vuota dopo la frase" severity failure;
    assert to_integer(unsigned(stato(24 downto 16))) = 256
      report "Errore caso 1: posti liberi " & integer'image(to_integer(unsigned(stato(24 downto 16))))
      severity failure;
    report "caso 1 ok: " & integer'image(n_campioni) & " campioni identici al modello bit-true";

    -- caso 2: 300 pause di fila (id 255, 1 frame)
    for i in 1 to 300 loop
      fw := x"FF01" & x"0000" & x"2000";
      accoda(fw);
      axi_leggi(A_STATO, stato);
      liberi := to_integer(unsigned(stato(24 downto 16)));
      assert liberi <= 256 report "Errore caso 2: posti liberi fuori scala" severity failure;
      if stato(1) = '1' then
        vista_piena := true;
        assert liberi = 0 report "Errore caso 2: piena ma posti liberi /= 0" severity failure;
      end if;
    end loop;
    assert vista_piena report "Errore caso 2: la FIFO non e' mai risultata piena" severity failure;
    report "caso 2 ok: FIFO piena segnalata";

    -- caso 3: stop
    axi_scrivi(A_CTRL, x"00000001");
    for i in 1 to 10 loop wait until rising_edge(clk); end loop;
    axi_leggi(A_STATO, stato);
    assert stato(0) = '0' report "Errore caso 3: ancora occupato dopo stop" severity failure;
    assert stato(2) = '1' report "Errore caso 3: FIFO non vuota dopo stop" severity failure;
    assert campione = 0 report "Errore caso 3: uscita non a zero dopo stop" severity failure;
    report "caso 3 ok: stop";

    -- caso 4: guadagno
    assert to_integer(unsigned(stato(29 downto 28))) = 2
      report "Errore caso 4: guadagno dopo il reset /= 2" severity failure;
    for g in 0 to 3 loop
      axi_scrivi(A_CTRL, std_logic_vector(to_unsigned(16#8000# + g * 256, 32)));
      g_atteso <= g;
      axi_leggi(A_STATO, stato);
      assert to_integer(unsigned(stato(29 downto 28))) = g
        report "Errore caso 4: STATO.guadagno /= " & integer'image(g) severity failure;
    end loop;
    axi_scrivi(A_CTRL, x"00000001");              -- stop: il guadagno resta 3
    axi_leggi(A_STATO, stato);
    assert to_integer(unsigned(stato(29 downto 28))) = 3
      report "Errore caso 4: lo stop ha cambiato il guadagno" severity failure;
    for i in 0 to N_VOCI - 1 loop
      accoda(FRASE(i));
    end loop;
    wait until rising_edge(clk) and busy = '0' for 50 ms;
    assert busy = '0' report "Errore caso 4: frase non finita" severity failure;
    assert errori_amp = 0
      report "Errore caso 4: " & integer'image(errori_amp) & " campioni amplificati errati" severity failure;
    assert n_saturati > 0 report "Errore caso 4: con x8 nessuna saturazione" severity failure;
    report "caso 4 ok: guadagno, saturazione (" & integer'image(n_saturati) & " cicli), audio_n";

    report "TEST SUPERATO lpc_axi" severity note;
    fine <= true;
    wait;
  end process;
end architecture;
