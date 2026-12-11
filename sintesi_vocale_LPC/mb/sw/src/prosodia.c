/* prosodia.c - durata e intonazione: dai token di una frase ai comandi per la periferica.
 * Riproduce esattamente valuta.sequenza() e modello_fisso.compila_frase() (tools/):
 *   - f0 scende da 250 a 200 Hz lungo la frase (declinazione);
 *   - la vocale accentata dura 1,5 volte ed e' 25 Hz piu' acuta;
 *   - nelle domande l'ultima parola risale da 205 fino a 300 Hz;
 *   - pausa di 2 frame all'inizio, 4 alla fine, 3 per ogni virgola ('_');
 *   - c dolce: dopo tʃ (o tʃː) si aggiunge ʃ letto in FRUSCIO_TS della sua durata. In tabella
 *     tʃ e' quasi solo la chiusura (2 frame di fruscio debole) e "ciao" si sentiva "Carol":
 *     chiusura + fruscio di ʃ e' l'affricata vera.
 * Comando: id variante, n frame = L*durata, passo Q8 = L*256/n, periodo Q8 = 8000/f0*256.
 */
#include <math.h>
#include <string.h>
#include "voce_testo.h"

#define MAX_TOKEN 256
#define FRUSCIO_TS 0.4      /* durata del fruscio ʃ dopo tʃ, frazione della durata in tabella */

long arrotonda(double x)
{
    double f = floor(x), d = x - f;
    if (d > 0.5) return (long)f + 1;
    if (d < 0.5) return (long)f;
    return ((long)f % 2 == 0) ? (long)f : (long)f + 1;       /* mezzo: al pari */
}

typedef struct { char lab[16]; double durata, f0; } nota_t;

static int aggiungi_comando(lpc_cmd_t *cmd, int *n, int max, int id, long nfr, long passo, long per)
{
    if (*n >= max) return 0;
    if (nfr > 255) nfr = 255;
    cmd[*n].id = (uint8_t)id; cmd[*n].nfr = (uint8_t)nfr;
    cmd[*n].passo = (uint16_t)passo; cmd[*n].per = (uint16_t)per;
    (*n)++;
    return 1;
}

int token_in_comandi(const char *tok, int domanda, lpc_cmd_t *cmd, int max)
{
    static char copia[2048];
    static char *t[MAX_TOKEN];
    static nota_t seq[2 * MAX_TOKEN + 2];      /* ogni token puo' diventare due note (tʃ ʃ) */
    int nt = 0, ns = 0, ultima = -1, i, nc = 0;
    char *p;

    /* separa i token */
    strncpy(copia, tok, sizeof copia - 1);
    copia[sizeof copia - 1] = 0;
    /* (niente strtok: nella newlib si porta dietro malloc, troppo per i 64 KB) */
    for (p = copia; *p && nt < MAX_TOKEN; ) {
        if (*p == ' ') { p++; continue; }
        t[nt++] = p;
        while (*p && *p != ' ') p++;
        if (*p) *p++ = 0;
    }
    if (nt == 0) return 0;
    for (i = 0; i < nt; i++) if (strcmp(t[i], "|") == 0 || strcmp(t[i], "_") == 0) ultima = i;

    /* sequenza di (allofono, durata, f0) come valuta.sequenza */
    strcpy(seq[ns].lab, "_"); seq[ns].durata = 2; seq[ns].f0 = 250; ns++;
    for (i = 0; i < nt; i++) {
        size_t l = strlen(t[i]);
        int acc = l > 0 && t[i][l - 1] == '\'';
        double f0 = 250.0 - (50.0 * i) / nt;
        if (strcmp(t[i], "|") == 0) continue;
        if (domanda && i > ultima) f0 = 205.0 + (95.0 * (i - ultima)) / (nt - ultima);
        if (l - acc >= sizeof seq[ns].lab) continue;
        memcpy(seq[ns].lab, t[i], l - acc); seq[ns].lab[l - acc] = 0;
        seq[ns].durata = strcmp(seq[ns].lab, "_") == 0 ? 3 : (acc ? 1.5 : 1.0);
        seq[ns].f0 = f0 + (acc ? 25 : 0);
        ns++;
        if (strcmp(seq[ns - 1].lab, "tʃ") == 0 || strcmp(seq[ns - 1].lab, "tʃː") == 0) {
            strcpy(seq[ns].lab, "ʃ"); seq[ns].durata = FRUSCIO_TS; seq[ns].f0 = seq[ns - 1].f0;
            ns++;
        }
    }
    strcpy(seq[ns].lab, "_"); seq[ns].durata = 4; seq[ns].f0 = 200; ns++;

    /* comandi come compila_frase */
    for (i = 0; i < ns; i++) {
        const char *lab = seq[i].lab;
        const char *sx = i > 0 ? seq[i - 1].lab : "_";
        const char *dx = i + 1 < ns ? seq[i + 1].lab : "_";
        double fd = seq[i].durata;
        long per = arrotonda(8000.0 / seq[i].f0 * 256.0), n, L;
        const allofono_t *v;
        if (strcmp(lab, "_") == 0) {
            n = arrotonda(8 * fd);
            if (!aggiungi_comando(cmd, &nc, max, ID_PAUSA, n < 1 ? 1 : n, 0, per)) break;
            continue;
        }
        v = variante(lab, sx, dx);
        if (!v) {                                    /* geminata assente: semplice, durata doppia */
            size_t l = strlen(lab);
            char base[16];
            if (l > 2 && strcmp(lab + l - 2, "ː") == 0) {
                memcpy(base, lab, l - 2); base[l - 2] = 0;
                v = variante(base, sx, dx);
                fd *= 2;
            }
        }
        if (!v) continue;                            /* allofono sconosciuto: si salta */
        L = v->nfr;
        n = arrotonda(L * fd);
        if (n < 1) n = 1;
        if (!aggiungi_comando(cmd, &nc, max, v->id, n, (L * 256) / n, per)) break;
    }
    return nc;
}

int testo_in_comandi(const char *testo, lpc_cmd_t *cmd, int max)
{
    static char norm[1024], tok[2048];
    int pos = 0, tot = 0, usati, domanda;
    normalizza(testo, norm, sizeof norm);
    while (norm[pos] && tot < max) {
        usati = frase_in_token(norm + pos, tok, sizeof tok, &domanda);
        if (tok[0]) tot += token_in_comandi(tok, domanda, cmd + tot, max - tot);
        if (usati == 0) break;
        pos += usati;
    }
    return tot;
}
