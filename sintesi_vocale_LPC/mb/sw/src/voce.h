/* voce.h - le funzioni per far parlare il Cmod (uso negli esercizi).
 *
 *   parla_e_scrivi("Ciao, come ti chiami?\r\n");   scrive sulla UART e lo dice a voce
 *   leggi_riga(nome, 64);                          legge cio' che l'utente digita e lo ripete a voce
 *   parla_e_scrivi("Piacere di conoscerti %s\r\n", nome);
 *
 * La voce non blocca: il testo compare subito e il sintetizzatore lo pronuncia mentre il
 * programma prosegue (i comandi aspettano in una coda della periferica).
 */
#ifndef VOCE_H
#define VOCE_H

void parla(const char *testo);                  /* solo voce */
void scrivi(const char *testo);                 /* solo UART */
void parla_e_scrivi(const char *fmt, ...);      /* come printf, e in piu' lo dice */
int  leggi_riga(char *buf, int max);            /* riga digitata (eco, backspace), poi la dice */
void aspetta_silenzio(void);                    /* attende che abbia finito di parlare */
void volume(int livello);                       /* 0..3 (x1, x2, x4, x8); all'accensione 2 */

void voce_travasa_rx(void);                     /* uso interno del driver */

#endif
