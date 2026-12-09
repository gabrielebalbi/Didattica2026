"""modello_fisso.py - modello bit-true (aritmetica intera, identica alla FPGA) del sintetizzatore
LPC allofonico, generatore delle ROM VHDL e dei campioni di riferimento per il testbench.

Uso: python modello_fisso.py <cartella_elsa> <cartella_rtl> <cartella_out> "<frase allofonica>" [?]

Formati (tutti interi):
  frame di tabella: k1..k10 Q15 (16 bit con segno), G (16 bit senza segno),
                    av = 256*sqrt(v) (9 bit), an = 256*sqrt(3*(1-v)) (9 bit)
  voce di frase:    id variante (8 bit, 255 = pausa), n frame (8 bit),
                    passo Q8 = floor(len*256/n) (16 bit), periodo di pitch Q8 in campioni (16 bit)
Per campione (n = 0..79 nel frame, frac = n*819 ~ n/80 in Q16):
  G   = Gp + ((Gc-Gp)*frac >> 16)                    k_m = kp + ((kc-kp)*frac >> 16)
  imp = SQRT_LUT[periodo] (Q4) sull'impulso, 0 altrove      rumore = LFSR16 - 32768
  eu  = av*imp + (an*rumore >> 11)                   (Q12)
  e   = sat24((G*eu) >> 12)
  traliccio m = 10..1: f = sat24(f - (k_m*b[m-1] >> 15)); b[m] = sat24(b[m-1] + (k_m*f >> 15)); b[0] = f
  d   = sat24(f + d - (d >> 4))                      (de-enfasi 1/(1-0.9375 z^-1))
  out = sat16(d >> 8)
"""
import json, os, sys
import numpy as np
import lpc, valuta

HOP, P = 80, 10
FRAC = 819
PAUSA = 255
SQRT_LUT = [int(round(16 * np.sqrt(p))) if p > 0 else 0 for p in range(128)]


def sat(x, bit):
    lo, hi = -(1 << (bit - 1)), (1 << (bit - 1)) - 1
    return lo if x < lo else hi if x > hi else x


def quantizza_tabella(tab, S):
    ids = sorted(tab)                                    # id = posizione nell'ordinamento
    frames, indice = [], []
    for lab in ids:
        start = len(frames)
        for f in tab[lab]["frame"]:
            kq = [sat(int(round(k * 32768)), 16) for k in f["k"]]
            G = min(65535, int(round(f["g"] * S)))
            av = int(round(256 * np.sqrt(f["v"])))
            an = int(round(256 * np.sqrt(3 * (1 - f["v"]))))
            frames.append((kq, G, av, an))
        indice.append((start, len(tab[lab]["frame"])))
    return ids, frames, indice


