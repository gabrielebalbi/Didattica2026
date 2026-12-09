"""calibra.py - taratura dell'orecchio oggettivo: MCD del vocoder (minimo raggiungibile),
della sintesi attuale e di una frase sbagliata (riferimento 'incomprensibile')."""
import os, sys
import lpc, valuta

src = sys.argv[1]
rif = valuta.mfcc(lpc.leggi_wav(os.path.join(src, "c00.wav")))
fr = lpc.analizza_file(os.path.join(src, "c00.wav"))
tv = {f"F{i}": {"frame": [{"k": list(k), "g": g, "v": 1.0 if v > 0.5 else 0.0}], "classe": "altro"}
      for i, (k, g, v, p) in enumerate(fr)}
voc = lpc.sintetizza([(f"F{i}", 1, p if v > 0.5 else 200) for i, (k, g, v, p) in enumerate(fr)], tv)
print(f"vocoder LPC (minimo):        {valuta.dtw_mcd(valuta.mfcc(voc), rif):5.2f} dB", flush=True)
tab = lpc.costruisci_tabella(src)[0]
y = lpc.sintetizza(valuta.sequenza(tab), tab)
print(f"sintesi allofonica attuale:  {valuta.dtw_mcd(valuta.mfcc(y), rif):5.2f} dB", flush=True)
alt = "i l | g a tː o | e | l a | v o l p e | k a m m i n a n o | n e l | b ɔ s k o"
y2 = lpc.sintetizza(valuta.sequenza(tab, alt), tab)
print(f"frase diversa (soglia alta): {valuta.dtw_mcd(valuta.mfcc(y2), rif):5.2f} dB", flush=True)
x2 = lpc.leggi_wav(os.path.join(src, "c55.wav"))
print(f"Elsa, altra frase:           {valuta.dtw_mcd(valuta.mfcc(x2), rif):5.2f} dB", flush=True)
