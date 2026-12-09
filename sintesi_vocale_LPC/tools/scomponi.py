"""scomponi.py - da dove viene la distanza tra vocoder (minimo) e sintesi allofonica?
Passi intermedi, ognuno valutato con la MCD rispetto ad Elsa (c00)."""
import os, sys
import numpy as np
import lpc, valuta

src = sys.argv[1]
lpc.CFG.update({"taglio": 0, "pavimento": 0.6, "liscia": 1, "eccitazione": "impulso"})
import json
rif = valuta.mfcc(lpc.leggi_wav(os.path.join(src, "c00.wav")))
mcd = lambda y: valuta.dtw_mcd(valuta.mfcc(y), rif)
fr = lpc.analizza_file(os.path.join(src, "c00.wav"))
fon = lpc.leggi_fonemi(os.path.join(src, "c00.csv"))


def tab_frame(v_da_classe):
    """Un 'allofono' per frame di Elsa; sonorita' misurata oppure dalla classe del fonema."""
    cls = []
    for i in range(len(fr)):
        t = 0.015 + i * 0.01
        lab = next((l for t0, d, l in fon if t0 <= t < t0 + d), "_")
        cls.append(lab)
    tv = {}
    for i, (k, g, v, p) in enumerate(fr):
        vv = lpc.SONORITA[lpc.classe(cls[i])] if v_da_classe and cls[i] != "_" else (1.0 if v > 0.5 else 0.0)
        tv[f"F{i}"] = {"frame": [{"k": list(k), "g": g, "v": vv}], "classe": "altro"}
    return tv


tv = tab_frame(False)
voc = lpc.sintetizza([(f"F{i}", 1, p if v > 0.5 else 200) for i, (k, g, v, p) in enumerate(fr)], tv)
print(f"1 vocoder, pitch di Elsa:                 {mcd(voc):6.1f}", flush=True)
f0s = np.linspace(250, 200, len(fr))
voc2 = lpc.sintetizza([(f"F{i}", 1, f0s[i]) for i in range(len(fr))], tv)
print(f"2 vocoder, intonazione sintetica:         {mcd(voc2):6.1f}", flush=True)
tvc = tab_frame(True)
voc3 = lpc.sintetizza([(f"F{i}", 1, f0s[i]) for i in range(len(fr))], tvc)
print(f"3 + sonorita' dalla classe fonetica:      {mcd(voc3):6.1f}", flush=True)
# 4: allofoni "oracolo": tagliati dalla stessa frase c00 e rimontati con la sintesi a tabella
tab_or = {}
seq = [("_", 2, 250)]
for j, (t0, d, lab) in enumerate(fon):
    if lab == "_":
        seq.append(("_", d / 0.08, 220)); continue
    i0 = int(round((t0 - 0.015) * 100)) + 1; i1 = int(round((t0 + d - 0.015) * 100)) + 1
    seg = fr[max(0, i0):i1] or fr[i0:i0 + 1]
    nome = f"{lab}#{j}"
    tab_or[nome] = {"classe": lpc.classe(lab), "frame": [
        {"k": list(k), "g": g, "v": lpc.SONORITA[lpc.classe(lab)]} for k, g, v, p in seg]}
    seq.append((nome, 1.0, 250 - 50 * j / len(fon)))
y4 = lpc.sintetizza(seq, tab_or)
print(f"4 allofoni oracolo (da c00, durate Elsa): {mcd(y4):6.1f}", flush=True)
tab = lpc.costruisci_tabella(src)[0]
y5 = lpc.sintetizza(valuta.sequenza(tab), tab)
print(f"5 tabella allofonica (migliore griglia):  {mcd(y5):6.1f}", flush=True)
# 6: tabella, ma con le durate di Elsa per ogni fonema della frase
seq6 = [("_", 2, 250)]
for j, (t0, d, lab) in enumerate(fon):
    if lab == "_":
        seq6.append(("_", d / 0.08, 220)); continue
    fd = (d * 100) / max(1, len(tab[lab]["frame"])) if lab in tab else 1
    seq6.append((lab, fd, 250 - 50 * j / len(fon)))
y6 = lpc.sintetizza(seq6, tab)
print(f"6 tabella + durate di Elsa:               {mcd(y6):6.1f}", flush=True)
lpc.scrivi_wav(os.path.join(src, "..", "valuta", "oracolo.wav"), y4)
lpc.scrivi_wav(os.path.join(src, "..", "valuta", "tabella_durate_elsa.wav"), y6)
lpc.CFG["varianti"] = False
y7 = lpc.sintetizza(valuta.sequenza(tab), tab)
print(f"7 tabella SENZA varianti di contesto:     {mcd(y7):6.1f}", flush=True)
lpc.CFG["varianti"] = True
labs = [s[0] for s in valuta.sequenza(tab)]
print("varianti usate:", " ".join(lpc.risolvi(tab, labs)))
print("voci in tabella:", len(tab), " generiche:", sum('|' not in k for k in tab))
