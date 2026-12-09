/* riga.c - editing della riga che l'utente digita sul terminale seriale.
 * C puro (nessun accesso all'hardware), cosi' si prova anche sul PC. */
#include "voce_testo.h"

static int continuazione(unsigned char b) { return (b & 0xC0) == 0x80; }   /* 10xxxxxx */

int edita_riga(char *buf, int len, int max, unsigned char c, char *eco, int *finito)
{
    eco[0] = 0;
    if (c == '\r' || c == '\n') {                       /* fine riga */
        *finito = 1;
        eco[0] = '\r'; eco[1] = '\n'; eco[2] = 0;
        return len;
    }
    if (c == 0x08 || c == 0x7F) {                       /* backspace / DEL */
        int k = 0;
        if (len == 0) return 0;
        while (k < 3 && len - k - 1 > 0 && continuazione((unsigned char)buf[len - 1 - k])) k++;
        if (k > 0 && ((unsigned char)buf[len - 1 - k] & 0xC0) == 0xC0) len -= k + 1;   /* UTF-8 */
        else len -= 1;                                                             /* un byte */
        buf[len] = 0;
        eco[0] = '\b'; eco[1] = ' '; eco[2] = '\b'; eco[3] = 0;     /* cancella a video */
        return len;
    }
    if (c < 0x20 || len >= max - 1) return len;         /* altri controlli o riga piena */
    buf[len++] = (char)c;
    buf[len] = 0;
    eco[0] = (char)c; eco[1] = 0;
    return len;
}
