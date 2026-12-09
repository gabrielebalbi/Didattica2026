"""confronta_mic.py - registrazione del microfono vs file originale: livello, ritardo, spettrogrammi.
Uso: python confronta_mic.py <registrazione.wav> <originale.wav> <out.png>"""
import sys, wave
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt


def leggi(p):
    with wave.open(p) as w:
        fs, n = w.getframerate(), w.getnframes()
        x = np.frombuffer(w.readframes(n), dtype=np.int16).astype(float) / 32768
        if w.getnchannels() > 1:
            x = x.reshape(-1, w.getnchannels()).mean(axis=1)
    if fs in (16000, 48000):                          # -> 8 kHz (FIR passa-basso + decimazione)
        q = fs // 8000
        h = np.sinc(np.arange(-16 * q + 1, 16 * q) / q) * np.hamming(32 * q - 1) / q
        x = np.convolve(x, h, "same")[::q]; fs = 8000
    return x, fs


if __name__ == "__main__":
    rec, fs = leggi(sys.argv[1]); org, _ = leggi(sys.argv[2])
    env = lambda x: np.array([np.sqrt(np.mean(x[i:i + 80] ** 2)) for i in range(0, len(x) - 80, 80)])
    er, eo = env(rec), env(org)
    c = np.correlate(er - er.mean(), eo - eo.mean(), "full")
    lag = int(np.argmax(c)) - (len(eo) - 1)
    rumore = np.percentile(er, 10); voce = np.percentile(er, 95)
    print(f"livello voce {20*np.log10(voce+1e-9):.1f} dBFS, fondo {20*np.log10(rumore+1e-9):.1f} dBFS, "
          f"SNR ~{20*np.log10(voce/(rumore+1e-9)):.1f} dB, ritardo {lag*10} ms, "
          f"correlazione inviluppi {np.max(c)/np.sqrt(np.sum((er-er.mean())**2)*np.sum((eo-eo.mean())**2)):.2f}")
    fig, ax = plt.subplots(2, 1, figsize=(14, 7))
    ax[0].specgram(org, NFFT=256, Fs=8000, noverlap=200, cmap="magma"); ax[0].set_title("file originale")
    s = max(0, lag * 80)
    ax[1].specgram(rec[s:s + len(org)], NFFT=256, Fs=8000, noverlap=200, cmap="magma")
    ax[1].set_title("registrato dal microfono del laptop (allineato)")
    plt.tight_layout(); plt.savefig(sys.argv[3], dpi=65)
