# program.tcl - carica bitstream ed eseguibile via JTAG (volatile) e avvia il programma.
# Uso:  C:\XVITIS\Vitis\2020.2\bin\xsct.bat program.tcl
set mb  [file dirname [file normalize [info script]]]
set bit $mb/build/sistema.bit
set elf $mb/sw/workspace/voce/Release/voce.elf

connect
targets -set -nocase -filter {name =~ "*xc7a35t*"}
fpga -file $bit
after 500
targets -set -nocase -filter {name =~ "*MicroBlaze*#0*"}
rst -processor
dow $elf
con
puts "PROGRAMMATO: $bit + $elf"
disconnect
