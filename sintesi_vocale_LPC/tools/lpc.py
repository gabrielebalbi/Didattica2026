"""lpc.py - analisi LPC del corpus di Elsa, tabella allofonica e sintetizzatore di riferimento.

Convenzioni: fs = 8 kHz, frame 10 ms (80 campioni), finestra di Hamming 30 ms,
pre-enfasi 0.9375, ordine 10. A(z) = 1 + sum a_i z^-i, coefficienti di riflessione k_i
dalla ricorsione di Levinson-Durbin; sintesi con filtro a traliccio (stesso schema della FPGA).
"""
import csv, glob, json, os, wave
import numpy as np

FS, HOP, WIN, P, PRE = 8000, 80, 240, 10, 0.9375

# scelte del modello, regolate con valuta.py (distanza mel-cepstrale da Elsa)
CFG = {
    "taglio": 0,          # parte stazionaria: si tolgono len/taglio frame per lato (0 = niente)
    "pavimento": 0.6,     # guadagno minimo di vocali/sonoranti, frazione del massimo
    "liscia": 1,          # semiampiezza (frame) della media mobile dei LAR
    "eccitazione": "impulso",   # "impulso" oppure "liscio" (impulso filtrato, meno brillante)
}
_cache = {}


# ---------------------------------------------------------------- I/O
def leggi_wav(path):
    with wave.open(path) as w:
        assert w.getframerate() == FS and w.getsampwidth() == 2
        return np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(float) / 32768


def scrivi_wav(path, x):
    y = np.clip(x / max(1e-9, np.abs(x).max()) * 0.9, -1, 1)
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(FS)
        w.writeframes((y * 32767).astype(np.int16).tobytes())


def leggi_fonemi(path):
    """Eventi di Elsa -> lista (inizio_s, durata_s, etichetta). Le posizioni di SAPI sono in
    scala 1/2 (verificato sull'inviluppo d'energia), le durate no. Eventi con la stessa
    posizione si fondono: d+͡+ʒ -> dʒ, t+ː -> tː."""
    ev = []
    with open(path, encoding="utf-8") as f:
        for r in csv.DictReader(f):
            pos, dur, fon = int(r["inizio_ms"]), int(r["durata_ms"]), r["fonema"]
            if r["unicode"] == "U+0004" or fon in ("", "."):
                fon = "_"                                  # pausa
            if ev and ev[-1][0] == pos and fon != "_" and ev[-1][2] != "_":
                ev[-1][2] += fon
            else:
                ev.append([pos, dur, fon])
    return [(2 * p / 1000, d / 1000, f.replace("͡", "")) for p, d, f in ev]


# ---------------------------------------------------------------- LPC
def levinson(r, p=P):
    a = np.zeros(p + 1); a[0] = 1.0
    k = np.zeros(p); e = r[0]
    for i in range(1, p + 1):
        acc = r[i] + np.dot(a[1:i], r[i - 1:0:-1])
        ki = -acc / e
        a[1:i] = a[1:i] + ki * a[i - 1:0:-1]
        a[i] = ki
        k[i - 1] = ki
        e *= (1 - ki * ki)
    return a, k, e


def analizza_file(path):
    if path not in _cache:
        _cache[path] = analizza(leggi_wav(path))
    return _cache[path]


