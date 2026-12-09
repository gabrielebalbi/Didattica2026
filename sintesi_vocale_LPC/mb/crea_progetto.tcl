# crea_progetto.tcl - crea il progetto Vivado 2020.2 navigabile in GUI della sintesi vocale
# con MicroBlaze: block design "sistema" con clock wizard, MicroBlaze (32 KB locali, cache
# da 8 KB), SRAM esterna da 512 KB via axi_emc (come CMOD_A35t_emc_uart_iic_spi di
# Didattica2026), UARTlite, GPIO (LED e BTN1) e la periferica lpc_axi come module reference.
# Il programma sta nella SRAM esterna: non ci sono limiti pratici di dimensione dell'ELF.
# Uso:  C:\XVITIS\Vivado\2020.2\bin\vivado.bat -mode batch -source crea_progetto.tcl
# Poi:  vivado vivado\sintesi_vocale_mb.xpr   (la cartella vivado\ e' rigenerabile da qui)
set mb   [file dirname [file normalize [info script]]]
set root [file dirname $mb]

create_project sintesi_vocale_mb $mb/vivado -part xc7a35tcpg236-1 -force
set_property target_language VHDL [current_project]
# board file Digilent del Cmod A7 (copia in board_files/): servono per la SRAM "cellular_ram"
set_property board_part_repo_paths [list $mb/board_files] [current_project]
set_property board_part digilentinc.com:cmod_a7-35t:part0:1.1 [current_project]

# sorgenti RTL (per riferimento, non copiati) e vincoli
add_files -norecurse [list $root/rtl/lpc_rom_pkg.vhd $root/rtl/lpc_synth.vhd $root/rtl/pdm.vhd \
                           $mb/ip/lpc_axi/lpc_axi.vhd]
add_files -fileset constrs_1 -norecurse $mb/cmod_a7_mb.xdc
add_files -fileset sim_1 -norecurse $mb/ip/lpc_axi/tb_lpc_axi.vhd
set_property top tb_lpc_axi [get_filesets sim_1]
update_compile_order -fileset sources_1

# ---------------------------------------------------------------- block design
create_bd_design sistema

# porte esterne
create_bd_port -dir I -type clk -freq_hz 12000000 sys_clock
create_bd_port -dir I -type rst reset
set_property CONFIG.POLARITY ACTIVE_HIGH [get_bd_ports reset]
create_bd_port -dir O usb_uart_txd
create_bd_port -dir I usb_uart_rxd
create_bd_port -dir O -from 1 -to 0 led
create_bd_port -dir I -from 0 -to 0 btn1
create_bd_port -dir O audio
create_bd_port -dir O audio_n

# clock: 12 MHz del quarzo -> 50 MHz di sistema
create_bd_cell -type ip -vlnv xilinx.com:ip:clk_wiz clk_wiz_0
set_property -dict [list CONFIG.PRIM_IN_FREQ 12.000 CONFIG.CLKOUT1_REQUESTED_OUT_FREQ 50.000 \
                         CONFIG.USE_RESET false CONFIG.USE_LOCKED true \
                         CONFIG.PRIM_SOURCE Single_ended_clock_capable_pin] [get_bd_cells clk_wiz_0]
connect_bd_net [get_bd_ports sys_clock] [get_bd_pins clk_wiz_0/clk_in1]

# MicroBlaze con 32 KB di memoria locale, debug via JTAG, bus periferiche AXI e cache
# istruzioni/dati da 8 KB verso la SRAM esterna
create_bd_cell -type ip -vlnv xilinx.com:ip:microblaze microblaze_0
apply_bd_automation -rule xilinx.com:bd_rule:microblaze -config [list \
    axi_intc 0 axi_periph Enabled cache 8KB clk /clk_wiz_0/clk_out1 \
    debug_module {Debug Only} ecc None local_mem 32KB preset None] [get_bd_cells microblaze_0]

# reset: BTN0 (attivo alto: la polarita' arriva dalla porta "reset") e lock del clock wizard
set rst [get_bd_cells -filter {VLNV =~ "*proc_sys_reset*"}]
connect_bd_net [get_bd_ports reset] [get_bd_pins $rst/ext_reset_in]
if {[llength [get_bd_nets -of_objects [get_bd_pins $rst/dcm_locked]]] == 0} {
  connect_bd_net [get_bd_pins clk_wiz_0/locked] [get_bd_pins $rst/dcm_locked]
}

