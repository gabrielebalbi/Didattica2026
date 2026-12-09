## Vincoli sintesi vocale con MicroBlaze - Digilent Cmod A7-35T (pin dal Cmod-A7-Master.xdc)
## Il clock del quarzo (12 MHz) e' vincolato dal clock wizard.

set_property -dict { PACKAGE_PIN L17 IOSTANDARD LVCMOS33 } [get_ports sys_clock]

## BTN0 = reset (attivo alto), BTN1 = ingresso GPIO
set_property -dict { PACKAGE_PIN A18 IOSTANDARD LVCMOS33 } [get_ports reset]
set_property -dict { PACKAGE_PIN B18 IOSTANDARD LVCMOS33 } [get_ports {btn1[0]}]

## UART USB del Cmod
set_property -dict { PACKAGE_PIN J18 IOSTANDARD LVCMOS33 } [get_ports usb_uart_txd]
set_property -dict { PACKAGE_PIN J17 IOSTANDARD LVCMOS33 } [get_ports usb_uart_rxd]

## LED
set_property -dict { PACKAGE_PIN A17 IOSTANDARD LVCMOS33 } [get_ports {led[0]}]
set_property -dict { PACKAGE_PIN C16 IOSTANDARD LVCMOS33 } [get_ports {led[1]}]

## Uscita audio PDM su pio26 (pin DIP 26) e il suo complemento su pio27 (pin DIP 27).
##  - con l'LM386: pio26 -> condensatore in serie -> IN del modulo (pio27 libero)
##  - con un buzzer: tra pio26 e pio27 (doppia escursione, +6 dB), oppure tra pio26 e GND
set_property -dict { PACKAGE_PIN R3 IOSTANDARD LVCMOS33 DRIVE 16 SLEW SLOW } [get_ports audio]
set_property -dict { PACKAGE_PIN T3 IOSTANDARD LVCMOS33 DRIVE 16 SLEW SLOW } [get_ports audio_n]

set_false_path -to   [get_ports {audio audio_n led[*] usb_uart_txd}]
set_false_path -from [get_ports {reset btn1[*] usb_uart_rxd}]

## Configurazione
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
set_property BITSTREAM.CONFIG.SPI_BUSWIDTH 4 [current_design]
set_property BITSTREAM.CONFIG.CONFIGRATE 33 [current_design]
