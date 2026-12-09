/* accento.c - dove cade l'accento di una parola italiana.
 *
 * L'italiano scritto non segna l'accento (salvo sulle tronche: città, perché), quindi:
 *   1) un piccolo lessico riscrive le parole note con l'accento scritto
 *      (sdrucciole comuni, vocali aperte, nomi): telefono -> telèfono, pesse -> pèsse;
 *   2) se c'e' un accento scritto, vale quello;
 *   3) le parole funzionali (articoli, preposizioni, pronomi atoni...) non hanno accento;
 *   4) monosillabi: accento sull'unica vocale;
 *   5) parole che finiscono per consonante (dottor, bar): accento sull'ultima vocale;
 *   6) altrimenti parola piana: accento sulla penultima vocale.
 * Lettere accentate in Latin-1: à=\xE0 è=\xE8 é=\xE9 ì=\xEC ò=\xF2 ó=\xF3 ù=\xF9
 */
#include <string.h>
#include "voce_testo.h"

static const char *LESSICO[][2] = {
    /* vocali aperte e nomi */
    { "pesse", "p\xE8sse" }, { "bene", "b\xE8ne" }, { "bello", "b\xE8llo" },
    /* iato: la i porta l'accento */
    { "mio", "m\xECo" }, { "mia", "m\xEC""a" }, { "via", "v\xEC""a" }, { "zio", "z\xECo" },
    { "maria", "mar\xEC""a" }, { "sciare", "sci\xE0re" },
    /* sdrucciole comuni */
    { "telefono", "tel\xE8""fono" }, { "musica", "m\xF9sica" }, { "macchina", "m\xE0""cchina" },
    { "numero", "n\xF9mero" }, { "subito", "s\xF9""bito" }, { "piccolo", "p\xEC""ccolo" },
    { "facile", "f\xE0""cile" }, { "difficile", "diff\xEC""cile" }, { "utile", "\xF9tile" },
    { "ultimo", "\xF9ltimo" }, { "sabato", "s\xE0""bato" }, { "medico", "m\xE8""dico" },
    { "camera", "c\xE0mera" }, { "tavolo", "t\xE0volo" }, { "unico", "\xF9nico" },
    { "povero", "p\xF2vero" }, { "articolo", "art\xEC""colo" }, { "scrivere", "scr\xECvere" },
    { "leggere", "l\xE8ggere" }, { "vivere", "v\xECvere" }, { "credere", "cr\xE9""dere" },
    { "isola", "\xECsola" }, { "lettera", "l\xE9ttera" }, { "pagina", "p\xE0gina" },
    { "parlano", "p\xE0rlano" }, { "abito", "\xE0""bito" }, { "chiamano", "chi\xE0mano" },
};

static const char *FUNZIONALI[] = {
    "il", "lo", "la", "i", "gli", "le", "un", "uno", "una", "di", "a", "da", "in", "con", "su",
    "per", "tra", "fra", "e", "o", "ma", "che", "se", "non", "mi", "ti", "si", "ci", "vi", "ne",
    "del", "della", "al", "alla", "dal", "nel", "nella", "sul", "lui", "lei" , NULL
};

const char *lessico(const char *parola)
{
    size_t i;
    for (i = 0; i < sizeof LESSICO / sizeof LESSICO[0]; i++)
        if (strcmp(parola, LESSICO[i][0]) == 0) return LESSICO[i][1];
    return NULL;
}

int e_funzionale(const char *parola)
{
    int i;
    for (i = 0; FUNZIONALI[i]; i++)
        if (strcmp(parola, FUNZIONALI[i]) == 0) return 1;
    return 0;
}

int scegli_accento(int n_nuclei, int nucleo_scritto, int funzionale, int finisce_in_consonante)
{
    if (n_nuclei == 0) return -1;
    if (nucleo_scritto >= 0) return nucleo_scritto;
    if (funzionale) return -1;
    if (n_nuclei == 1 || finisce_in_consonante) return n_nuclei - 1;
    return n_nuclei - 2;
}
