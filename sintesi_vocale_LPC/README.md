# sintesi_vocale_LPC

Sintetizzatore vocale **LPC allofonico** italiano in puro RTL sul **Cmod A7-35T** (Vivado **2020.2**).
All'accensione (e a ogni pressione di BTN1) dice:

> *"Buongiorno dottor Pesse, le va una partita a scacchi?"*

L'audio esce in **PDM** su un pin del Cmod e pilota un modulo amplificatore **LM386**.

Due versioni:
- **RTL puro** (radice della cartella): la frase è in ROM, BTN1 la fa ripetere.
- **MicroBlaze** (cartella [`mb/`](#versione-microblaze-mb)): il testo scritto sulla UART, comprese
  le risposte digitate dall'utente, viene convertito in allofoni in C e pronunciato dal
  sintetizzatore, che diventa una periferica AXI.

## Come funziona

Modello **sorgente-filtro** della voce, lo stesso dei vecchi chip parlanti:

```
 impulsi a f0 (vocali, m, n, l…) ─┐
                                  ├─► × guadagno ─► traliccio LPC 10 stadi ─► de-enfasi ─► PDM ─► LM386
 rumore LFSR (s, f, t, k…) ───────┘                 (k1..k10 ogni 10 ms)
```

- **Tabella allofonica**: ogni allofono italiano (con varianti secondo il contesto: le consonanti
  in base alla vocale che segue, le vocali in base alla consonante che precede) è una sequenza di
  frame LPC da 10 ms: 10 coefficienti di riflessione Q15, guadagno, ampiezza voce/rumore.
  La tabella è ricavata analizzando 56 frasi pronunciate dalla voce italiana di Windows
  ("Microsoft Elsa"), con l'istante di ogni fonema dato dalla sintesi stessa.
- **Frase**: sequenza di allofoni con durata (accento = ×1,5) e pitch (declinazione 250→200 Hz,
  risalita finale perché è una domanda).
- **`lpc_synth.vhd`**: macchina a stati seriale, un campione ogni 1500 clock (12 MHz / 8 kHz);
  riceve gli allofoni come comandi da 48 bit (id variante, numero di frame, passo, periodo di
  pitch) con handshake valido/preso: nella versione RTL li fornisce `frase_rom.vhd`, nella
  versione MicroBlaze una FIFO scritta dal processore;
  interpola i parametri tra un frame e l'altro, genera impulsi e rumore, filtra nel traliccio
  (stabile anche interpolando i coefficienti) e de-enfatizza. Usa ~35 clock su 1500.
- **`pdm.vhd`**: modulatore sigma-delta del primo ordine a 12 MHz: il rumore di quantizzazione
  finisce nei MHz, fuori dalla banda dell'LM386 e dell'orecchio.
- **Bit-true**: l'aritmetica intera del VHDL è identica al modello Python `tools/modello_fisso.py`;
  il testbench confronta tutti i 32000 campioni della frase.

Risorse: 773 LUT, 666 FF, 11 BRAM; timing chiuso con WNS +65 ns.

## Collegamenti

| Cmod (pin DIP) | Modulo LM386 |
|---|---|
| 24 = VU (5 V USB) | VCC |
| 25 = GND | GND |
| 26 = pio26 (R3), audio PDM | IN, **tramite un condensatore in serie (≈ 20 µF)** |

Il condensatore è necessario: il PDM a riposo vale 1,65 V di media e senza disaccoppiamento
satura l'LM386 (suono gracchiante). Volume con il trimmer del modulo. Meglio un altoparlante
che un buzzer.

- BTN1 = pronuncia la frase, BTN0 = reset, LED0 = sta parlando, LED1 = design caricato.

## File

| File | Contenuto |
|---|---|
| `rtl/lpc_synth.vhd` | sintetizzatore LPC (macchina a stati + datapath) |
| `rtl/frase_rom.vhd` | presenta al sintetizzatore, uno alla volta, i comandi della frase in ROM |
| `rtl/pdm.vhd` | modulatore sigma-delta a 1 bit |
| `rtl/top_cmod_a7.vhd` | top: pulsanti sincronizzati, avvio automatico, LED |
| `rtl/lpc_rom_pkg.vhd` | **generato**: tabella allofonica, indice, frase, LUT (non modificare a mano) |
| `rtl/tb_lpc_synth.vhd` | testbench self-checking bit-true |
| `riferimento/riferimento.txt` | campioni attesi dal modello bit-true (per il testbench) |
| `cmod_a7.xdc`, `build.tcl`, `sim.ps1`, `program.tcl` | vincoli, bitstream, simulazione, programmazione JTAG |
| `tools/lpc.py` | analisi LPC, costruzione della tabella, sintesi in virgola mobile |
| `tools/modello_fisso.py` | modello bit-true; genera `lpc_rom_pkg.vhd`, il riferimento, la tabella C `mb/sw/src/allofoni_tab.c` e `mb/sw/test/atteso_c00.h` |
| `tools/elsa_fonemi.ps1`, `tools/corpus.txt` | cattura di audio e fonemi dalla voce di Windows |
| `tools/frase.py`, `giro_allofoni.py`, `valuta.py`, … | ascolto, diagnosi, valutazione (MFCC + DTW) |
| `tools/registra.ps1`, `confronta_mic.py`, `valuta_mic.py` | verifica col microfono del laptop |

## Uso

```powershell
powershell -File sim.ps1                       # TEST SUPERATO: 32000 campioni identici al modello bit-true
C:\XVITIS\Vivado\2020.2\bin\vivado.bat -mode batch -source build.tcl     # build\sintesi_vocale.bit/.bin
C:\XVITIS\Vivado\2020.2\bin\vivado.bat -mode batch -source program.tcl   # carica via JTAG
```

Per rigenerare la tabella da zero (Windows con la voce italiana "Microsoft Elsa", Python 3 con numpy):

```powershell
# 1) audio + fonemi di ogni riga di tools\corpus.txt (riga 0 = frase obiettivo -> c00):
$i = 0; Get-Content tools\corpus.txt -Encoding UTF8 | % { $n = "build\elsa\c{0:D2}" -f $i++
  powershell -File tools\elsa_fonemi.ps1 $_ "$n.wav" "$n.csv" }
# 2) tabella, ROM VHDL e riferimento:
python tools\modello_fisso.py build\elsa rtl build\fisso "b w ɔ n dʒ o' ɾ n o | d o tː o' ɾ | p ɛ' sː e _ l e | v a' | u n a | p a ɾ t i' t a | a | s k a' kː i" ?
```

Gli audio della voce di Windows non sono nel repo: si rigenerano con lo script.

## Versione MicroBlaze (`mb/`)

Il Cmod dialoga sul terminale seriale e **dice tutto ciò che scrive e tutto ciò che legge**:

```
--- Sintesi vocale LPC su Cmod A7-35T (MicroBlaze) ---
Benvenuti nel laboratorio di BETIF!
Ciao, come ti chiami?
Marco
Piacere di conoscerti Marco
```

### Hardware

Block design `sistema`, aperto nella GUI di Vivado:
- **Clock e processore:** clock wizard da 12 a 50 MHz; **MicroBlaze** con 32 KB di memoria
  locale e cache da 8 KB.
- **Memoria:** **SRAM esterna da 512 KB** tramite `axi_emc` a `0x6000_0000`, come in
  `CMOD_A35t_emc_uart_iic_spi`. Il programma sta tutto in SRAM, quindi non ci sono limiti
  pratici di dimensione.
- **Periferiche standard:** UARTlite a 115200; GPIO con LED0 = sta parlando, LED1 = programma
  attivo, BTN1 in ingresso.
- **Sintetizzatore:** **`lpc_axi`**, periferica AXI4-Lite scritta in VHDL e inserita come module
  reference. Contiene il sintetizzatore, una FIFO da 256 comandi, il guadagno digitale e il PDM.

| Registro | Accesso | Contenuto |
|---|---|---|
| `0x0` CMD_LO | W | passo Q8 (31..16), periodo di pitch Q8 (15..0) |
| `0x4` CMD_HI | W | id variante (15..8, 255 = pausa), numero di frame (7..0). La scrittura accoda il comando |
| `0x8` STATO | R | bit 0 = occupato, 1 = FIFO piena, 2 = FIFO vuota, 24..16 = posti liberi, 29..28 = guadagno |
| `0xC` CTRL | W | bit 0 = stop (svuota la FIFO e zittisce). Bit 15 = 1 imposta il guadagno ai bit 9..8: 0..3 = ×1, ×2, ×4, ×8, saturato |

Risorse: 6130 LUT (29%), 25 BRAM. Timing a 50 MHz chiuso con WNS +3,2 ns.

### Collegamenti

L'audio esce solo su **pio26** (R3, 16 mA); massa su GND (pin 25). La periferica ha anche
l'uscita invertita `audio_n`, ma non è portata su un pin.

- **Con l'LM386:** come nella versione RTL, pio26 tramite un condensatore in serie.
- **Con una cassa preamplificata (ingresso linea):** provata con una Trust SoundWave 80 3D Plus,
  pio26 → condensatore da 10 µF in serie (+ verso il Cmod) → ingresso della cassa. Il PDM arriva
  a 3,3 V picco-picco, più di un livello di linea: meglio tenere basso il guadagno digitale e
  regolare il volume sulla cassa. Consigliato, non ancora provato: partitore con filtro
  10 kΩ in serie, 2,2 kΩ ∥ 10 nF verso GND (≈ 0,6 V picco-picco, taglio a ≈ 9 kHz), poi 1 µF
  verso la cassa.

### Software (`mb/sw/src`)

La catena dal testo all'audio è in C puro, testabile anche sul PC:

| File | Contenuto |
|---|---|
| `testo.c` | normalizzazione: UTF-8/Latin-1, apostrofi, numeri in lettere, sigle compitate |
| `accento.c`, `pronuncia.c` | accento (lessico, parole funzionali, regole) e regole di pronuncia dell'italiano |
| `contesto.c` | scelta della variante di contesto di ogni allofono |
| `prosodia.c` | durate e pitch, comprese le domande, con le stesse formule del modello Python; c dolce = `tʃ` + fruscio di `ʃ` |
| `riga.c` | lettura della riga digitata, con eco e backspace anche su caratteri UTF-8 |
| `allofoni_tab.c` | **generato**: etichette, id e durate delle 204 voci della tabella |
| `lpc_drv.c`, `voce.c` | driver della periferica e funzioni per gli esercizi |
| `main.c` | la demo |

Funzioni per gli esercizi (`voce.h`):

```c
parla_e_scrivi("Ciao, come ti chiami?\r\n");          // scrive sulla UART e lo dice
leggi_riga(nome, 64);                                  // legge cio' che l'utente digita e lo dice
parla_e_scrivi("Piacere di conoscerti %s\r\n", nome); // printf completo
scrivi("...");  parla("...");                          // solo UART / solo voce
aspetta_silenzio();  volume(0..3);
```

**C dolce.** Nella tabella `tʃ` è quasi solo la chiusura (2 frame di fruscio debolissimo) e
"ciao" si sentiva come "Carol" o "No". Per questo `prosodia.c`, e allo stesso modo
`tools/valuta.py`, dopo `tʃ` o `tʃː` aggiungono `ʃ` letto in 0,4 della sua durata (≈ 70 ms):
chiusura e fruscio formano l'affricata vera. Sulla sintesi bit-true Whisper (faster-whisper,
modelli small e medium) passa da "Ehi, come ti chiami?" a "Ciao, come ti chiami?". Registrando
la cassa con il microfono del laptop, la "c" ora si sente, ma tra "a" e "o" Whisper sente
ancora una consonante ("Chiaro"): è una prova ancora aperta.

Una parola tutta maiuscola, di almeno due lettere, viene letta come sigla, lettera per lettera
(CPU → "ci pi u"). Per farla leggere come parola si chiama `parla()` con la grafia voluta: in
`main.c`, BETIF viene detto "Bètif".

### Uso

```powershell
cd mb
powershell -File sim_axi.ps1         # testbench della periferica: TEST SUPERATO lpc_axi
powershell -File sw\test\test.ps1    # test C sul PC: TEST C SUPERATI
C:\XVITIS\Vivado\2020.2\bin\vivado.bat -mode batch -source crea_progetto.tcl   # vivado\sintesi_vocale_mb.xpr
C:\XVITIS\Vivado\2020.2\bin\vivado.bat -mode batch -source build.tcl          # build\sistema.bit + sistema.xsa
C:\XVITIS\Vitis\2020.2\bin\xsct.bat sw\crea_sw.tcl     # workspace Vitis (sw\workspace) e voce.elf
C:\XVITIS\Vitis\2020.2\bin\xsct.bat program.tcl         # bitstream + ELF via JTAG, poi parte
powershell -File sw\seriale.ps1     # prova automatica dalla seriale (chiudere prima il terminale)
```

- **Terminale:** 115200 8N1. Va aperto **prima** di `program.tcl`, altrimenti BTN0 (reset)
  fa ripartire il programma.
- **Vitis:** il workspace si apre anche nell'IDE; i sorgenti sono collegati, non copiati.
- **Caricamento:** il programma sta nella SRAM esterna, quindi si carica via JTAG e non si avvia
  da solo dalla flash.
- **Board file:** quelli del Cmod A7, per la SRAM, sono in `mb/board_files`.
