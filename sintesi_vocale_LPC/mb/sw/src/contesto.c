/* contesto.c - scelta della variante allofonica secondo i suoni vicini
 * (stesse regole di lpc.contesto / lpc.risolvi in tools/lpc.py):
 *   vocali:     dipendono dalla consonante che precede
 *               s_ (pausa) sV (vocale) sL (labiale) sD (dentale) sP (palatale) sK (velare) sC (altro)
 *   consonanti: dipendono dalla vocale che segue
 *               d_ (pausa) dF (anteriore i e ɛ j) dA (a) dB (posteriore o ɔ u w) dC (consonante)
 * Se la variante di contesto non e' in tabella si usa quella generica ("a" invece di "a|sD").
 */
#include <string.h>
#include "voce_testo.h"

/* l'etichetta s (senza "ː") appartiene all'elenco? */
static int in(const char *s, const char *const *elenco)
{
    char base[16];
    size_t n = strlen(s);
    if (n >= sizeof base) return 0;
    strcpy(base, s);
    if (n >= 2 && strcmp(base + n - 2, "ː") == 0) base[n - 2] = 0;      /* "ː" e' 2 byte UTF-8 */
    for (; *elenco; elenco++) if (strcmp(base, *elenco) == 0) return 1;
    return 0;
}

static const char *const VOCALI[]    = { "a", "e", "ɛ", "i", "o", "ɔ", "u", NULL };
static const char *const LABIALI[]   = { "p", "b", "m", "f", "v", "w", NULL };
static const char *const DENTALI[]   = { "t", "d", "n", "s", "z", "l", "ɾ", "r", "ts", "dz", NULL };
static const char *const PALATALI[]  = { "tʃ", "dʒ", "ʃ", "ɲ", "ʎ", "j", NULL };
static const char *const VELARI[]    = { "k", "g", NULL };
static const char *const ANTERIORI[] = { "i", "e", "ɛ", "j", NULL };
static const char *const CENTRALI[]  = { "a", NULL };
static const char *const POSTERIORI[]= { "o", "ɔ", "u", "w", NULL };

static const allofono_t *cerca(const char *etichetta)
{
    int i;
    for (i = 0; i < N_ALLOFONI_TAB; i++)
        if (strcmp(ALLOFONI[i].etichetta, etichetta) == 0) return &ALLOFONI[i];
    return NULL;
}

const allofono_t *variante(const char *lab, const char *sx, const char *dx)
{
    char nome[32];
    const char *g;
    const allofono_t *a;
    if (in(lab, VOCALI)) {
        g = strcmp(sx, "_") == 0 ? "s_" : in(sx, VOCALI) ? "sV" : in(sx, LABIALI) ? "sL" :
            in(sx, DENTALI) ? "sD" : in(sx, PALATALI) ? "sP" : in(sx, VELARI) ? "sK" : "sC";
    } else {
        g = strcmp(dx, "_") == 0 ? "d_" : in(dx, ANTERIORI) ? "dF" : in(dx, CENTRALI) ? "dA" :
            in(dx, POSTERIORI) ? "dB" : "dC";
    }
    if (strlen(lab) + 4 < sizeof nome) {
        strcpy(nome, lab); strcat(nome, "|"); strcat(nome, g);
        a = cerca(nome);
        if (a) return a;
    }
    return cerca(lab);
}
