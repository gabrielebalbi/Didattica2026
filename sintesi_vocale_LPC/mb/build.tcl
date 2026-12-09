# build.tcl - apre il progetto creato da crea_progetto.tcl, esegue sintesi e implementazione
# fino al bitstream (gli stessi run che si lanciano dalla GUI) ed esporta la piattaforma .xsa.
# Uso:  C:\XVITIS\Vivado\2020.2\bin\vivado.bat -mode batch -source build.tcl
set mb  [file dirname [file normalize [info script]]]
set out $mb/build
file mkdir $out
open_project $mb/vivado/sintesi_vocale_mb.xpr

reset_run synth_1
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} {
  puts "ERRORE: implementazione non completata"; exit 1
}

open_run impl_1
report_timing_summary -file $out/timing.rpt
report_utilization    -file $out/utilization.rpt

set impl [get_property DIRECTORY [get_runs impl_1]]
file copy -force $impl/sistema_wrapper.bit $out/sistema.bit
foreach mmi [glob -nocomplain $impl/*.mmi] { file copy -force $mmi $out/sistema.mmi }
write_hw_platform -fixed -include_bit -force $out/sistema.xsa
puts "BUILD OK: $out/sistema.bit, $out/sistema.xsa"
close_project
