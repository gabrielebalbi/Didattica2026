## Vincoli sintetizzatore vocale - Digilent Cmod A7-35T (pin dal Cmod-A7-Master.xdc)

## Clock 12 MHz
set_property -dict { PACKAGE_PIN L17 IOSTANDARD LVCMOS33 } [get_ports clk]
create_clock -period 83.333 -name sys_clk_pin -waveform {0.000 41.667} [get_ports clk]

## Pulsanti: BTN0 = reset, BTN1 = parla
set_property -dict { PACKAGE_PIN A18 IOSTANDARD LVCMOS33 } [get_ports {btn[0]}]
set_property -dict { PACKAGE_PIN B18 IOSTANDARD LVCMOS33 } [get_ports {btn[1]}]

## Uscita audio PDM su pio26 (pin DIP 26, accanto a VU=24 e GND=25) -> IN del modulo LM386
set_property -dict { PACKAGE_PIN R3 IOSTANDARD LVCMOS33 DRIVE 8 SLEW SLOW } [get_ports audio]

## LED
set_property -dict { PACKAGE_PIN A17 IOSTANDARD LVCMOS33 } [get_ports {led[0]}]
set_property -dict { PACKAGE_PIN C16 IOSTANDARD LVCMOS33 } [get_ports {led[1]}]
set_property -dict { PACKAGE_PIN B17 IOSTANDARD LVCMOS33 } [get_ports rgb_b_n]
set_property -dict { PACKAGE_PIN B16 IOSTANDARD LVCMOS33 } [get_ports rgb_g_n]
set_property -dict { PACKAGE_PIN C17 IOSTANDARD LVCMOS33 } [get_ports rgb_r_n]

set_false_path -to   [get_ports {audio led[*] rgb_*}]
set_false_path -from [get_ports {btn[*]}]

## Configurazione
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
set_property BITSTREAM.CONFIG.SPI_BUSWIDTH 4 [current_design]
set_property BITSTREAM.CONFIG.CONFIGRATE 33 [current_design]
