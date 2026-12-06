## Vincoli per Digilent Cmod A7-35T (pin dal Cmod-A7-Master.xdc)

## Clock 12 MHz
set_property -dict { PACKAGE_PIN L17 IOSTANDARD LVCMOS33 } [get_ports sysclk]
create_clock -period 83.333 -name sys_clk_pin -waveform {0.000 41.667} [get_ports sysclk]

## Pulsante BTN0 = reset
set_property -dict { PACKAGE_PIN A18 IOSTANDARD LVCMOS33 } [get_ports btn0]

## LED
set_property -dict { PACKAGE_PIN A17 IOSTANDARD LVCMOS33 } [get_ports {led[0]}]
set_property -dict { PACKAGE_PIN C16 IOSTANDARD LVCMOS33 } [get_ports {led[1]}]

## Conteggio q(0..9) su pio26..pio35
set_property -dict { PACKAGE_PIN R3 IOSTANDARD LVCMOS33 } [get_ports {cnt_out[0]}]
set_property -dict { PACKAGE_PIN T3 IOSTANDARD LVCMOS33 } [get_ports {cnt_out[1]}]
set_property -dict { PACKAGE_PIN R2 IOSTANDARD LVCMOS33 } [get_ports {cnt_out[2]}]
set_property -dict { PACKAGE_PIN T1 IOSTANDARD LVCMOS33 } [get_ports {cnt_out[3]}]
set_property -dict { PACKAGE_PIN T2 IOSTANDARD LVCMOS33 } [get_ports {cnt_out[4]}]
set_property -dict { PACKAGE_PIN U1 IOSTANDARD LVCMOS33 } [get_ports {cnt_out[5]}]
set_property -dict { PACKAGE_PIN W2 IOSTANDARD LVCMOS33 } [get_ports {cnt_out[6]}]
set_property -dict { PACKAGE_PIN V2 IOSTANDARD LVCMOS33 } [get_ports {cnt_out[7]}]
set_property -dict { PACKAGE_PIN W3 IOSTANDARD LVCMOS33 } [get_ports {cnt_out[8]}]
set_property -dict { PACKAGE_PIN V3 IOSTANDARD LVCMOS33 } [get_ports {cnt_out[9]}]

## Clock 10 MHz di monitor su pio36
set_property -dict { PACKAGE_PIN W5 IOSTANDARD LVCMOS33 } [get_ports clk_mon]

## Uscite e ingresso asincroni rispetto al mondo esterno: nessun vincolo di timing
set_false_path -to   [get_ports {cnt_out[*] clk_mon led[*]}]
set_false_path -from [get_ports btn0]

## Configurazione
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
set_property BITSTREAM.CONFIG.SPI_BUSWIDTH 4 [current_design]
set_property BITSTREAM.CONFIG.CONFIGRATE 33 [current_design]