def compila_frase(tab, ids, seq):
    """seq: (etichetta, fattore_durata, f0). Varianti di contesto risolte qui (offline)."""
    var = lpc.risolvi(tab, [s[0] for s in seq])
    voci = []
    for (lab0, fd, f0), lab in zip(seq, var):
        per = int(round(8000 / f0 * 256))
        if lab == "_":
            voci.append((PAUSA, max(1, int(round(8 * fd))), 0, per))
            continue
        L = len(tab[lab]["frame"])
        n = max(1, int(round(L * fd)))
        voci.append((ids.index(lab), n, (L * 256) // n, per))
    return voci, var


def sintetizza_fisso(voci, frames, indice, sh_e=12, sh_o=8):
    """Simulazione bit-true. Restituisce la lista dei campioni out (int16)."""
    zero = ([0] * P, 0, 0, 0)
    prev = zero
    b = [0] * (P + 1)
    d, fase, lfsr = 0, 0, 0xACE1
    out = []
    for vid, nfr, passo, per in voci:
        for j in range(nfr):
            if vid == PAUSA:
                cur = zero
            else:
                start, L = indice[vid]
                cur = frames[start + min((j * passo) >> 8, L - 1)]
            kp, Gp, _, _ = prev
            kc, Gc, av, an = cur
            for n in range(HOP):
                frac = n * FRAC
                G = Gp + (((Gc - Gp) * frac) >> 16)
                fase += 256
                imp = 0
                if fase >= per:
                    fase -= per
                    imp = SQRT_LUT[per >> 8]
                lsb = lfsr & 1                            # LFSR di Galois a 16 bit, maschera 0xB400
                lfsr >>= 1
                if lsb:
                    lfsr ^= 0xB400
                rum = lfsr - 32768
                eu = av * imp + ((an * rum) >> 11)
                f_ = sat((G * eu) >> sh_e, 24)
                for m in range(P, 0, -1):
                    k = kp[m - 1] + (((kc[m - 1] - kp[m - 1]) * frac) >> 16)
                    f_ = sat(f_ - ((k * b[m - 1]) >> 15), 24)
                    b[m] = sat(b[m - 1] + ((k * f_) >> 15), 24)
                b[0] = f_
                d = sat(f_ + d - (d >> 4), 24)
                out.append(sat(d >> sh_o, 16))
            prev = cur
    return out


def scrivi_vhdl(path, ids, frames, indice, voci, var, sh_e, sh_o):
    def slv(v, w):
        return '"' + format(v & ((1 << w) - 1), f"0{w}b") + '"'
    with open(path, "w", encoding="utf-8") as f:
        f.write("-- lpc_rom_pkg.vhd - GENERATO da tools/modello_fisso.py: non modificare a mano.\n")
        f.write("-- Tabella allofonica LPC (Elsa, 8 kHz, ordine 10) e frase obiettivo.\n")
        f.write(f"-- Frase: {' '.join(var)}\n\n")
        f.write("library ieee;\nuse ieee.std_logic_1164.all;\n\npackage lpc_rom_pkg is\n")
        f.write(f"  constant N_FRAME : natural := {len(frames)};\n")
        f.write(f"  constant N_ALLOFONI : natural := {len(ids)};\n")
        f.write(f"  constant N_VOCI : natural := {len(voci)};\n")
        f.write(f"  constant SH_E : natural := {sh_e};  -- e = (G*eu) >> SH_E\n")
        f.write(f"  constant SH_O : natural := {sh_o};  -- uscita = d >> SH_O\n")
        f.write("  -- frame: k1..k10 (16 bit ciascuno, k1 nei bit bassi), G 16, av 9, an 9 = 194 bit\n")
        f.write("  subtype frame_t is std_logic_vector(193 downto 0);\n")
        f.write("  type tab_t is array (0 to N_FRAME - 1) of frame_t;\n")
        f.write("  -- indice: inizio (11 bit) & lunghezza (5 bit)\n")
        f.write("  type idx_t is array (0 to 255) of std_logic_vector(15 downto 0);\n")
        f.write("  -- voce: id 8 & n frame 8 & passo Q8 16 & periodo Q8 16\n")
        f.write("  type frase_t is array (0 to N_VOCI - 1) of std_logic_vector(47 downto 0);\n")
        f.write("  type lut_t is array (0 to 127) of std_logic_vector(7 downto 0);\n")
        f.write("  constant TAB : tab_t := (\n")
        for i, (kq, G, av, an) in enumerate(frames):
            bits = format(an & 511, "09b") + format(av & 511, "09b") + format(G, "016b") + \
                "".join(format(k & 0xFFFF, "016b") for k in reversed(kq))
            f.write(f'    "{bits}"' + ("," if i < len(frames) - 1 else "") + "\n")
        f.write("  );\n  constant IDX : idx_t := (\n")
        for i, (s, L) in enumerate(indice):
            f.write(f"    {i} => {slv((s << 5) | L, 16)},  -- {ids[i]}\n")
        f.write('    others => (others => \'0\')\n  );\n  constant FRASE : frase_t := (\n')
        for i, (vid, n, ps, per) in enumerate(voci):
            f.write(f"    {slv((vid << 40) | (n << 32) | (ps << 16) | per, 48)}"
                    + ("," if i < len(voci) - 1 else "") + f"  -- {var[i]}\n")
        f.write("  );\n  constant SQRT_LUT : lut_t := (\n")
        f.write(",\n".join(f"    {slv(v, 8)}" for v in SQRT_LUT) + "\n  );\nend package;\n")


def scrivi_c(dir_src, dir_test, ids, indice, voci, testo, domanda):
    """File C per il MicroBlaze: tabella delle varianti (etichetta, id, n frame) e,
    per i test su PC, i token e i comandi attesi della frase obiettivo."""
    os.makedirs(dir_src, exist_ok=True); os.makedirs(dir_test, exist_ok=True)
    with open(os.path.join(dir_src, "allofoni_tab.c"), "w", encoding="utf-8", newline="\n") as f:
        f.write("/* allofoni_tab.c - GENERATO da tools/modello_fisso.py: non modificare a mano.\n"
                " * Varianti allofoniche della tabella LPC: etichetta (UTF-8), id (= indice IDX\n"
                " * nella ROM della periferica), numero di frame da 10 ms. */\n")
        f.write('#include "voce_testo.h"\n\nconst allofono_t ALLOFONI[] = {\n')
        for i, lab in enumerate(ids):
            f.write(f'  {{"{lab}", {i}, {indice[i][1]}}},\n')
        f.write(f"}};\nconst int N_ALLOFONI_TAB = {len(ids)};\n")
    with open(os.path.join(dir_test, "atteso_c00.h"), "w", encoding="utf-8", newline="\n") as f:
        f.write("/* atteso_c00.h - GENERATO da tools/modello_fisso.py: token e comandi attesi\n"
                " * per la frase obiettivo (riferimento dei test C su PC). */\n")
        f.write(f'static const char *ATTESO_TOK = "{" ".join(testo.split())}";\n')
        f.write(f"static const int ATTESO_DOMANDA = {1 if domanda else 0};\n")
        f.write("static const lpc_cmd_t ATTESO_CMD[] = {\n")
        f.write("".join(f"  {{{v}, {n}, {p}, {r}}},\n" for v, n, p, r in voci))
        f.write(f"}};\nstatic const int N_ATTESO = {len(voci)};\n")


if __name__ == "__main__":
    src, rtl, out = sys.argv[1:4]
    testo = sys.argv[4]
    domanda = len(sys.argv) > 5 and sys.argv[5] == "?"
    os.makedirs(out, exist_ok=True)
    lpc.CFG.update({"taglio": 0, "pavimento": 0.6, "liscia": 0, "eccitazione": "impulso"})
    tab = lpc.costruisci_tabella(src)[0]
    seq = valuta.sequenza(tab, testo, domanda)
    # scala dei guadagni: il frame piu' forte al 95% dei 16 bit (nessuna saturazione)
    gmax = max(f["g"] for a in tab.values() for f in a["frame"])
    S = 0.95 * 65535 / gmax
    ids, frames, indice = quantizza_tabella(tab, S)
    voci, var = compila_frase(tab, ids, seq)
    # sh_e: picco di d tra 2^21 e 2^22 (margine 2x-4x sui 24 bit); sh_o: uscita ~70% di 16 bit
    sh_e, sh_o = 12, 0
    for _ in range(8):
        y = sintetizza_fisso(voci, frames, indice, sh_e, 8)
        pd = max(abs(v) for v in y) * 256        # out a 16 bit con sh_o = 8
        if pd >= (1 << 22) - 1:
            sh_e += 1
        elif pd < (1 << 21):
            sh_e -= 1
        else:
            break
    while (pd >> sh_o) > 0.7 * 32768:
        sh_o += 1
    y = sintetizza_fisso(voci, frames, indice, sh_e, sh_o)
    Gmax = max(fr[1] for fr in frames)
    print(f"sh_e = {sh_e}, sh_o = {sh_o}, picco d = {pd} (<2^23), S = {S:.1f}, G max = {Gmax} (<65536), picco out = {max(abs(v) for v in y)} (<32768)")
    print(f"frame in tabella: {len(frames)}, allofoni: {len(ids)}, voci di frase: {len(voci)}, "
          f"campioni: {len(y)} ({len(y) / 8000:.2f} s)")
    assert len(frames) < 2048 and max(L for _, L in indice) < 32 and Gmax < 65536
    scrivi_vhdl(os.path.join(rtl, "lpc_rom_pkg.vhd"), ids, frames, indice, voci, var, sh_e, sh_o)
    radice = os.path.dirname(os.path.abspath(rtl))
    scrivi_c(os.path.join(radice, "mb", "sw", "src"), os.path.join(radice, "mb", "sw", "test"),
             ids, indice, voci, testo, domanda)
    with open(os.path.join(out, "riferimento.txt"), "w") as f:
        f.write("\n".join(str(v) for v in y) + "\n")
    lpc.scrivi_wav(os.path.join(out, "frase_fisso.wav"), np.array(y, dtype=float))
    # confronto con il modello in virgola mobile (stessa tabella, senza lisciatura)
    yf = lpc.sintetizza(seq, tab)
    rif = valuta.mfcc(lpc.leggi_wav(os.path.join(src, "c00.wav")))
    print(f"MCD vs Elsa: virgola mobile {valuta.dtw_mcd(valuta.mfcc(yf), rif):.1f}, "
          f"bit-true {valuta.dtw_mcd(valuta.mfcc(np.array(y, float)), rif):.1f}")
