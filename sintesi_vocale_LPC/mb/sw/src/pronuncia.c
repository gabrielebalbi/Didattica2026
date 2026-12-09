/* pronuncia.c - dalle lettere agli allofoni dell'italiano (regole di lettura).
 *
 * La parola arriva normalizzata (minuscola, Latin-1). Regole principali:
 *   c, g + e/i -> tʃ, dʒ     ci, gi + vocale -> la i non si legge (ciao, giorno)
 *   ch, gh -> k, g           gn -> ɲ        gli (+ vocale) -> ʎ
 *   sc + e/i -> ʃ            sci + vocale -> ʃ (scienza)
 *   qu -> k w                cqu -> kː w    h muta
 *   doppie -> consonante lunga (tt -> tː, cc+e/i -> tʃː, rr -> rː)
 *   r -> ɾ                   s tra vocali o davanti a consonante sonora -> z, ss -> sː
 *   z -> ts, all'inizio di parola dz, zz -> tsː     x -> k s
 *   i, u non accentate davanti a vocale -> j, w      uo -> w ɔ (buono)
 *   è, ò -> ɛ, ɔ (aperte); é, ó e le vocali senza accento scritto -> chiuse
 * Poi l'accento (accento.c) segna una vocale con l'apostrofo: "b w ɔ n dʒ o' ɾ n o".
 */
#include <string.h>
#include "voce_testo.h"

#define MAX_FONEMI 64

typedef struct {
    const char *lab[MAX_FONEMI];
    int nucleo[MAX_FONEMI];     /* 1 = vocale che forma sillaba */
    int scritto[MAX_FONEMI];    /* 1 = vocale con accento scritto */
    int n;
} fonemi_t;

static void metti(fonemi_t *f, const char *lab, int nucleo, int scritto)
{
    if (f->n >= MAX_FONEMI) return;
    f->lab[f->n] = lab; f->nucleo[f->n] = nucleo; f->scritto[f->n] = scritto;
    f->n++;
}

/* vocale (con o senza accento) -> vocale base; 0 se non e' una vocale */
static int vocale(unsigned char c)
{
    switch (c) {
    case 'a': case 0xE0: case 0xE1: case 0xE2: case 0xE4: return 'a';
    case 'e': case 0xE8: case 0xE9: case 0xEA: case 0xEB: return 'e';
    case 'i': case 'y': case 0xEC: case 0xED: case 0xEE: case 0xEF: return 'i';
    case 'o': case 0xF2: case 0xF3: case 0xF4: case 0xF6: return 'o';
    case 'u': case 0xF9: case 0xFA: case 0xFB: case 0xFC: return 'u';
    }
    return 0;
}
static int accentata(unsigned char c) { return c >= 0xE0 && vocale(c); }
static int palatale(unsigned char c) { return vocale(c) == 'e' || vocale(c) == 'i'; }

/* "i" non accentata seguita da vocale dopo c, g, sc: serve solo a indicare il suono dolce */
static int i_muta(const unsigned char *p) { return p[0] == 'i' && vocale(p[1]); }

static const char *etichetta_vocale(unsigned char c, int dopo_w_da_u)
{
    switch (c) {
    case 0xE8: return "ɛ";
    case 0xF2: return "ɔ";
    }
    switch (vocale(c)) {
    case 'a': return "a";
    case 'e': return "e";
    case 'i': return "i";
    case 'o': return dopo_w_da_u ? "ɔ" : "o";
    default:  return "u";
    }
}

static int consonante_sonora(unsigned char c) { return c && strchr("bdglmnrv", c) != NULL; }

/* consonanti semplici e loro geminate */
static const char *semplice(unsigned char c, int doppia)
{
    switch (c) {
    case 'b': return doppia ? "bː" : "b";
    case 'd': return doppia ? "dː" : "d";
    case 'f': return doppia ? "fː" : "f";
    case 'l': return doppia ? "lː" : "l";
    case 'm': return doppia ? "mː" : "m";
    case 'n': return doppia ? "nː" : "n";
    case 'p': return doppia ? "pː" : "p";
    case 't': return doppia ? "tː" : "t";
    case 'v': return doppia ? "vː" : "v";
    case 'k': return doppia ? "kː" : "k";
    case 'j': return "j";
    case 'w': return "w";
    }
    return NULL;
}

