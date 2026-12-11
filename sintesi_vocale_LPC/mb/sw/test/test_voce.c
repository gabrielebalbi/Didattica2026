/* test_voce.c - test su PC della catena testo -> allofoni -> comandi.
 * Compilato ed eseguito da test.ps1 con il gcc incluso in Vivado. */
#include <stdio.h>
#include <string.h>
#include "voce_testo.h"
#include "atteso_c00.h"

static int errori = 0, controlli = 0;
#define CONTROLLA(c) do { controlli++; if (!(c)) { errori++; \
    printf("FALLITO %s:%d: %s\n", __FILE__, __LINE__, #c); } } while (0)

/* normalizza e confronta con il risultato atteso */
static int norm_uguale(const char *in, const char *atteso)
{
    char out[256];
    normalizza(in, out, sizeof out);
    if (strcmp(out, atteso) != 0) { printf("  normalizza(\"%s\") = \"%s\", atteso \"%s\"\n", in, out, atteso); return 0; }
    return 1;
}

/* nessun token vuoto: niente doppi spazi, niente spazi in testa o in coda */
static int ben_formato(const char *s)
{
    size_t n = strlen(s);
    if (n == 0) return 1;
    return s[0] != ' ' && s[n - 1] != ' ' && strstr(s, "  ") == NULL;
}

static void test_normalizza(void)
{
    char out[256], lungo[501];
    CONTROLLA(norm_uguale("Ciao, come ti chiami?", "ciao , come ti chiami ?"));
    CONTROLLA(norm_uguale("perch\xC3\xA9", "perch\xE9"));          /* UTF-8 */
    CONTROLLA(norm_uguale("perch\xE9", "perch\xE9"));              /* Latin-1 */
    CONTROLLA(norm_uguale("e' vero", "\xE8 vero"));
    CONTROLLA(norm_uguale("perche'", "perch\xE8"));
    CONTROLLA(norm_uguale("l'amico", "lamico"));
    CONTROLLA(norm_uguale("Ho 23 anni", "ho ventitr\xE9 anni"));
    CONTROLLA(norm_uguale("21 28 180", "ventuno ventotto centottanta"));
    CONTROLLA(norm_uguale("2026", "duemilaventisei"));
    CONTROLLA(norm_uguale("999999", "novecentonovantanovemilanovecentonovantanove"));
    CONTROLLA(norm_uguale("0 1 11 100 101 1000", "zero uno undici cento centouno mille"));
    CONTROLLA(norm_uguale("La CPU", "la ci pi u"));
    CONTROLLA(norm_uguale("Ciao. Come stai?", "ciao . come stai ?"));
    CONTROLLA(norm_uguale("", ""));
    CONTROLLA(norm_uguale("   ", ""));
    normalizza("?!", out, sizeof out);
    CONTROLLA(strchr(out, 'a') == NULL && ben_formato(out));
    normalizza("R2D2 @#%", out, sizeof out);
    CONTROLLA(ben_formato(out));
    normalizza("ciao \xF0\x9F\x98\x80 Marco", out, sizeof out);
    CONTROLLA(strcmp(out, "ciao marco") == 0);
    memset(lungo, 'a', 500); lungo[500] = 0;
    CONTROLLA(normalizza(lungo, out, 64) <= 63 && strlen(out) <= 63);
}

static int pron_uguale(const char *parola, const char *atteso)
{
    char out[256];
    parola_in_allofoni(parola, out, sizeof out);
    if (strcmp(out, atteso) != 0) { printf("  pronuncia(\"%s\") = \"%s\", atteso \"%s\"\n", parola, out, atteso); return 0; }
    return 1;
}

static int frase_uguale(const char *testo, const char *atteso, int domanda_attesa)
{
    char norm[256], tok[512];
    int domanda = -1;
    normalizza(testo, norm, sizeof norm);
    frase_in_token(norm, tok, sizeof tok, &domanda);
    if (strcmp(tok, atteso) != 0 || domanda != domanda_attesa) {
        printf("  frase(\"%s\") = \"%s\" (domanda %d), atteso \"%s\" (domanda %d)\n",
               testo, tok, domanda, atteso, domanda_attesa);
        return 0;
    }
    return 1;
}

static void test_pronuncia(void)
{
    CONTROLLA(pron_uguale("casa", "k a' z a"));
    CONTROLLA(pron_uguale("chiesa", "k j e' z a"));
    CONTROLLA(pron_uguale("gnocchi", "ɲ o' kː i"));
    CONTROLLA(pron_uguale("figlio", "f i' ʎ o"));
    CONTROLLA(pron_uguale("scienza", "ʃ e' n ts a"));
    CONTROLLA(pron_uguale("quattro", "k w a' tː ɾ o"));
    CONTROLLA(pron_uguale("perch\xE8", "p e ɾ k ɛ'"));
    CONTROLLA(pron_uguale("citt\xE0", "tʃ i tː a'"));
    CONTROLLA(pron_uguale("terra", "t e' rː a"));
    CONTROLLA(pron_uguale("telefono", "t e l ɛ' f o n o"));
    CONTROLLA(pron_uguale("il", "i l"));
    CONTROLLA(pron_uguale("buongiorno", "b w ɔ n dʒ o' ɾ n o"));
    CONTROLLA(pron_uguale("pesse", "p ɛ' sː e"));
    CONTROLLA(pron_uguale("dottor", "d o tː o' ɾ"));
    CONTROLLA(pron_uguale("zio", "dz i' o"));     /* z iniziale sonora per regola */
    CONTROLLA(pron_uguale("zero", "dz e' ɾ o"));
    CONTROLLA(pron_uguale("piccolo", "p i' kː o l o"));
    CONTROLLA(pron_uguale("via", "v i' a"));
    CONTROLLA(pron_uguale("maria", "m a ɾ i' a"));
    CONTROLLA(frase_uguale("Buongiorno dottor Pesse, le va una partita a scacchi?", ATTESO_TOK, ATTESO_DOMANDA));
    CONTROLLA(frase_uguale("ciao , come ti chiami ?", "tʃ a' o _ k o' m e | t i | k j a' m i", 1));
    CONTROLLA(frase_uguale("marco", "m a' ɾ k o", 0));
    {   /* due frasi: la prima chiamata consuma solo "ciao ." */
        char norm[64], tok[128];
        int d, n;
        normalizza("Ciao. Come stai?", norm, sizeof norm);
        n = frase_in_token(norm, tok, sizeof tok, &d);
        CONTROLLA(strcmp(tok, "tʃ a' o") == 0 && d == 0);
        frase_in_token(norm + n, tok, sizeof tok, &d);
        CONTROLLA(strcmp(tok, "k o' m e | s t a' i") == 0 && d == 1);
    }
}

static int comandi_uguali(const lpc_cmd_t *a, int na, const lpc_cmd_t *b, int nb)
{
    int i;
    if (na != nb) { printf("  %d comandi, attesi %d\n", na, nb); return 0; }
    for (i = 0; i < na; i++)
        if (a[i].id != b[i].id || a[i].nfr != b[i].nfr || a[i].passo != b[i].passo || a[i].per != b[i].per) {
            printf("  comando %d: {%d,%d,%d,%d} atteso {%d,%d,%d,%d}\n", i, a[i].id, a[i].nfr, a[i].passo,
                   a[i].per, b[i].id, b[i].nfr, b[i].passo, b[i].per);
            return 0;
        }
    return 1;
}

static int conta_pause(const lpc_cmd_t *c, int n)
{
    int i, k = 0;
    for (i = 0; i < n; i++) k += c[i].id == ID_PAUSA;
    return k;
}

static int id_validi(const lpc_cmd_t *c, int n)
{
    int i;
    for (i = 0; i < n; i++) if (c[i].id != ID_PAUSA && c[i].id >= N_ALLOFONI_TAB) return 0;
    return 1;
}

static void test_comandi(void)
{
    lpc_cmd_t c[512];
    int n, i;
    CONTROLLA(arrotonda(10.5) == 10 && arrotonda(11.5) == 12 && arrotonda(2.4) == 2 && arrotonda(2.6) == 3);
    n = token_in_comandi(ATTESO_TOK, ATTESO_DOMANDA, c, 512);
    CONTROLLA(comandi_uguali(c, n, ATTESO_CMD, N_ATTESO));
    n = testo_in_comandi("Buongiorno dottor Pesse, le va una partita a scacchi?", c, 512);
    CONTROLLA(comandi_uguali(c, n, ATTESO_CMD, N_ATTESO));
    CONTROLLA(testo_in_comandi("", c, 512) == 0);
    CONTROLLA(testo_in_comandi("  ?! ", c, 512) == 0);
    n = testo_in_comandi("Marco", c, 512);
    CONTROLLA(n > 2 && c[0].id == ID_PAUSA && c[n - 1].id == ID_PAUSA);
    n = testo_in_comandi("Marco?", c, 512);
    CONTROLLA(n > 2 && c[0].id == ID_PAUSA && c[n - 1].id == ID_PAUSA && c[n - 2].per < c[1].per);
    n = testo_in_comandi("troppo terra pizzo aggancio", c, 512);
    CONTROLLA(n > 20 && id_validi(c, n));
    {   /* geminata assente in tabella: la semplice con durata doppia */
        const allofono_t *p = variante("p", "ɔ", "o");
        n = testo_in_comandi("troppo", c, 512);
        for (i = 0; i < n; i++) if (c[i].id == p->id) break;
        CONTROLLA(i < n && c[i].nfr == 2 * p->nfr);
    }
    {   /* c dolce: chiusura tʃ seguita dal fruscio di ʃ letto in 0,4 della sua durata */
        const allofono_t *tc = variante("tʃ", "_", "ʃ"), *sh = variante("ʃ", "tʃ", "a");
        const allofono_t *sho = variante("ʃ", "tʃː", "o");
        long nsh = arrotonda(sh->nfr * 0.4), nsho = arrotonda(sho->nfr * 0.4);
        n = testo_in_comandi("ciao", c, 512);
        CONTROLLA(n == 6 && c[1].id == tc->id && c[2].id == sh->id && c[2].nfr == nsh &&
                  c[2].passo == (sh->nfr * 256) / nsh && c[2].per == c[1].per);
        n = testo_in_comandi("ciccio", c, 512);           /* tʃ i tʃː o: anche la geminata (la chiusura e' lunga) */
        for (i = 0; i < n && c[i].id != variante("tʃː", "i", "ʃ")->id; i++) ;
        CONTROLLA(i + 1 < n && c[i + 1].id == sho->id && c[i + 1].nfr == nsho);
    }
    n = testo_in_comandi("Ciao. Come stai?", c, 512);
    CONTROLLA(conta_pause(c, n) == 4);
    c[10].id = 123;
    n = testo_in_comandi("Buongiorno dottor Pesse, le va una partita a scacchi?", c, 10);
    CONTROLLA(n <= 10 && c[10].id == 123);
}

/* digita una sequenza di byte; ritorna la lunghezza finale, eco concatenata in tutto_eco */
static int digita(char *buf, int max, const char *tasti, char *tutto_eco, int *finito)
{
    char eco[8];
    int len = 0;
    *finito = 0;
    buf[0] = 0; tutto_eco[0] = 0;
    for (; *tasti && !*finito; tasti++) {
        len = edita_riga(buf, len, max, (unsigned char)*tasti, eco, finito);
        strcat(tutto_eco, eco);
    }
    return len;
}

static void test_riga(void)
{
    char buf[128], eco[512];
    int fin, len;
    len = digita(buf, 128, "ab\b", eco, &fin);
    CONTROLLA(len == 1 && strcmp(buf, "a") == 0 && strcmp(eco, "ab\b \b") == 0);
    len = digita(buf, 128, "\xC3\xA8\x7F", eco, &fin);           /* è in UTF-8 + DEL */
    CONTROLLA(len == 0 && buf[0] == 0 && strstr(eco, "\b \b") && strstr(eco, "\b \b\b \b") == NULL);
    len = digita(buf, 128, "\xE8\b", eco, &fin);                  /* è in Latin-1 */
    CONTROLLA(len == 0 && buf[0] == 0);
    len = digita(buf, 128, "\b\b", eco, &fin);                    /* backspace a riga vuota */
    CONTROLLA(len == 0 && eco[0] == 0);
    len = digita(buf, 128, "Marco\rxyz", eco, &fin);
    CONTROLLA(fin == 1 && len == 5 && strcmp(buf, "Marco") == 0);
    len = digita(buf, 16, "0123456789abcdefghijklmnopqrstuvwxyz0123456789abcdefghijklmnopqrstuvwxyz0123456789abcdefghijklmnopqr", eco, &fin);
    CONTROLLA(len <= 15 && strlen(buf) <= 15);
}

int main(void)
{
    test_riga();
    test_normalizza();
    test_pronuncia();
    test_comandi();
    if (errori) { printf("%d controlli falliti su %d\n", errori, controlli); return 1; }
    printf("TEST C SUPERATI (%d controlli)\n", controlli);
    return 0;
}
