/* voce.c - UART + sintetizzatore: tutto cio' che si scrive o si legge viene anche detto. */
#include <stdarg.h>
#include <stdio.h>
#include "xparameters.h"
#include "xil_io.h"
#include "xuartlite_l.h"
#include "voce.h"
#include "voce_testo.h"
#include "lpc_drv.h"

#define UART_BASE XPAR_UARTLITE_0_BASEADDR
#define GPIO_BASE XPAR_GPIO_0_BASEADDR       /* canale 1: LED0 = sta parlando, LED1 = programma attivo */

/* buffer circolare dei caratteri ricevuti (la UARTlite ne tiene solo 16 in hardware) */
static unsigned char rx[256];
static unsigned int rx_testa = 0, rx_coda = 0;

static void aggiorna_led(void)
{
    Xil_Out32(GPIO_BASE, 0x2 | (lpc_occupato() ? 0x1 : 0x0));
}

void voce_travasa_rx(void)
{
    while (!XUartLite_IsReceiveEmpty(UART_BASE)) {
        unsigned char c = XUartLite_RecvByte(UART_BASE);
        if (((rx_testa + 1) & 0xFF) != rx_coda) { rx[rx_testa] = c; rx_testa = (rx_testa + 1) & 0xFF; }
    }
    aggiorna_led();
}

static unsigned char leggi_byte(void)
{
    unsigned char c;
    while (rx_testa == rx_coda) voce_travasa_rx();
    c = rx[rx_coda];
    rx_coda = (rx_coda + 1) & 0xFF;
    return c;
}

void scrivi(const char *testo)
{
    for (; *testo; testo++) {
        voce_travasa_rx();
        XUartLite_SendByte(UART_BASE, (u8)*testo);
    }
}

void parla(const char *testo)
{
    static lpc_cmd_t cmd[512];
    int i, n = testo_in_comandi(testo, cmd, 512);
    for (i = 0; i < n; i++) lpc_accoda(&cmd[i]);
    aggiorna_led();
}

void parla_e_scrivi(const char *fmt, ...)
{
    static char buf[256];
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(buf, sizeof buf, fmt, ap);
    va_end(ap);
    scrivi(buf);
    parla(buf);
}

int leggi_riga(char *buf, int max)
{
    char eco[4];
    int len = 0, finito = 0;
    buf[0] = 0;
    while (!finito) {
        len = edita_riga(buf, len, max, leggi_byte(), eco, &finito);
        scrivi(eco);
    }
    parla(buf);
    return len;
}

void volume(int livello)
{
    lpc_guadagno(livello);
}

void aspetta_silenzio(void)
{
    while (lpc_occupato()) voce_travasa_rx();
}
