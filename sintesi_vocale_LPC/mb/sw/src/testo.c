/* testo.c - normalizzazione del testo prima della pronuncia.
 *
 * Accetta UTF-8 (come lo spedisce PuTTY) e Latin-1; produce parole minuscole in Latin-1
 * separate da uno spazio, con questi accorgimenti:
 *   - vocale + apostrofo a fine parola = vocale accentata   (perche' -> perchè)
 *   - apostrofo dentro la parola = elisione, si unisce      (l'amico -> lamico)
 *   - numeri fino a 999 999 in lettere                      (23 -> ventitré)
 *   - sigle in maiuscolo e parole senza vocali lettera per lettera  (CPU -> ci pi u)
 *   - , ; :  diventano ","   . !  diventano "."   ?  resta "?"
 *   - tutto il resto (simboli, emoji) viene ignorato
 */
#include <string.h>
#include "voce_testo.h"

/* ------------------------------------------------------------ uscita a token */

typedef struct { char *buf; int len, max; int pieno; } uscita_t;

/* aggiunge una parola (o un segno) separata da uno spazio; se non c'e' posto si ferma */
static void aggiungi(uscita_t *u, const char *tok)
{
    int n = (int)strlen(tok), serve = n + (u->len > 0 ? 1 : 0);
    if (n == 0 || u->pieno) return;
    if (u->len + serve > u->max - 1) { u->pieno = 1; return; }
    if (u->len > 0) u->buf[u->len++] = ' ';
    memcpy(u->buf + u->len, tok, n);
    u->len += n;
    u->buf[u->len] = 0;
}

static int e_segno(const char *t) { return t[0] && !t[1] && strchr(",.?", t[0]) != NULL; }

/* i segni di punteggiatura consecutivi si fondono tenendo il piu' forte ('?' > '.' > ',');
 * un segno all'inizio, prima di qualunque parola, si scarta */
static void aggiungi_segno(uscita_t *u, char s)
{
    static const char forza[] = ",.?";
    char t[2] = { s, 0 };
    if (u->len == 0) return;
    if (e_segno(u->buf + u->len - 1) && (u->len == 1 || u->buf[u->len - 2] == ' ')) {
        char *ultimo = u->buf + u->len - 1;
        if (strchr(forza, s) > strchr(forza, *ultimo)) *ultimo = s;
        return;
    }
    aggiungi(u, t);
}

/* -------------------------------------------------------------- caratteri */

/* legge un carattere: UTF-8 se la sequenza e' valida, altrimenti un byte Latin-1.
 * Ritorna il codice (0..255), -1 per un carattere fuori dal Latin-1 (da ignorare). */
static int leggi_carattere(const unsigned char **p)
{
    const unsigned char *s = *p;
    int n, c, i;
    if (s[0] < 0x80) { *p = s + 1; return s[0]; }
    if ((s[0] & 0xE0) == 0xC0) { n = 1; c = s[0] & 0x1F; }
    else if ((s[0] & 0xF0) == 0xE0) { n = 2; c = s[0] & 0x0F; }
    else if ((s[0] & 0xF8) == 0xF0) { n = 3; c = s[0] & 0x07; }
    else { *p = s + 1; return s[0]; }                         /* byte Latin-1 */
    for (i = 1; i <= n; i++)
        if ((s[i] & 0xC0) != 0x80) { *p = s + 1; return s[0]; }   /* non e' UTF-8 */
    for (i = 1; i <= n; i++) c = (c << 6) | (s[i] & 0x3F);
    *p = s + n + 1;
    if (c == 0x2019 || c == 0x2018) return '\'';               /* apostrofi tipografici */
    return c <= 0xFF ? c : -1;
}

static int e_lettera(int c)
{
    return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
           (c >= 0xC0 && c <= 0xFF && c != 0xD7 && c != 0xF7);
}
static int e_maiuscola(int c) { return (c >= 'A' && c <= 'Z') || (c >= 0xC0 && c <= 0xDE && c != 0xD7); }
static int minuscola(int c) { return e_maiuscola(c) ? c + 0x20 : c; }

/* vocale senza accento corrispondente (anche per le accentate) */
static int vocale_base(int c)
{
    c = minuscola(c);
    if (strchr("aeiou", c) && c) return c;
    switch (c) {
    case 0xE0: case 0xE1: return 'a';
    case 0xE8: case 0xE9: return 'e';
    case 0xEC: case 0xED: return 'i';
    case 0xF2: case 0xF3: return 'o';
    case 0xF9: case 0xFA: return 'u';
    }
    return 0;
}

static int accento_grave(int v)
{
    switch (v) { case 'a': return 0xE0; case 'e': return 0xE8; case 'i': return 0xEC;
                 case 'o': return 0xF2; case 'u': return 0xF9; }
    return v;
}

/* ------------------------------------------------------------ numeri e lettere */

static const char *UNITA[20] = { "zero", "uno", "due", "tre", "quattro", "cinque", "sei", "sette",
    "otto", "nove", "dieci", "undici", "dodici", "tredici", "quattordici", "quindici", "sedici",
    "diciassette", "diciotto", "diciannove" };
static const char *DECINE[10] = { "", "", "venti", "trenta", "quaranta", "cinquanta", "sessanta",
    "settanta", "ottanta", "novanta" };

