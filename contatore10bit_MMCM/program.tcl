# program.tcl - carica il .bit nella FPGA del Cmod A7 via JTAG (volatile)
# Uso:  vivado -mode batch -source program.tcl
set here [file dirname [file normalize [info script]]]
open_hw_manager
connect_hw_server -allow_non_jtag
set targets [get_hw_targets]
puts "TARGETS: $targets"
if {[llength $targets] == 0} { puts "NESSUNA_SCHEDA"; exit 1 }
open_hw_target [lindex $targets 0]
set dev [lindex [get_hw_devices xc7a35t*] 0]
puts "DEVICE: $dev"
current_hw_device $dev
set_property PROGRAM.FILE $here/build/contatore10bit_cmod_a7.bit $dev
program_hw_devices $dev
refresh_hw_device $dev
puts "DONE_PIN: [get_property REGISTER.IR.BIT5_DONE $dev]"
close_hw_target
disconnect_hw_server
