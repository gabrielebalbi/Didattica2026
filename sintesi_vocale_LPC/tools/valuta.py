"""valuta.py - "orecchio oggettivo": distanza mel-cepstrale (MCD, dB) tra la frase sintetizzata
e la stessa frase detta da Elsa, dopo allineamento temporale (DTW). Piu' bassa = piu' simile.
Prova una serie di configurazioni del modello e stampa la classifica.
Uso: python valuta.py <cartella_elsa> <cartella_out>
"""
import itertools, json, os, sys
import numpy as np
import lpc

FRASE = ("b w ɔ n dʒ o' ɾ n o | d o tː o' ɾ | p ɛ' sː e _ l e | v a' | u n a | "
         "p a ɾ t i' t a | a | s k a' kː i")


def mfcc(x, n=13):
    nfft, nb = 256, 24
    mel = lambda f: 2595 * np.log10(1 + f / 700)
    imel = lambda m: 700 * (10 ** (m / 2595) - 1)
    pts = imel(np.linspace(mel(60), mel(3800), nb + 2))
    bins = np.floor((nfft + 1) * pts / lpc.FS).astype(int)
    fb = np.zeros((nb, nfft // 2 + 1))
    for j in range(nb):
        a, b, c = bins[j], bins[j + 1], bins[j + 2]
        fb[j, a:b] = (np.arange(a, b) - a) / max(1, b - a)
        fb[j, b:c] = (c - np.arange(b, c)) / max(1, c - b)
    w = np.hamming(nfft)
    fr, en = [], []
    for i in range(0, len(x) - nfft, lpc.HOP):
        s = x[i:i + nfft] * w
        p = np.abs(np.fft.rfft(s)) ** 2
        fr.append(np.log(fb @ p + 1e-10)); en.append(np.sum(s * s))
    fr, en = np.array(fr), np.array(en)
    D = np.cos(np.pi / nb * (np.arange(nb)[:, None] + 0.5) * np.arange(n)[None, :])
    c = fr @ D
    return c[en > 1e-3 * en.max(), 1:]                  # solo frame con voce, senza c0


def dtw_mcd(a, b):
    d = np.sqrt(2 * ((a[:, None, :] - b[None, :, :]) ** 2).sum(axis=2))
    n, m = d.shape
    C = np.full((n + 1, m + 1), np.inf); C[0, 0] = 0
    L = np.zeros((n + 1, m + 1))
    for i in range(1, n + 1):
        for j in range(1, m + 1):
            opz = [(C[i - 1, j - 1], L[i - 1, j - 1]), (C[i - 1, j], L[i - 1, j]), (C[i, j - 1], L[i, j - 1])]
            c, l = min(opz, key=lambda t: t[0])
            C[i, j] = c + d[i - 1, j - 1]; L[i, j] = l + 1
    return 10 / np.log(10) * C[n, m] / L[n, m]


FRUSCIO_TS = 0.4   # durata del fruscio ʃ dopo tʃ, frazione della durata in tabella


def sequenza(tab, testo=FRASE, domanda=True):
    tok = testo.split()
    ultima = max(i for i, t in enumerate(tok) if t in ("|", "_"))
    seq = []
    for i, t in enumerate(tok):
        if t == "|":
            continue
        acc = t.endswith("'"); lab = t.rstrip("'")
        f0 = 250 - 50 * i / len(tok)
        if domanda and i > ultima:
            f0 = 205 + 95 * (i - ultima) / (len(tok) - ultima)
        seq.append((lab, 3 if lab == "_" else (1.5 if acc else 1.0), f0 + (25 if acc else 0)))
        if lab in ("tʃ", "tʃː"):                 # c dolce: chiusura + fruscio di ʃ (vedi prosodia.c)
            seq.append(("ʃ", FRUSCIO_TS, seq[-1][2]))
    return [("_", 2, 250)] + seq + [("_", 4, 200)]


if __name__ == "__main__":
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    rif = mfcc(lpc.leggi_wav(os.path.join(src, "c00.wav")))
    griglia = {"taglio": [0, 4, 3], "pavimento": [0.0, 0.6], "liscia": [0, 1, 2, 3],
               "eccitazione": ["impulso", "liscio"]}
    risultati = []
    tabelle = {}
    for combo in itertools.product(*griglia.values()):
        cfg = dict(zip(griglia, combo))
        lpc.CFG.update(cfg)
        chiave = (cfg["taglio"], cfg["pavimento"])
        if chiave not in tabelle:
            tabelle[chiave] = lpc.costruisci_tabella(src)[0]
        y = lpc.sintetizza(sequenza(tabelle[chiave]), tabelle[chiave])
        m = dtw_mcd(mfcc(y), rif)
        risultati.append((m, cfg))
        print(f"MCD {m:5.2f} dB  {cfg}", flush=True)
    risultati.sort(key=lambda r: r[0])
    print("\nMIGLIORE:", risultati[0])
    print("PEGGIORE:", risultati[-1])
    json.dump([{"mcd": m, **c} for m, c in risultati], open(os.path.join(out, "griglia.json"), "w"), indent=1)