/* lettere -> fonemi (senza accento) */
static void leggi_lettere(const unsigned char *s, fonemi_t *f)
{
    int i = 0, n = (int)strlen((const char *)s), w_da_u = 0;
    while (i < n) {
        unsigned char c = s[i], c1 = s[i + 1], c2 = c1 ? s[i + 2] : 0;
        int ultimo_w = w_da_u;
        w_da_u = 0;
        if (vocale(c)) {
            if ((c == 'i' || c == 'u') && vocale(c1)) {          /* semivocale */
                metti(f, c == 'i' ? "j" : "w", 0, 0);
                w_da_u = c == 'u';
            } else {
                metti(f, etichetta_vocale(c, ultimo_w), 1, accentata(c));
            }
            i++;
            continue;
        }
        switch (c) {
        case 'h': i++; break;
        case 'c':
            if (c1 == 'q') { metti(f, "kː", 0, 0); i += 2; break; }       /* acqua */
            if (c1 == 'c') {
                if (palatale(c2)) { metti(f, "tʃː", 0, 0); i += 2; if (i_muta(s + i)) i++; }
                else { metti(f, "kː", 0, 0); i += (c2 == 'h') ? 3 : 2; }
                break;
            }
            if (c1 == 'h') { metti(f, "k", 0, 0); i += 2; break; }
            if (palatale(c1)) { metti(f, "tʃ", 0, 0); i++; if (i_muta(s + i)) i++; break; }
            metti(f, "k", 0, 0); i++; break;
        case 'g':
            if (c1 == 'g') {
                if (palatale(c2)) { metti(f, "dʒː", 0, 0); i += 2; if (i_muta(s + i)) i++; }
                else { metti(f, "gː", 0, 0); i += (c2 == 'h') ? 3 : 2; }
                break;
            }
            if (c1 == 'h') { metti(f, "g", 0, 0); i += 2; break; }
            if (c1 == 'n') { metti(f, "ɲ", 0, 0); i += 2; break; }
            if (c1 == 'l' && c2 == 'i') {
                metti(f, "ʎ", 0, 0); i += 2;                 /* gli: la i resta solo se non segue vocale */
                if (i_muta(s + i)) i++;
                break;
            }
            if (palatale(c1)) { metti(f, "dʒ", 0, 0); i++; if (i_muta(s + i)) i++; break; }
            metti(f, "g", 0, 0); i++; break;
        case 's':
            if (c1 == 'c' && palatale(c2)) { metti(f, "ʃ", 0, 0); i += 2; if (i_muta(s + i)) i++; break; }
            if (c1 == 's') { metti(f, "sː", 0, 0); i += 2; break; }
            if ((i > 0 && vocale(s[i - 1]) && vocale(c1)) || consonante_sonora(c1)) metti(f, "z", 0, 0);
            else metti(f, "s", 0, 0);
            i++; break;
        case 'z':
            if (c1 == 'z') { metti(f, "tsː", 0, 0); i += 2; break; }
            metti(f, i == 0 ? "dz" : "ts", 0, 0); i++; break;
        case 'r':
            if (c1 == 'r') { metti(f, "rː", 0, 0); i += 2; break; }
            metti(f, "ɾ", 0, 0); i++; break;
        case 'q':
            metti(f, c1 == 'q' ? "kː" : "k", 0, 0); i += (c1 == 'q') ? 2 : 1; break;
        case 'x': metti(f, "k", 0, 0); metti(f, "s", 0, 0); i++; break;
        case 0xF1: metti(f, "ɲ", 0, 0); i++; break;                   /* ñ */
        case 0xE7: metti(f, "s", 0, 0); i++; break;                   /* ç */
        default: {
            const char *l = semplice(c, c1 == c);
            if (l) { metti(f, l, 0, 0); i += (c1 == c && strchr("bdflmnptvk", c)) ? 2 : 1; }
            else i++;                                                 /* lettera sconosciuta */
        }
        }
    }
}

/* scrittura con controllo dello spazio */
static int scrivi(char *out, int *len, int max, const char *s)
{
    int n = (int)strlen(s);
    if (*len + n > max - 1) return 0;
    memcpy(out + *len, s, n);
    *len += n;
    out[*len] = 0;
    return 1;
}

int parola_in_allofoni(const char *parola, char *out, int max)
{
    fonemi_t f;
    const char *riscritta = lessico(parola);
    const unsigned char *s = (const unsigned char *)(riscritta ? riscritta : parola);
    int i, k, nn = 0, scritto = -1, acc, len = 0, fine_consonante;
    if (max <= 0) return 0;
    out[0] = 0;
    f.n = 0;
    leggi_lettere(s, &f);
    for (i = 0; i < f.n; i++)
        if (f.nucleo[i]) { if (f.scritto[i]) scritto = nn; nn++; }
    fine_consonante = s[0] && !vocale(s[strlen((const char *)s) - 1]);
    acc = scegli_accento(nn, scritto, e_funzionale(parola), fine_consonante);
    for (i = 0, k = 0; i < f.n; i++) {
        if (i > 0 && !scrivi(out, &len, max, " ")) break;
        if (!scrivi(out, &len, max, f.lab[i])) break;
        if (f.nucleo[i]) { if (k == acc && !scrivi(out, &len, max, "'")) break; k++; }
    }
    return len;
}

int frase_in_token(const char *norm, char *tok, int max, int *domanda)
{
    const char *p = norm;
    char parola[64], allof[256];
    int len = 0, separatore = 0;      /* 0 nessuno, 1 '|', 2 '_' */
    *domanda = 0;
    if (max <= 0) return 0;
    tok[0] = 0;
    while (*p) {
        int n = 0;
        while (*p == ' ') p++;
        while (*p && *p != ' ') { if (n < (int)sizeof parola - 1) parola[n++] = *p; p++; }
        parola[n] = 0;
        if (n == 0) break;
        if (strcmp(parola, "?") == 0) { *domanda = 1; break; }
        if (strcmp(parola, ".") == 0) break;
        if (strcmp(parola, ",") == 0) { if (len > 0) separatore = 2; continue; }
        if (parola_in_allofoni(parola, allof, sizeof allof) == 0) continue;
        if (len > 0 && !scrivi(tok, &len, max, separatore == 2 ? " _ " : " | ")) break;
        if (!scrivi(tok, &len, max, allof)) break;
        separatore = 1;
    }
    while (*p == ' ') p++;
    return (int)(p - norm);
}
