"""valuta_mic.py - quanto somiglia la registrazione al microfono all'uscita digitale della FPGA?
MCD (DTW) registrazione vs frase_fisso, e livelli per banda (bassi/medi/acuti) a confronto.
Uso: python valuta_mic.py <registrazione.wav> <frase_fisso.wav> <elsa_c00.wav>"""
import sys
import numpy as np
import valuta
from confronta_mic import leggi   # noqa: E402  (riusa lettura/ricampionamento)

rec, _ = leggi(sys.argv[1]); org, _ = leggi(sys.argv[2]); elsa, _ = leggi(sys.argv[3])
env = lambda x: np.array([np.sqrt(np.mean(x[i:i + 80] ** 2)) for i in range(0, len(x) - 80, 80)])
er, eo = env(rec), env(org)
lag = int(np.argmax(np.correlate(er - er.mean(), eo - eo.mean(), "full"))) - (len(eo) - 1)
seg = rec[max(0, lag * 80 - 2000): max(0, lag * 80) + len(org) + 2000]
m_rec = valuta.dtw_mcd(valuta.mfcc(seg), valuta.mfcc(org))
m_elsa = valuta.dtw_mcd(valuta.mfcc(org), valuta.mfcc(elsa))
print(f"MCD registrazione vs uscita FPGA: {m_rec:.1f}   (uscita FPGA vs Elsa: {m_elsa:.1f})")


def bande(x):
    X = np.abs(np.fft.rfft(x * np.hanning(len(x)))) ** 2
    f = np.fft.rfftfreq(len(x), 1 / 8000)
    tot = X[(f > 80) & (f < 3800)].sum()
    return [10 * np.log10(X[(f >= a) & (f < b)].sum() / tot) for a, b in
            [(80, 300), (300, 1000), (1000, 2000), (2000, 3800)]]


br, bo = bande(seg), bande(org)
print("energia per banda (dB rispetto al totale)   80-300  300-1k  1k-2k  2k-3.8k Hz")
print("  uscita FPGA:                           " + "  ".join(f"{v:6.1f}" for v in bo))
print("  registrata dal microfono:              " + "  ".join(f"{v:6.1f}" for v in br))
print("  differenza (registrata - FPGA):        " + "  ".join(f"{a - b:6.1f}" for a, b in zip(br, bo)))
