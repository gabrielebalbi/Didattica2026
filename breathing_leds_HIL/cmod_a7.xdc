## Vincoli breathing_leds - Digilent Cmod A7-35T (pin dal Cmod-A7-Master.xdc)

## Clock 12 MHz
set_property -dict { PACKAGE_PIN L17 IOSTANDARD LVCMOS33 } [get_ports clk]
create_clock -period 83.333 -name sys_clk_pin -waveform {0.000 41.667} [get_ports clk]

## BTN0 = reset
set_property -dict { PACKAGE_PIN A18 IOSTANDARD LVCMOS33 } [get_ports btn0]

## LED verdi (attivi alti)
set_property -dict { PACKAGE_PIN A17 IOSTANDARD LVCMOS33 } [get_ports {led[0]}]
set_property -dict { PACKAGE_PIN C16 IOSTANDARD LVCMOS33 } [get_ports {led[1]}]

## LED RGB (anodo comune, attivi bassi)
set_property -dict { PACKAGE_PIN B17 IOSTANDARD LVCMOS33 } [get_ports rgb_b_n]
set_property -dict { PACKAGE_PIN B16 IOSTANDARD LVCMOS33 } [get_ports rgb_g_n]
set_property -dict { PACKAGE_PIN C17 IOSTANDARD LVCMOS33 } [get_ports rgb_r_n]

set_false_path -to   [get_ports {led[*] rgb_*}]
set_false_path -from [get_ports btn0]

## Configurazione
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
set_property BITSTREAM.CONFIG.SPI_BUSWIDTH 4 [current_design]
set_property BITSTREAM.CONFIG.CONFIGRATE 33 [current_design]
