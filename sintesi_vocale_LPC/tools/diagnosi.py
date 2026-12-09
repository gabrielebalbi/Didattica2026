"""diagnosi.py - confronto visivo: originale Elsa, vocoder LPC, sintesi da allofoni.
Uso: python diagnosi.py <cartella_elsa> <tabella.json> <sintesi.wav> <out.png>
"""
import json, sys
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import lpc

src, tabp, sintp, outp = sys.argv[1:5]
x = lpc.leggi_wav(src + r"\c00.wav")
fr = lpc.analizza(x)
# vocoder: rigenera con i frame analizzati, pitch e sonorita' misurati
seq_frames = [(k, g, v, p) for k, g, v, p in fr]
tab_v = {"F%d" % i: {"frame": [{"k": list(k), "g": g, "v": v}]} for i, (k, g, v, p) in enumerate(fr)}
seq = [("F%d" % i, 1.0, p if v > 0.5 else 200) for i, (k, g, v, p) in enumerate(fr)]
voc = lpc.sintetizza(seq, tab_v)
lpc.scrivi_wav(outp.replace(".png", "_vocoder.wav"), voc)
syn = lpc.leggi_wav(sintp)
fon = lpc.leggi_fonemi(src + r"\c00.csv")

fig, ax = plt.subplots(4, 1, figsize=(16, 13))
for a, (sig, tit) in zip(ax[:3], [(x, "Elsa originale (con fonemi SAPI: posizione x2)"),
                                   (voc, "Vocoder LPC (frame di Elsa, pitch misurato)"),
                                   (syn, "Sintesi da tabella allofonica")]):
    a.specgram(sig, NFFT=256, Fs=8000, noverlap=200, cmap="magma", vmin=-120)
    a.set_title(tit); a.set_ylabel("Hz")
for t0, d, lab in fon:
    ax[0].axvline(t0, color="cyan", lw=0.6)
    ax[0].text(t0 + 0.005, 3700, lab, color="cyan", fontsize=10)
t = np.arange(len(fr)) * 0.01 + 0.015
ax[3].plot(t, [f[2] for f in fr], label="sonorita'")
ax[3].plot(t, np.array([f[1] for f in fr]) / max(f[1] for f in fr), label="guadagno (norm.)")
ax[3].plot(t, [f[3] / 400 if f[2] > 0.5 else np.nan for f in fr], label="pitch/400 Hz")
ax[3].legend(); ax[3].set_xlim(ax[0].get_xlim()); ax[3].set_title("Parametri analizzati (Elsa)")
plt.tight_layout(); plt.savefig(outp, dpi=70)
print("ok", outp)