# UART verso il PC (USB-UART del Cmod)
create_bd_cell -type ip -vlnv xilinx.com:ip:axi_uartlite axi_uartlite_0
set_property CONFIG.C_BAUDRATE 115200 [get_bd_cells axi_uartlite_0]
connect_bd_net [get_bd_ports usb_uart_rxd] [get_bd_pins axi_uartlite_0/rx]
connect_bd_net [get_bd_ports usb_uart_txd] [get_bd_pins axi_uartlite_0/tx]

# GPIO: canale 1 = 2 LED in uscita, canale 2 = BTN1 in ingresso
create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio axi_gpio_0
set_property -dict [list CONFIG.C_GPIO_WIDTH 2 CONFIG.C_ALL_OUTPUTS 1 \
                         CONFIG.C_IS_DUAL 1 CONFIG.C_GPIO2_WIDTH 1 CONFIG.C_ALL_INPUTS_2 1] \
    [get_bd_cells axi_gpio_0]
connect_bd_net [get_bd_ports led]  [get_bd_pins axi_gpio_0/gpio_io_o]
connect_bd_net [get_bd_ports btn1] [get_bd_pins axi_gpio_0/gpio2_io_i]

# sintetizzatore vocale: periferica custom dal sorgente VHDL
create_bd_cell -type module -reference lpc_axi lpc_axi_0
set_property CONFIG.CYC_PER_SAMPLE 6250 [get_bd_cells lpc_axi_0]
connect_bd_net [get_bd_ports audio] [get_bd_pins lpc_axi_0/audio]
connect_bd_net [get_bd_ports audio_n] [get_bd_pins lpc_axi_0/audio_n]

# SRAM esterna 512 KB x 8 bit (cellular_ram del board file, tempi dal preset della scheda)
create_bd_cell -type ip -vlnv xilinx.com:ip:axi_emc axi_emc_0
set_property -dict [list CONFIG.EMC_BOARD_INTERFACE cellular_ram CONFIG.USE_BOARD_FLOW true] \
    [get_bd_cells axi_emc_0]
apply_bd_automation -rule xilinx.com:bd_rule:board -config [list Board_Interface {cellular_ram ( Cellular RAM ) } \
    Manual_Source Auto] [get_bd_intf_pins axi_emc_0/EMC_INTF]
apply_bd_automation -rule xilinx.com:bd_rule:axi4 -config [list \
    Clk_master Auto Clk_slave Auto Clk_xbar Auto Master {/microblaze_0 (Cached)} \
    Slave /axi_emc_0/S_AXI_MEM intc_ip Auto master_apm 0] [get_bd_intf_pins axi_emc_0/S_AXI_MEM]
if {[llength [get_bd_nets -of_objects [get_bd_pins axi_emc_0/rdclk]]] == 0} {
  connect_bd_net [get_bd_pins clk_wiz_0/clk_out1] [get_bd_pins axi_emc_0/rdclk]
}

# collegamento delle periferiche al bus AXI del MicroBlaze
foreach s [list axi_uartlite_0/S_AXI axi_gpio_0/S_AXI lpc_axi_0/s_axi] {
  apply_bd_automation -rule xilinx.com:bd_rule:axi4 -config [list \
      Clk_master Auto Clk_slave Auto Clk_xbar Auto Master {/microblaze_0 (Periph)} \
      Slave /$s intc_ip {New AXI Interconnect} master_apm 0] [get_bd_intf_pins $s]
}

assign_bd_address
set_property offset 0x60000000 [get_bd_addr_segs -filter {NAME =~ "*axi_emc_0*"}]
regenerate_bd_layout
validate_bd_design
save_bd_design

# wrapper HDL come top del progetto
set bd [get_files sistema.bd]
make_wrapper -files $bd -top
add_files -norecurse [file join [file dirname $bd] hdl sistema_wrapper.vhd]
set_property top sistema_wrapper [current_fileset]
update_compile_order -fileset sources_1
puts "PROGETTO CREATO: $mb/vivado/sintesi_vocale_mb.xpr"
close_project