/* 1..99 accodato a s (s non vuota = numero composto) */
static void fino_a_99(char *s, int n)
{
    int u = n % 10;
    if (n < 20) { strcat(s, UNITA[n]); return; }
    strcat(s, DECINE[n / 10]);
    if (u == 1 || u == 8) s[strlen(s) - 1] = 0;        /* venti+uno = ventuno, venti+otto = ventotto */
    if (u) strcat(s, UNITA[u]);
}

/* 1..999 accodato a s */
static void fino_a_999(char *s, int n)
{
    int c = n / 100, r = n % 100;
    if (c > 1) strcat(s, UNITA[c]);
    if (c) {
        strcat(s, "cento");
        if (r == 8 || r / 10 == 8) s[strlen(s) - 1] = 0;   /* cento+ottanta = centottanta */
    }
    if (r) fino_a_99(s, r);
}

/* 0..999999 in lettere; "tre" finale accentato (ventitré, centotré) */
static void numero_in_parole(long n, char *s)
{
    long k = n / 1000, r = n % 1000;
    size_t l;
    s[0] = 0;
    if (n == 0) { strcpy(s, "zero"); return; }
    if (k == 1) strcat(s, "mille");
    else if (k > 1) { fino_a_999(s, (int)k); strcat(s, "mila"); }
    if (r) fino_a_999(s, (int)r);
    l = strlen(s);
    if (l > 3 && strcmp(s + l - 3, "tre") == 0) s[l - 1] = (char)0xE9;
}

static const char *NOME_LETTERA[26] = { "a", "bi", "ci", "di", "e", "effe", "gi", "acca", "i",
    "i lunga", "cappa", "elle", "emme", "enne", "o", "pi", "cu", "erre", "esse", "ti", "u", "vu",
    "doppia vu", "ics", "ipsilon", "zeta" };

static void compita(uscita_t *u, const int *lettere, int n)
{
    int i, c;
    for (i = 0; i < n; i++) {
        c = vocale_base(lettere[i]);
        if (!c) c = minuscola(lettere[i]);
        if (c >= 'a' && c <= 'z') aggiungi(u, NOME_LETTERA[c - 'a']);
    }
}

static void cifre(uscita_t *u, const char *d, int n)
{
    char s[64];
    long v = 0;
    int i;
    if (n <= 6 && !(n > 1 && d[0] == '0')) {
        for (i = 0; i < n; i++) v = v * 10 + (d[i] - '0');
        numero_in_parole(v, s);
        aggiungi(u, s);
    } else {
        for (i = 0; i < n; i++) aggiungi(u, UNITA[d[i] - '0']);   /* cifra per cifra */
    }
}

/* ------------------------------------------------------------ parole */

#define MAX_PAROLA 48

/* emette una parola: sigla o parola senza vocali -> lettera per lettera, altrimenti minuscola */
static void parola(uscita_t *u, const int *c, int n, int testo_tutto_maiuscolo)
{
    char s[MAX_PAROLA + 1];
    int i, maiuscole = 0, vocali = 0;
    if (n == 0) return;
    for (i = 0; i < n; i++) { maiuscole += e_maiuscola(c[i]); vocali += vocale_base(c[i]) != 0; }
    if ((n >= 2 && maiuscole == n && !testo_tutto_maiuscolo) || vocali == 0) { compita(u, c, n); return; }
    for (i = 0; i < n; i++) s[i] = (char)minuscola(c[i]);
    s[n] = 0;
    aggiungi(u, s);
}

int normalizza(const char *in, char *out, int max)
{
    uscita_t u;
    const unsigned char *p;
    int w[MAX_PAROLA], nw = 0, minuscole = 0, c;
    char d[16];
    int nd = 0;

    u.buf = out; u.len = 0; u.max = max; u.pieno = 0;
    if (max <= 0) return 0;
    out[0] = 0;
    /* un testo scritto tutto in maiuscolo non e' fatto di sigle */
    for (p = (const unsigned char *)in; *p; ) {
        c = leggi_carattere(&p);
        if (c >= 0 && e_lettera(c) && !e_maiuscola(c)) minuscole++;
    }

    p = (const unsigned char *)in;
    for (;;) {
        c = *p ? leggi_carattere(&p) : 0;
        if (c < 0) c = ' ';                                    /* fuori dal Latin-1: separatore */
        if (c >= '0' && c <= '9') {
            if (nw) { parola(&u, w, nw, !minuscole); nw = 0; }
            if (nd < (int)sizeof d) d[nd++] = (char)c;
            continue;
        }
        if (nd) { cifre(&u, d, nd); nd = 0; }
        if (e_lettera(c)) {
            if (nw < MAX_PAROLA) w[nw++] = c;
            continue;
        }
        if ((c == '\'' || c == '`') && nw) {
            const unsigned char *q = p;
            int dopo = *q ? leggi_carattere(&q) : 0;
            if (dopo >= 0 && e_lettera(dopo)) continue;                  /* elisione: unisce */
            if (vocale_base(w[nw - 1])) w[nw - 1] = accento_grave(vocale_base(w[nw - 1]));
            continue;
        }
        if (nw) { parola(&u, w, nw, !minuscole); nw = 0; }
        if (c == ',' || c == ';' || c == ':') aggiungi_segno(&u, ',');
        else if (c == '.' || c == '!') aggiungi_segno(&u, '.');
        else if (c == '?') aggiungi_segno(&u, '?');
        if (c == 0) break;
    }
    return u.len;
}
