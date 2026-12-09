# sintesi_vocale_LPC

Sintetizzatore vocale **LPC allofonico** italiano in puro RTL sul **Cmod A7-35T** (Vivado **2020.2**).
All'accensione (e a ogni pressione di BTN1) dice:

> *"Buongiorno dottor Pesse, le va una partita a scacchi?"*

L'audio esce in **PDM** su un pin del Cmod e pilota un modulo amplificatore **LM386**.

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
  interpola i parametri tra un frame e l'altro, genera impulsi e rumore, filtra nel traliccio
  (stabile anche interpolando i coefficienti) e de-enfatizza. Usa ~35 clock su 1500.
- **`pdm.vhd`**: modulatore sigma-delta del primo ordine a 12 MHz: il rumore di quantizzazione
  finisce nei MHz, fuori dalla banda dell'LM386 e dell'orecchio.
- **Bit-true**: l'aritmetica intera del VHDL è identica al modello Python `tools/modello_fisso.py`;
  il testbench confronta tutti i 32000 campioni della frase.

Risorse: 763 LUT, 664 FF, 11 BRAM, 9 DSP; timing chiuso con WNS +64 ns.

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
| `rtl/pdm.vhd` | modulatore sigma-delta a 1 bit |
| `rtl/top_cmod_a7.vhd` | top: pulsanti sincronizzati, avvio automatico, LED |
| `rtl/lpc_rom_pkg.vhd` | **generato**: tabella allofonica, indice, frase, LUT (non modificare a mano) |
| `rtl/tb_lpc_synth.vhd` | testbench self-checking bit-true |
| `riferimento/riferimento.txt` | campioni attesi dal modello bit-true (per il testbench) |
| `cmod_a7.xdc`, `build.tcl`, `sim.ps1`, `program.tcl` | vincoli, bitstream, simulazione, programmazione JTAG |
| `tools/lpc.py` | analisi LPC, costruzione della tabella, sintesi in virgola mobile |
| `tools/modello_fisso.py` | modello bit-true e generatore di `lpc_rom_pkg.vhd` e del riferimento |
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

## Prossimo passo

Versione con **MicroBlaze**: il testo scritto sulla UART (e le risposte digitate dall'utente)
viene convertito in allofoni in C e pronunciato dal sintetizzatore, che diventa una periferica AXI.
