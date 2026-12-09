# build.tcl - sintesi -> bitstream del sintetizzatore vocale (Cmod A7-35T, Vivado 2020.2)
# Uso: C:\XVITIS\Vivado\2020.2\bin\vivado.bat -mode batch -source build.tcl
set here [file dirname [file normalize [info script]]]
set out  $here/build
file mkdir $out
read_vhdl [list $here/rtl/lpc_rom_pkg.vhd $here/rtl/lpc_synth.vhd $here/rtl/frase_rom.vhd $here/rtl/pdm.vhd $here/rtl/top_cmod_a7.vhd]
read_xdc  $here/cmod_a7.xdc
synth_design -top top_cmod_a7 -part xc7a35tcpg236-1
opt_design
place_design
route_design
report_timing_summary -file $out/timing.rpt
report_utilization    -file $out/utilization.rpt
write_bitstream -force $out/sintesi_vocale.bit
write_cfgmem -force -format bin -interface SPIx4 -size 4 \
  -loadbit "up 0x0 $out/sintesi_vocale.bit" $out/sintesi_vocale.bin
