"""frase.py - pronuncia una frase con la tabella allofonica (modello di riferimento).
La frase e' una sequenza di allofoni separati da spazi:
  '_' = pausa, '|' = confine di parola, un apostrofo dopo la vocale = accento (es. ɔ').
Prosodia: f0 in discesa lungo la frase; vocale accentata piu' lunga (x1.5) e piu' acuta (+25 Hz);
se la frase finisce con '?', risalita sull'ultima parola.
Uso: python frase.py <tabella.json> <out.wav> "<allofoni>" [?]
"""
import json, sys
import lpc

tabp, out, testo = sys.argv[1], sys.argv[2], sys.argv[3]
domanda = len(sys.argv) > 4 and sys.argv[4] == "?"
tab = json.load(open(tabp, encoding="utf-8"))["allofoni"]
tok = testo.split()
ultima = max(i for i, t in enumerate(tok) if t in ("|", "_")) if domanda else len(tok)
n = len(tok)
seq = []
for i, t in enumerate(tok):
    if t == "|":
        continue
    acc = t.endswith("'")
    lab = t.rstrip("'")
    f0 = 250 - 50 * i / n
    if domanda and i > ultima:
        f0 = 205 + 95 * (i - ultima) / (n - ultima)
    seq.append((lab, 3 if lab == "_" else (1.5 if acc else 1.0), f0 + (25 if acc else 0)))
seq = [("_", 2, 250)] + seq + [("_", 4, 200)]
y = lpc.sintetizza(seq, tab)
lpc.scrivi_wav(out, y)
print(f"{len(y) / lpc.FS:.2f} s -> {out}")
