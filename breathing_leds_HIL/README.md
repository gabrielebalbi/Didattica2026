# breathing_leds_HIL

Gioco di luci "breathing" sul **Cmod A7-35T** (Vivado **2020.2**), verificato in
**hardware-in-the-loop** guardando i LED con una webcam.

Un LED alla volta si accende e si spegne dolcemente, in sequenza
**LED0 (verde) → LED1 (verde) → LED RGB (blu) → LED0 …**
Per ogni LED: salita 1 s, discesa 1 s, pausa 0,5 s → ciclo completo 7,5 s.

![Un ciclo ripreso dalla webcam, un fotogramma ogni 0,25 s](doc/provino_respiro.jpg)

*Un ciclo ripreso dalla webcam (un fotogramma ogni 0,25 s): blu dell'RGB, poi LED0 (verde
in basso a destra), poi LED1 (verde in basso a sinistra). La macchia arancione sempre accesa
è un LED di stato della scheda, non comandato dal firmware.*

## Come funziona

- **PWM a 8 bit** dal quarzo a 12 MHz: 12 MHz / 256 ≈ 47 kHz, nessuno sfarfallio.
- **Correzione gamma**: duty = luminosità² / 256. L'occhio percepisce la luminosità in modo
  circa logaritmico; con una rampa lineare il LED sembrerebbe "acceso quasi subito".
- **Macchina a stati**: SALITA → DISCESA → PAUSA → LED successivo, un passo ogni
  `TICK_DIV` = 46875 cicli (256 passi = 1 s).
- I LED verdi sono **attivi alti**, il LED RGB è ad **anodo comune** (attivo **basso**).
- BTN0 = reset, passato da un sincronizzatore a 2 flip-flop.

## File

| File | Contenuto |
|---|---|
| `breathing_leds.vhd` | PWM, gamma, macchina a stati del respiro |
| `tb_breathing_leds.vhd` | testbench self-checking: ordine dei LED, un solo LED acceso alla volta, ogni LED al massimo |
| `top_cmod_a7.vhd` | top level con sincronizzatore del pulsante |
| `cmod_a7.xdc` | vincoli (clock, LED verdi, LED RGB, pulsante) |
| `build.tcl` / `sim.ps1` / `program.tcl` | bitstream, simulazione xsim, programmazione JTAG |
| `hil/cattura.py` | cattura dalla webcam: fotogrammi, provino, ritaglio sui LED, misure in CSV |
| `hil/zoom.py` | ingrandisce una zona del fotogramma con griglia di coordinate (per trovare i LED) |

## Uso

```powershell
powershell -File sim.ps1                                                 # 1. simulazione
C:\XVITIS\Vivado\2020.2\bin\vivado.bat -mode batch -source build.tcl     # 2. bitstream
C:\XVITIS\Vivado\2020.2\bin\vivado.bat -mode batch -source program.tcl   # 3. programmazione
$env:ESPOSIZIONE = "-6"                                                  # 4. webcam
python hil\cattura.py build\cam\run 32 0.25 0 585 645 645 690
```

`cattura.py` richiede OpenCV (`pip install opencv-python`). Argomenti: cartella, numero di
fotogrammi, intervallo in secondi, indice della camera, zona dei LED (x0 y0 x1 y1).
Le coordinate dipendono da dove si trova la scheda nell'inquadratura: trovarle con `zoom.py`.

## Lezione appresa sull'hardware-in-the-loop

Con l'**esposizione automatica** la webcam si regola sulla scena: il LED di stato sempre
acceso satura l'immagine e "copre" LED1, che stava respirando ma non si vedeva.
Con **esposizione manuale** (`ESPOSIZIONE=-6`) i LED si separano. Una verifica con la
camera va tarata come uno strumento di misura.

## Spunti

- Togliere la correzione gamma (duty = luminosità): come cambia il respiro visto a occhio?
- Il blu dell'RGB appare molto più intenso dei verdi: come si equalizza nel firmware?
- Effetto "Knight Rider", ciclo di colori sull'RGB, BTN1 per cambiare velocità.
