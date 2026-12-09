/* lpc_drv.h - driver della periferica lpc_axi (sintetizzatore vocale LPC).
 * Registri: 0x0 CMD_LO, 0x4 CMD_HI (accoda), 0x8 STATO, 0xC CTRL (vedi lpc_axi.vhd). */
#ifndef LPC_DRV_H
#define LPC_DRV_H

#include "voce_testo.h"

void lpc_accoda(const lpc_cmd_t *c);   /* accoda un comando; se la FIFO e' piena aspetta */
void lpc_ferma(void);                  /* svuota la FIFO e zittisce subito */
int  lpc_occupato(void);               /* 1 mentre parla o ha comandi in coda */
int  lpc_posti_liberi(void);           /* posti liberi nella FIFO (0..256) */
void lpc_guadagno(int g);              /* volume: 0..3 = x1, x2, x4 (dopo il reset), x8 */

#endif
