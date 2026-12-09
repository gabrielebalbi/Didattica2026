"""giro_allofoni.py - costruisce la tabella allofonica e genera il "giro dei suoni":
ogni allofono da solo, poi nel contesto a-X-a, separati da pause.
Uso: python giro_allofoni.py <cartella_elsa> <cartella_out>
"""
import json, os, sys
import lpc

src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
print("autotest traliccio, errore max:", lpc.autotest())
tab, f0 = lpc.costruisci_tabella(src)
with open(os.path.join(out, "tabella_allofoni.json"), "w", encoding="utf-8") as f:
    json.dump({"f0_mediano": f0, "allofoni": tab}, f, ensure_ascii=False, indent=1)
print(f"pitch mediano di Elsa: {f0:.0f} Hz, allofoni: {len(tab)}")

ordine = [l for l in ["a", "ɛ", "e", "i", "ɔ", "o", "u", "j", "w",
                      "m", "n", "ɲ", "l", "ʎ", "ɾ", "r", "f", "v", "s", "z", "ʃ",
                      "p", "b", "t", "d", "k", "g", "tʃ", "dʒ", "ts", "dz"] if l in tab]
ordine += [l for l in sorted(tab) if l not in ordine and "|" not in l]
seq = [("_", 3, f0)]
righe = []
for lab in ordine:
    seq += [(lab, 1.5, f0), ("_", 3, f0), ("a", 1, f0), (lab, 1, f0), ("a", 1, f0), ("_", 6, f0)]
    righe.append(f"{lab:4s} {len(tab[lab]['frame']):3d} frame  {tab[lab]['n_istanze']:3d} istanze  da {tab[lab]['fonte']}")
y = lpc.sintetizza(seq, tab, f0)
lpc.scrivi_wav(os.path.join(out, "giro_allofoni.wav"), y)
print("ordine del giro:", " ".join(ordine))
print("\n".join(righe))
print(f"durata: {len(y) / lpc.FS:.1f} s")
