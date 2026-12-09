/* voce_testo.h - dal testo italiano ai comandi allofonici del sintetizzatore LPC.
 *
 * Catena:  testo (UTF-8 o Latin-1)
 *            -> normalizza()        parole minuscole in Latin-1, numeri e sigle in lettere
 *            -> frase_in_token()    allofoni con accento, '|' tra parole, '_' per le virgole
 *            -> token_in_comandi()  durate, pitch, varianti di contesto -> comandi per la FIFO
 * Questo modulo e' C puro: si compila e si prova anche sul PC.
 */
#ifndef VOCE_TESTO_H
#define VOCE_TESTO_H

#include <stdint.h>

/* comando per la periferica lpc_axi: id variante (255 = pausa), frame da 10 ms,
 * passo di lettura della tabella in Q8, periodo di pitch in campioni Q8 */
typedef struct { uint8_t id, nfr; uint16_t passo, per; } lpc_cmd_t;

/* variante allofonica della tabella (generata in allofoni_tab.c) */
typedef struct { const char *etichetta; uint8_t id, nfr; } allofono_t;
extern const allofono_t ALLOFONI[];
extern const int N_ALLOFONI_TAB;

#define ID_PAUSA 255

/* testo.c: normalizza il testo. Uscita in Latin-1 minuscolo, parole separate da uno spazio,
 * segni ',' '.' '?' come token a parte. Ritorna la lunghezza (al massimo max-1). */
int normalizza(const char *in, char *out, int max);

/* pronuncia.c: una parola normalizzata (Latin-1) -> allofoni UTF-8 separati da spazi,
 * con l'apostrofo dopo la vocale accentata (es. "b w ɔ n dʒ o' ɾ n o"). Ritorna la lunghezza. */
int parola_in_allofoni(const char *parola, char *out, int max);

/* pronuncia.c: dal testo normalizzato prende una frase (fino a '.', '?' o alla fine) e
 * produce i token "… | … _ …" ('|' tra parole, '_' al posto della virgola).
 * *domanda = 1 se la frase finisce con '?'. Ritorna i caratteri consumati da norm. */
int frase_in_token(const char *norm, char *tok, int max, int *domanda);

/* accento.c */
const char *lessico(const char *parola);   /* parola riscritta con l'accento, o NULL */
int e_funzionale(const char *parola);      /* articoli, preposizioni, pronomi atoni... */
/* indice della vocale (nucleo) accentata fra n_nuclei, -1 se nessuna;
 * nucleo_scritto = indice della vocale con accento scritto, o -1 */
int scegli_accento(int n_nuclei, int nucleo_scritto, int funzionale, int finisce_in_consonante);

/* contesto.c: variante di contesto dell'allofono lab (senza apostrofo) fra sx e dx
 * ("_" = pausa/bordo). Ripiega sulla variante generica; NULL se lab manca del tutto. */
const allofono_t *variante(const char *lab, const char *sx, const char *dx);

/* prosodia.c */
long arrotonda(double x);   /* arrotondamento "mezzo al pari", come round() di Python */
/* token di una frase -> comandi (pause iniziale e finale comprese); ritorna quanti */
int token_in_comandi(const char *tok, int domanda, lpc_cmd_t *cmd, int max);
/* testo qualsiasi -> comandi di tutte le sue frasi; ritorna quanti (al massimo max) */
int testo_in_comandi(const char *testo, lpc_cmd_t *cmd, int max);

/* riga.c: editing della riga digitata sul terminale, un carattere alla volta.
 * Aggiunge c a buf (lungo len, capienza max), gestisce backspace (0x08, 0x7F) cancellando
 * un carattere intero anche se UTF-8 a piu' byte; in eco mette cio' che va rimandato al
 * terminale; CR o LF -> *finito = 1. Ritorna la nuova lunghezza. */
int edita_riga(char *buf, int len, int max, unsigned char c, char *eco, int *finito);

#endif
