/* main.c - demo della sintesi vocale su Cmod A7-35T con MicroBlaze.
 * Terminale seriale a 115200 8N1 (PuTTY o il terminale di Vitis); audio su pio26 -> LM386.
 * Tutto cio' che compare sul terminale viene anche detto a voce, comprese le risposte. */
#include "voce.h"

int main(void)
{
    char nome[64];

    scrivi("\r\n--- Sintesi vocale LPC su Cmod A7-35T (MicroBlaze) ---\r\n");
    volume(2);   /* 0..3 = x1, x2, x4, x8: con 3 e' piu' forte ma distorce un po' (satura) */

    /* testo di benvenuto, letto una volta prima delle domande. Scritta e voce separate:
     * "BETIF" in maiuscolo verrebbe sillabato come sigla (bi e ti i effe), a voce si
     * vuole la parola "Bètif" (\xE8 = è in Latin-1). */
    scrivi("Benvenuti nel laboratorio di BETIF!\r\n");
    parla("Benvenuti nel laboratorio di B\xE8tif!");
    aspetta_silenzio();

    for (;;) {
        parla_e_scrivi("Ciao, come ti chiami?\r\n");
        leggi_riga(nome, sizeof nome);
        parla_e_scrivi("Piacere di conoscerti %s\r\n", nome);
        aspetta_silenzio();
    }
    return 0;
}
