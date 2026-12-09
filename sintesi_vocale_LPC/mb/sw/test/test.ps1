# test.ps1 - compila sul PC (gcc MinGW incluso in Vivado 2020.2) la parte in C puro della
# sintesi vocale insieme a test_voce.c, ed esegue i test.
$ErrorActionPreference = "Stop"
$gcc  = "C:\XVITIS\Vivado\2020.2\tps\mingw\4.4.3\win64.o\nt64\bin\gcc.exe"
$test = $PSScriptRoot
$src  = Join-Path (Split-Path $test -Parent) "src"
$out  = Join-Path (Split-Path (Split-Path $test -Parent) -Parent) "build\test"
New-Item -ItemType Directory -Force $out | Out-Null
# esclusi i file che usano l'hardware del MicroBlaze
$escludi = @("lpc_drv.c", "voce.c", "main.c")
$c = Get-ChildItem "$src\*.c" | Where-Object { $escludi -notcontains $_.Name } | ForEach-Object { $_.FullName }
$env:PATH = (Split-Path $gcc) + ";" + $env:PATH
& $gcc -std=c99 -Wall -Wextra -O1 -I $src -I $test -o "$out\test_voce.exe" "$test\test_voce.c" @c -lm
if ($LASTEXITCODE) { throw "compilazione fallita" }
& "$out\test_voce.exe"
if ($LASTEXITCODE) { throw "test falliti" }
