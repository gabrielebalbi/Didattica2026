# build.tcl - flusso non-project: sintesi, implementazione, bitstream per Cmod A7-35T
# Uso:  vivado -mode batch -source build.tcl
set here [file dirname [file normalize [info script]]]
set out  $here/build
file mkdir $out

read_vhdl [list $here/contatore10bit.vhd $here/top_cmod_a7.vhd]
read_xdc  $here/cmod_a7.xdc

synth_design -top top_cmod_a7 -part xc7a35tcpg236-1
opt_design
place_design
route_design

report_timing_summary -file $out/timing.rpt
report_utilization    -file $out/utilization.rpt
write_bitstream -force $out/contatore10bit_cmod_a7.bit
# file .bin per la flash SPI (programmazione persistente)
write_cfgmem -force -format bin -interface SPIx4 -size 4 \
  -loadbit "up 0x0 $out/contatore10bit_cmod_a7.bit" $out/contatore10bit_cmod_a7.bin
