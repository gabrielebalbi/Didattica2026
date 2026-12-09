# sim_axi.ps1 - testbench della periferica lpc_axi (Vivado 2020.2, scheda Cmod A35T).
# Usa ..\build\fisso\riferimento.txt se c'e', altrimenti ..\riferimento\riferimento.txt.
$ErrorActionPreference = "Stop"
$bin = "C:\XVITIS\Vivado\2020.2\bin"
$mb  = $PSScriptRoot
$src = Split-Path $mb -Parent
$out = Join-Path $mb "build\sim"
New-Item -ItemType Directory -Force $out | Out-Null
$rif = "$src\build\fisso\riferimento.txt"
if (-not (Test-Path $rif)) { $rif = "$src\riferimento\riferimento.txt" }
Copy-Item $rif $out -Force
Push-Location $out
try {
  & "$bin\xvhdl.bat" "$src\rtl\lpc_rom_pkg.vhd" "$src\rtl\lpc_synth.vhd" "$src\rtl\pdm.vhd" `
    "$mb\ip\lpc_axi\lpc_axi.vhd" "$mb\ip\lpc_axi\tb_lpc_axi.vhd"
  if ($LASTEXITCODE) { throw "xvhdl fallito" }
  & "$bin\xelab.bat" tb_lpc_axi -s sim_axi -timescale 1ns/1ps
  if ($LASTEXITCODE) { throw "xelab fallito" }
  & "$bin\xsim.bat" sim_axi -R
} finally { Pop-Location }
