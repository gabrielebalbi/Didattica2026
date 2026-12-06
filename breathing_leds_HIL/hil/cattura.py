"""cattura.py - cattura fotogrammi dalla webcam per l'hardware-in-the-loop.

Uso:
  python cattura.py <cartella_out> [n_frame] [intervallo_s] [indice_camera] [x0 y0 x1 y1]
Salva frame_NNN.jpg, un provino (provino.jpg) e, se si da' la ROI (zona dei LED),
un provino ingrandito della ROI (provino_roi.jpg) e misure.csv con, per ogni frame:
  t, luminosita' max/media del verde e del blu nella ROI, centroide x dei pixel accesi.
"""
import sys, time, os
import cv2
import numpy as np

out = sys.argv[1]
n = int(sys.argv[2]) if len(sys.argv) > 2 else 1
dt = float(sys.argv[3]) if len(sys.argv) > 3 else 0.5
cam = int(sys.argv[4]) if len(sys.argv) > 4 else 0
roi = list(map(int, sys.argv[5:9])) if len(sys.argv) > 8 else None
os.makedirs(out, exist_ok=True)

cap = cv2.VideoCapture(cam, cv2.CAP_DSHOW)
if not cap.isOpened():
    sys.exit(f"camera {cam} non apribile")
cap.set(cv2.CAP_PROP_FRAME_WIDTH, 1280)
cap.set(cv2.CAP_PROP_FRAME_HEIGHT, 720)
espo = os.environ.get("ESPOSIZIONE")     # es. -8: esposizione manuale (DirectShow, log2 s)
if espo:
    cap.set(cv2.CAP_PROP_AUTO_EXPOSURE, 0.25)   # 0.25 = manuale con DSHOW
    cap.set(cv2.CAP_PROP_EXPOSURE, float(espo))
    print("esposizione:", cap.get(cv2.CAP_PROP_EXPOSURE))
for _ in range(15):                      # lascia stabilizzare l'esposizione
    cap.read()

frames, tempi = [], []
t0 = time.perf_counter()
for i in range(n):
    target = t0 + i * dt
    while time.perf_counter() < target:
        cap.grab()                       # svuota il buffer: frame sempre freschi
    ok, f = cap.read()
    if not ok:
        sys.exit("lettura frame fallita")
    tempi.append(time.perf_counter() - t0)
    frames.append(f)
cap.release()


def etichetta(img, i, t, scala=0.9):
    img = img.copy()
    cv2.putText(img, f"{i:03d} t={t:5.2f}s", (5, int(30 * scala)), cv2.FONT_HERSHEY_SIMPLEX,
                scala, (0, 255, 255), 2)
    return img


def provino(imgs, nome, cols=6, size=(320, 180)):
    th = [cv2.resize(x, size) for x in imgs]
    while len(th) % cols:
        th.append(np.zeros_like(th[0]))
    rows = [np.hstack(th[r:r + cols]) for r in range(0, len(th), cols)]
    cv2.imwrite(os.path.join(out, nome), np.vstack(rows))


for i, (f, t) in enumerate(zip(frames, tempi)):
    cv2.imwrite(os.path.join(out, f"frame_{i:03d}.jpg"), etichetta(f, i, t))
if n > 1:
    provino([etichetta(f, i, t) for i, (f, t) in enumerate(zip(frames, tempi))], "provino.jpg")

if roi:
    x0, y0, x1, y1 = roi
    crops = [f[y0:y1, x0:x1] for f in frames]
    w, h = x1 - x0, y1 - y0
    k = max(1, 320 // w)
    provino([etichetta(cv2.resize(c, (w * k, h * k), interpolation=cv2.INTER_CUBIC), i, t, 0.5)
             for i, (c, t) in enumerate(zip(crops, tempi))], "provino_roi.jpg",
            cols=4, size=(w * k, h * k))
    with open(os.path.join(out, "misure.csv"), "w") as fo:
        fo.write("i,t,G_max,G_media,B_max,B_media,x_centro\n")
        for i, (c, t) in enumerate(zip(crops, tempi)):
            b, g = c[:, :, 0].astype(float), c[:, :, 1].astype(float)
            luce = c.astype(float).max(axis=2)
            acc = luce > 200                        # pixel "accesi"
            xc = (np.nonzero(acc)[1].mean() + x0) if acc.any() else float("nan")
            fo.write(f"{i},{t:.2f},{g.max():.0f},{g.mean():.1f},{b.max():.0f},{b.mean():.1f},{xc:.1f}\n")
print(f"{n} frame salvati in {out}")
