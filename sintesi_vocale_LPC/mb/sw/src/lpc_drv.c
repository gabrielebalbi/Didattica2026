/* lpc_drv.c - driver della periferica lpc_axi, a polling. */
#include "xparameters.h"
#include "xil_io.h"
#include "lpc_drv.h"
#include "voce.h"

#define LPC_BASE   XPAR_LPC_AXI_0_BASEADDR
#define REG_CMD_LO 0x0
#define REG_CMD_HI 0x4
#define REG_STATO  0x8
#define REG_CTRL   0xC

#define STATO_OCCUPATO 0x1
#define STATO_PIENA    0x2

void lpc_accoda(const lpc_cmd_t *c)
{
    /* mentre la FIFO e' piena il sintetizzatore sta parlando: intanto non perdiamo
     * i caratteri che l'utente digita (la UART ne tiene solo 16) */
    while (Xil_In32(LPC_BASE + REG_STATO) & STATO_PIENA)
        voce_travasa_rx();
    Xil_Out32(LPC_BASE + REG_CMD_LO, ((u32)c->passo << 16) | c->per);
    Xil_Out32(LPC_BASE + REG_CMD_HI, ((u32)c->id << 8) | c->nfr);    /* questa scrittura accoda */
}

void lpc_ferma(void)
{
    Xil_Out32(LPC_BASE + REG_CTRL, 1);
}

void lpc_guadagno(int g)
{
    if (g < 0) g = 0;
    if (g > 3) g = 3;
    Xil_Out32(LPC_BASE + REG_CTRL, 0x8000 | ((u32)g << 8));   /* bit 15: imposta il guadagno */
}

int lpc_occupato(void)
{
    return (Xil_In32(LPC_BASE + REG_STATO) & STATO_OCCUPATO) != 0;
}

int lpc_posti_liberi(void)
{
    return (int)((Xil_In32(LPC_BASE + REG_STATO) >> 16) & 0x1FF);
}
