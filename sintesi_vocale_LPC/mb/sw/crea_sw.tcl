# crea_sw.tcl - crea (o ricrea) il workspace Vitis 2020.2 della sintesi vocale e compila voce.elf.
# Uso:  C:\XVITIS\Vitis\2020.2\bin\xsct.bat crea_sw.tcl
# Il workspace (sw\workspace) si apre anche nell'IDE Vitis; i sorgenti restano in sw\src
# (collegati, non copiati: modificarli nell'IDE modifica gli originali).
set sw  [file dirname [file normalize [info script]]]
set mb  [file dirname $sw]
set ws  $sw/workspace
set xsa $mb/build/sistema.xsa

file delete -force $ws
setws $ws

platform create -name piattaforma -hw $xsa -proc microblaze_0 -os standalone -out $ws
platform write
platform generate
set dominio standalone_domain
puts "DOMINIO: $dominio"

app create -name voce -platform piattaforma -domain $dominio -template {Empty Application} -lang c
importsources -name voce -path $sw/src -soft-link
app config -name voce build-config release
app config -name voce -set compiler-optimization {Optimize for size (-Os)}
app config -name voce -add libraries m

# stack e heap da 8 KB; tutte le sezioni nella SRAM esterna (axi_emc, 512 KB), come nei
# workspace McDMA di Didattica2026: restano in memoria locale solo i vettori a 0x0
set ld [file join $ws voce src lscript.ld]
set f [open $ld r]; set t [read $f]; close $f
regsub {_STACK_SIZE : 0x[0-9A-Fa-f]+} $t {_STACK_SIZE : 0x2000} t
regsub {_HEAP_SIZE : 0x[0-9A-Fa-f]+} $t {_HEAP_SIZE : 0x2000} t
if {![regexp {\n\s*(\S*axi_emc\S*)\s*:\s*ORIGIN} $t -> sram]} { error "regione axi_emc non trovata in $ld" }
regsub -all {\}\s*>\s*\S+} $t "\} > $sram" t
puts "SEZIONI IN: $sram"
set f [open $ld w]; puts -nonewline $f $t; close $f

app build -name voce
puts "ELF: [file join $ws voce Release voce.elf]"
