# contatore10bit_MMCM

Contatore binario a 10 bit (0…1023, poi riparte da 0) cadenzato a **10 MHz**, con uscita
estesa a **64 bit** (i 54 bit alti valgono 0). Scheda: **Cmod A7-35T**, Vivado **2020.2**.

Il Cmod ha un quarzo a 12 MHz: i 10 MHz si ottengono con un **MMCM**
(VCO = 12 × 50 = 600 MHz, uscita = 600 / 60 = 10 MHz). Un giro completo dura 102,4 µs.

## File

| File | Contenuto |
|---|---|
| `contatore10bit.vhd` | il contatore (reset sincrono, enable, uscita a 64 bit) |
| `tb_contatore10bit.vhd` | testbench self-checking: giro completo, wrap 1023→0, enable, reset |
| `top_cmod_a7.vhd` | top level: MMCM 12→10 MHz, reset sincronizzato, uscite sui pin |
| `cmod_a7.xdc` | vincoli (pin, clock, configurazione) |
| `build.tcl` | sintesi → implementazione → `.bit` e `.bin` (flusso non-project) |
| `sim.ps1` | simulazione con xsim |
| `program.tcl` | programmazione della FPGA via JTAG |

## Uso (da PowerShell, nella cartella del progetto)

```powershell
powershell -File sim.ps1                                   # simulazione
C:\XVITIS\Vivado\2020.2\bin\vivado.bat -mode batch -source build.tcl    # bitstream in build\
C:\XVITIS\Vivado\2020.2\bin\vivado.bat -mode batch -source program.tcl  # carica sulla scheda
```

(adattare il percorso di Vivado alla propria installazione, anche dentro `sim.ps1`)

## Collegamenti sulla scheda

| Segnale | Pin Cmod |
|---|---|
| q(0)…q(9) | pio26…pio35 |
| clock 10 MHz (per l'oscilloscopio) | pio36 |
| MMCM agganciato | LED0 |
| q(9) ≈ 9,8 kHz (sembra acceso a metà) | LED1 |
| reset | BTN0 |

Le 64 linee di uscita restano interne alla FPGA: la scheda non ha 64 pin liberi,
e solo i 10 bit bassi portano informazione.

## Risultati (Vivado 2020.2)

8 LUT, 12 flip-flop, 1 MMCM; timing chiuso con WNS = +96,8 ns su 100 ns.

## Spunti

- Perché il clock va portato sul pin con un `ODDR` e non collegato direttamente?
- Cosa succede se si genera il clock da 10 MHz con un divisore in logica invece che con l'MMCM?
- Con l'oscilloscopio su pio26…pio28: che frequenze si misurano e perché?
