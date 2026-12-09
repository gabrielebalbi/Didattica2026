"""mostra_tabella.py - stampa guadagno (% del massimo) e sonorita' per frame degli allofoni dati.
Uso: python mostra_tabella.py <tabella.json> a o p t ...
"""
import json, sys

t = json.load(open(sys.argv[1], encoding="utf-8"))["allofoni"]
gm = max(f["g"] for a in t.values() for f in a["frame"])
for l in sys.argv[2:]:
    fr = t[l]["frame"]
    print(f"{l:3s} {t[l]['fonte']:18s} g%:", " ".join(f"{f['g'] / gm * 100:3.0f}" for f in fr),
          "| v:", " ".join(f"{f['v']:.1f}" for f in fr))
