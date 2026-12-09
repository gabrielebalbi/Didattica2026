"""controlla_g.py - distribuzione dei guadagni rispetto al fondo scala a 16 bit."""
import sys
import numpy as np
import lpc

lpc.CFG.update({"taglio": 0, "pavimento": 0.6, "liscia": 0})
tab = lpc.costruisci_tabella(sys.argv[1])[0]
S = float(sys.argv[2])
g = np.array([f["g"] * S for a in tab.values() for f in a["frame"]])
print(f"frame: {len(g)}, G>65535: {(g > 65535).sum()}, max G/65535 = {g.max() / 65535:.2f}, "
      f"percentili 50/90/99: {np.percentile(g, 50):.0f} {np.percentile(g, 90):.0f} {np.percentile(g, 99):.0f}")
top = sorted(((f["g"] * S, lab) for lab, a in tab.items() for f in a["frame"]), reverse=True)[:8]
print("piu' forti:", ", ".join(f"{lab} {v / 65535:.2f}" for v, lab in top))
