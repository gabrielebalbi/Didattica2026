"""test_vocale.py - vocale "a" stazionaria: forma d'onda, inviluppo RMS e spettro vs inviluppo LPC."""
import json, sys
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import lpc

tab = json.load(open(sys.argv[1], encoding="utf-8"))["allofoni"]
y = lpc.sintetizza([("_", 1, 200), ("a", 5, 200), ("_", 1, 200)], tab)
a = tab["a"]["frame"][4]
fig, ax = plt.subplots(3, 1, figsize=(14, 9))
t = np.arange(len(y)) / 8000
ax[0].plot(t, y); ax[0].set_xlim(0.15, 0.30); ax[0].set_title("forma d'onda (zoom)")
rms = [np.sqrt(np.mean(y[i:i + 16] ** 2)) for i in range(0, len(y) - 16, 16)]
ax[1].plot(np.arange(len(rms)) * 16 / 8000, rms); ax[1].set_title("inviluppo RMS (2 ms)")
seg = y[1200:3200] * np.hanning(2000)
S = 20 * np.log10(np.abs(np.fft.rfft(seg)) + 1e-9)
f = np.fft.rfftfreq(2000, 1 / 8000)
ax[2].plot(f, S - S.max(), lw=0.6, label="spettro sintesi")
# inviluppo LPC teorico (con de-enfasi)
k = np.array(a["k"])
A = np.array([1.0])
for i, ki in enumerate(k):                      # step-up: k -> a
    A = np.append(A, 0) + ki * np.append(A, 0)[::-1]
w = np.exp(-2j * np.pi * f / 8000)
H = 1 / np.abs(np.polyval(A[::-1], w)) / np.abs(1 - lpc.PRE * w)
Hd = 20 * np.log10(H)
ax[2].plot(f, Hd - Hd.max(), "r", label="inviluppo LPC atteso")
ax[2].legend(); ax[2].set_ylim(-70, 5); ax[2].set_title("spettro di 'a' vs inviluppo atteso")
plt.tight_layout(); plt.savefig(sys.argv[2], dpi=70)
print("frame 'a':", len(tab["a"]["frame"]), " k1..k3:", k[:3])
