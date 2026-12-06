# sim.ps1 - simulazione con xsim (Vivado 2020.2, scheda Cmod A35T)
# Uso:  powershell -File sim.ps1      (i file generati restano in build\sim)
$ErrorActionPreference = "Stop"
$bin = "C:\XVITIS\Vivado\2020.2\bin"
$src = $PSScriptRoot
$out = Join-Path $src "build\sim"
New-Item -ItemType Directory -Force $out | Out-Null
Push-Location $out
try {
  & "$bin\xvhdl.bat" "$src\contatore10bit.vhd" "$src\tb_contatore10bit.vhd"
  if ($LASTEXITCODE) { throw "xvhdl fallito" }
  & "$bin\xelab.bat" tb_contatore10bit -s sim_tb
  if ($LASTEXITCODE) { throw "xelab fallito" }
  & "$bin\xsim.bat" sim_tb -R
} finally { Pop-Location }