def analizza(x):
    """Frame ogni 10 ms: (k[10], guadagno, sonorita' 0..1, pitch_hz)."""
    xp = np.append(x[0], x[1:] - PRE * x[:-1])
    w = np.hamming(WIN)
    lagw = np.exp(-0.5 * (2 * np.pi * 60 * np.arange(P + 1) / FS) ** 2)   # lag window 60 Hz
    frames = []
    for c in range(WIN // 2, len(x) - WIN // 2, HOP):
        seg = xp[c - WIN // 2: c + WIN // 2] * w
        r = np.array([np.dot(seg[:WIN - i], seg[i:]) for i in range(P + 1)]) / np.sum(w * w)
        r *= lagw; r[0] *= 1.0001                                          # rumore bianco
        if r[0] < 1e-9:
            frames.append((np.zeros(P), 0.0, 0.0, 0.0)); continue
        _, k, e = levinson(r)
        g = np.sqrt(max(e, 0))
        # sonorita': picco dell'autocorrelazione normalizzata del segnale (non pre-enfatizzato)
        s = x[c - WIN // 2: c + WIN // 2] * w
        ac = np.correlate(s, s, "full")[WIN - 1:]
        lo, hi = FS // 400, FS // 70
        lag = lo + int(np.argmax(ac[lo:hi]))
        v = ac[lag] / ac[0] if ac[0] > 0 else 0.0
        frames.append((k, g, float(np.clip(v, 0, 1)), FS / lag))
    return frames


# ---------------------------------------------------------------- classi fonetiche
VOCALI = set("aeɛioɔu")
SONORANTI = {"j", "w", "m", "n", "ɲ", "l", "ʎ", "ɾ", "r"}
FRIC_SORDE = {"f", "s", "ʃ"}
FRIC_SONORE = {"v", "z"}
OCCL_SORDE = {"p", "t", "k"}
OCCL_SONORE = {"b", "d", "g"}
AFFR_SORDE = {"tʃ", "ts"}
AFFR_SONORE = {"dʒ", "dz"}


def classe(lab):
    base = lab.replace("ː", "")
    for nome, ins in [("vocale", VOCALI), ("sonorante", SONORANTI), ("fric_sorda", FRIC_SORDE),
                      ("fric_sonora", FRIC_SONORE), ("occl_sorda", OCCL_SORDE),
                      ("occl_sonora", OCCL_SONORE), ("affr_sorda", AFFR_SORDE),
                      ("affr_sonora", AFFR_SONORE)]:
        if base in ins:
            return nome
    return "altro"


# sonorita' dell'eccitazione per classe: 1 = impulsi glottali, 0 = rumore, in mezzo = miscela
SONORITA = {"vocale": 1.0, "sonorante": 1.0, "fric_sorda": 0.0, "fric_sonora": 0.5,
            "occl_sorda": 0.0, "occl_sonora": 1.0, "affr_sorda": 0.0, "affr_sonora": 0.5, "altro": 1.0}


LABIALI = {"p", "b", "m", "f", "v", "w"}
DENTALI = {"t", "d", "n", "s", "z", "l", "ɾ", "r", "ts", "dz"}
PALATALI = {"tʃ", "dʒ", "ʃ", "ɲ", "ʎ", "j"}
VELARI = {"k", "g"}


def contesto(lab, sx, dx):
    """Variante allofonica: le consonanti dipendono dalla vocale che segue (anteriore F,
    centrale A, posteriore B, consonante C, pausa _), le vocali dal luogo di articolazione
    della consonante che precede (labiale L, dentale D, palatale P, velare K, vocale V, pausa _)."""
    if classe(lab) == "vocale":
        s = sx.replace("ː", "")
        g = ("_" if s == "_" else "V" if s in VOCALI else "L" if s in LABIALI else
             "D" if s in DENTALI else "P" if s in PALATALI else "K" if s in VELARI else "C")
        return "s" + g
    d = dx.replace("ː", "")
    g = ("_" if d == "_" else "F" if d in {"i", "e", "ɛ", "j"} else "A" if d == "a" else
         "B" if d in {"o", "ɔ", "u", "w"} else "C")
    return "d" + g


def risolvi(tab, labs):
    """Per ogni allofono della sequenza sceglie la variante di contesto, se esiste in tabella."""
    out = []
    for i, l in enumerate(labs):
        if l == "_":
            out.append(l); continue
        sx = labs[i - 1] if i > 0 else "_"
        dx = labs[i + 1] if i + 1 < len(labs) else "_"
        v = f"{l}|{contesto(l, sx, dx)}"
        out.append(v if v in tab else l)
    return out


def k2lar(k):
    k = np.clip(k, -0.999, 0.999)
    return np.log((1 - k) / (1 + k))


def lar2k(l):
    return (1 - np.exp(l)) / (1 + np.exp(l))


def ricampiona(seg, n):
    """Porta una sequenza di frame a n frame (normalizzazione temporale)."""
    idx = np.linspace(0, len(seg) - 1, n)
    return [seg[int(round(i))] for i in idx]


# ---------------------------------------------------------------- tabella
def costruisci_tabella(cartella):
    """Tabella allofonica v2: media sulle istanze (dominio LAR, guadagno in log), eccitazione
    decisa dalla classe fonetica, occlusive = chiusura (silenzio) + esplosione."""
    istanze = {}
    for wavp in sorted(glob.glob(os.path.join(cartella, "c*.wav"))):
        fr = analizza_file(wavp)
        fon = leggi_fonemi(wavp[:-4] + ".csv")
        for j, (t0, d, lab) in enumerate(fon):
            if lab == "_":
                continue
            i0 = int(round((t0 - WIN / 2 / FS) * FS / HOP)) + 1
            i1 = int(round((t0 + d - WIN / 2 / FS) * FS / HOP)) + 1
            seg = fr[max(0, i0):min(len(fr), i1)]
            if len(seg) >= 2:
                sx = fon[j - 1][2] if j > 0 else "_"
                dx = fon[j + 1][2] if j + 1 < len(fon) else "_"
                inst = (os.path.basename(wavp), t0, seg)
                istanze.setdefault(lab, []).append(inst)                     # generico
                istanze.setdefault(f"{lab}|{contesto(lab, sx, dx)}", []).append(inst)  # variante
    tab = {}
    for lab, ist in sorted(istanze.items()):
        cl = classe(lab.split("|")[0])
        durs = np.array([len(s) for _, _, s in ist])
        n = int(np.median(durs))
        occl = cl.startswith("occl") or cl.startswith("affr")
        if occl or len(ist) < 3:
            # occlusive e allofoni rari: istanza singola (la media sfocerebbe l'esplosione)
            scelta = ist[int(np.argmin(np.abs(durs - np.median(durs))))]
            frames = [(np.array(k), g) for k, g, _, _ in scelta[2]]
            fonte = f"{scelta[0]} @ {scelta[1]:.2f}s"
        else:
            # medoide: l'istanza reale piu' vicina (distanza LAR) a tutte le altre.
            # La media vera allargherebbe le formanti e renderebbe le vocali "piatte".
            lars = np.array([[k2lar(k) for k, _, _, _ in ricampiona(s, n)] for _, _, s in ist])
            dist = ((lars[:, None] - lars[None, :]) ** 2).mean(axis=(2, 3)).sum(axis=1)
            im = int(np.argmin(dist))
            scelta = ist[im]
            frames = [(np.array(k), g) for k, g, _, _ in scelta[2]]
            if CFG["taglio"] and cl in ("vocale", "sonorante", "fric_sorda", "fric_sonora") and len(frames) >= 4:
                # solo la parte stazionaria centrale (via le transizioni del contesto
                # d'origine), riportata alla durata mediana: le transizioni le rifa' la sintesi
                q = len(frames) // CFG["taglio"]
                frames = ricampiona(frames[q:len(frames) - q], n)
            fonte = f"medoide di {len(ist)} ({scelta[0]} @ {scelta[1]:.2f}s)"
        g = np.array([f[1] for f in frames])
        if cl in ("vocale", "sonorante"):
            g = np.maximum(g, CFG["pavimento"] * g.max())                  # niente buchi ai bordi
        if occl:
            # chiusura: frame deboli prima del picco -> silenzio; geminata = chiusura doppia
            # tutto cio' che precede la salita finale dell'esplosione e' chiusura (anche la
            # coda della vocale precedente rimasta nel taglio)
            ip = len(g) // 2 + int(np.argmax(g[len(g) // 2:]))   # esplosione: seconda meta'
            j = ip
            while j > 0 and g[j - 1] < g[j] and g[j - 1] > 0.15 * g.max():
                j -= 1
            g[:j] = 0.0
        v = SONORITA[cl]
        tab[lab] = {"classe": cl, "fonte": fonte, "n_istanze": len(ist),
                    "frame": [{"k": [round(float(x), 5) for x in k], "g": round(float(gi), 6),
                               "v": (0.25 if (occl and cl.endswith("sonora") and gi == 0) else v)}
                              for (k, _), gi in zip(frames, g)]}
    # geminate: dalla consonante semplice, allungando la chiusura (occlusive/affricate)
    # o l'intero suono (fricative, sonoranti). Le istanze di Elsa sono poche e tagliate male.
    for lab in [l for l in tab if "ː" in l.split("|")[0]]:
        base = lab.replace("ː", "")
        if base not in tab:
            base = base.split("|")[0]              # variante semplice assente: generico
        if base not in tab:
            continue
        fr = [dict(f) for f in tab[base]["frame"]]
        if tab[base]["classe"].startswith(("occl", "affr")):
            chiusi = [f for f in fr if f["g"] == 0.0]
            fr = chiusi + fr                                    # chiusura doppia
        else:
            fr = ricampiona(fr, int(round(len(fr) * 1.7)))
            fr = [dict(f) for f in fr]
        tab[lab] = dict(tab[base], frame=fr, fonte=f"da {base} (geminata)")
    # normalizzazione del livello: ogni allofono al livello tipico della sua classe
    picchi = {}
    for lab, a in tab.items():
        picchi.setdefault(a["classe"], []).append(max(f["g"] for f in a["frame"]))
    for lab, a in tab.items():
        rif = np.median(picchi[a["classe"]])
        s = rif / max(1e-9, max(f["g"] for f in a["frame"]))
        s = float(np.clip(s, 0.5, 2.0))                        # correzione limitata a +-6 dB
        for f in a["frame"]:
            f["g"] = round(f["g"] * s, 6)
    pitch = [f[3] for wavp in glob.glob(os.path.join(cartella, "c*.wav"))
             for f in analizza_file(wavp) if f[2] > 0.5 and f[1] > 1e-3]
    return tab, float(np.median(pitch))


def costruisci_tabella_v1(cartella):
    istanze = {}
    for wavp in sorted(glob.glob(os.path.join(cartella, "c*.wav"))):
        x = leggi_wav(wavp)
        fr = analizza(x)
        for t0, d, lab in leggi_fonemi(wavp[:-4] + ".csv"):
            if lab == "_":
                continue
            i0 = int(round((t0 - WIN / 2 / FS) * FS / HOP)) + 1
            i1 = int(round((t0 + d - WIN / 2 / FS) * FS / HOP)) + 1
            seg = fr[max(0, i0):min(len(fr), i1)]
            if len(seg) >= 2:
                istanze.setdefault(lab, []).append((os.path.basename(wavp), t0, seg))
    tab = {}
    for lab, ist in sorted(istanze.items()):
        durs = np.array([len(s) for _, _, s in ist])
        scelta = ist[int(np.argmin(np.abs(durs - np.median(durs))))]   # istanza di durata mediana
        tab[lab] = {
            "fonte": f"{scelta[0]} @ {scelta[1]:.2f}s", "n_istanze": len(ist),
            "frame": [{"k": [round(float(v), 5) for v in k], "g": round(float(g), 6),
                       "v": round(v, 3)} for k, g, v, _ in scelta[2]],
        }
    pitch = [f[3] for wavp in glob.glob(os.path.join(cartella, "c*.wav"))
             for f in analizza_file(wavp) if f[2] > 0.5 and f[1] > 1e-3]
    return tab, float(np.median(pitch))


# ---------------------------------------------------------------- sintesi
def sintetizza(sequenza, tab, f0=200.0, seed=1):
    """sequenza: lista di (etichetta, fattore_durata, f0_hz). Restituisce i campioni."""
    rng = np.random.default_rng(seed)
    frames = []                                     # (k, g, v, f0)
    varianti = risolvi(tab, [s[0] for s in sequenza]) if CFG.get("varianti", True) else \
        [s[0] for s in sequenza]
    for (_, fd, f), lab in zip(sequenza, varianti):
        if lab == "_":
            frames += [(np.zeros(P), 0.0, 0.0, f, False)] * max(1, int(round(8 * fd)))
            continue
        fr = tab[lab]["frame"]
        n = max(1, int(round(len(fr) * fd)))
        liscia = tab[lab].get("classe", "") in ("vocale", "sonorante", "fric_sonora")
        for j in range(n):
            q = fr[min(len(fr) - 1, int(j * len(fr) / n))]
            frames.append((np.array(q["k"]), q["g"], q["v"], f, liscia))
    # transizioni coarticolatorie: media mobile su 5 frame (50 ms) dei LAR, solo tra frame
    # "lisci" (vocali, sonoranti, fricative sonore): chiusure ed esplosioni restano nette
    lar = np.array([k2lar(fr_[0]) for fr_ in frames])
    out = []
    for i, fr_ in enumerate(frames):
        if fr_[4]:
            h = CFG["liscia"]
            vic = [j for j in range(i - h, i + h + 1) if 0 <= j < len(frames) and frames[j][4]]
            k = lar2k(lar[vic].mean(axis=0))
        else:
            k = fr_[0]
        out.append((k, fr_[1], fr_[2], fr_[3]))
    frames = out
    y = np.zeros(len(frames) * HOP)
    b = np.zeros(P + 1)                              # stato del traliccio
    fase, de = 0.0, 0.0
    storia = (0.0, 0.0, 0.0)
    prev = frames[0]
    for i, cur in enumerate(frames):
        for n in range(HOP):
            a = n / HOP                              # interpolazione lineare tra frame
            k = (1 - a) * prev[0] + a * cur[0]
            g = (1 - a) * prev[1] + a * cur[1]
            v = cur[2]
            per = FS / cur[3]
            fase += 1
            imp = np.sqrt(per) if fase >= per else 0.0
            if fase >= per:
                fase -= per
            if CFG["eccitazione"] == "liscio":       # impulso -> [0.5 0.7 0.5] (energia ~1)
                storia = (storia[1], storia[2], imp)
                imp = 0.5 * storia[2] + 0.7 * storia[1] + 0.5 * storia[0]
            vd = v                                   # sonorita' dalla classe fonetica
            e = g * (np.sqrt(vd) * imp + np.sqrt(1 - vd) * rng.standard_normal())
            # traliccio: f_{i-1} = f_i - k_i b_{i-1}[n-1] ; b_i = b_{i-1}[n-1] + k_i f_{i-1}
            f_ = e
            for m in range(P, 0, -1):
                f_ = f_ - k[m - 1] * b[m - 1]
                b[m] = b[m - 1] + k[m - 1] * f_
            b[0] = f_
            de = f_ + PRE * de                       # de-enfasi
            y[i * HOP + n] = de
        prev = cur
    return y


def autotest():
    """Il traliccio deve coincidere con il filtro 1/A(z) in forma diretta."""
    rng = np.random.default_rng(0)
    x = rng.standard_normal(4000)
    _, k, _ = levinson(np.array([np.dot(x[:len(x) - i], x[i:]) for i in range(P + 1)]))
    a = levinson(np.array([np.dot(x[:len(x) - i], x[i:]) for i in range(P + 1)]))[0]
    e = rng.standard_normal(500)
    yd = np.zeros(500)
    for n in range(500):
        yd[n] = e[n] - sum(a[i] * yd[n - i] for i in range(1, P + 1) if n - i >= 0)
    b = np.zeros(P + 1); yl = np.zeros(500)
    for n in range(500):
        f_ = e[n]
        for m in range(P, 0, -1):
            f_ = f_ - k[m - 1] * b[m - 1]
            b[m] = b[m - 1] + k[m - 1] * f_
        b[0] = f_; yl[n] = f_
    err = np.abs(yd - yl).max()
    assert err < 1e-9, err
    return err
