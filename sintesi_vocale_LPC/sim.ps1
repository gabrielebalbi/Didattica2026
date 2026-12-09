# sim.ps1 - testbench bit-true del sintetizzatore (Vivado 2020.2, scheda Cmod A35T).
# Usa build\fisso\riferimento.txt se rigenerato da tools\modello_fisso.py, altrimenti
# la copia versionata riferimento\riferimento.txt (stessa tabella di rtl\lpc_rom_pkg.vhd).
$ErrorActionPreference = "Stop"
$bin = "C:\XVITIS\Vivado\2020.2\bin"
$src = $PSScriptRoot
$out = Join-Path $src "build\sim"
New-Item -ItemType Directory -Force $out | Out-Null
$rif = "$src\build\fisso\riferimento.txt"
if (-not (Test-Path $rif)) { $rif = "$src\riferimento\riferimento.txt" }
Copy-Item $rif $out -Force
Push-Location $out
try {
  & "$bin\xvhdl.bat" "$src\rtl\lpc_rom_pkg.vhd" "$src\rtl\lpc_synth.vhd" "$src\rtl\frase_rom.vhd" "$src\rtl\tb_lpc_synth.vhd"
  if ($LASTEXITCODE) { throw "xvhdl fallito" }
  & "$bin\xelab.bat" tb_lpc_synth -s sim_tb -timescale 1ns/1ps
  if ($LASTEXITCODE) { throw "xelab fallito" }
  & "$bin\xsim.bat" sim_tb -R
} finally { Pop-Location }
