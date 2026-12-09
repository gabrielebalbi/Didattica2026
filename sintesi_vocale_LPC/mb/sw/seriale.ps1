# seriale.ps1 - prova della demo dalla seriale del Cmod (115200 8N1), senza terminale:
# aspetta la domanda, risponde con un nome e controlla la risposta del Cmod.
# Uso:  powershell -File seriale.ps1 [-nome Marco] [-porta COM5] [-secondi 30]
param([string]$nome = "Marco", [string]$porta = "", [int]$secondi = 30)
$ErrorActionPreference = "Stop"
if (-not $porta) {
  # la UART del Cmod e' il secondo canale del chip FTDI: si prova ogni "USB Serial Port"
  $porte = Get-CimInstance Win32_PnPEntity | Where-Object { $_.Name -match "USB Serial Port \((COM\d+)\)" } |
           ForEach-Object { [regex]::Match($_.Name, "COM\d+").Value }
  if (-not $porte) { throw "nessuna porta USB Serial Port trovata" }
  $porta = ($porte | Sort-Object { [int]($_ -replace "COM", "") } | Select-Object -Last 1)
}
"porta: $porta"
$sp = New-Object System.IO.Ports.SerialPort $porta, 115200, "None", 8, "One"
$sp.Encoding = [System.Text.Encoding]::GetEncoding(28591)    # Latin-1: un byte = un carattere
$sp.ReadTimeout = 200
$sp.Open()
function Read-Fino([string]$cosa, [int]$s) {
  $t = ""; $fine = (Get-Date).AddSeconds($s)
  while ((Get-Date) -lt $fine -and -not $t.Contains($cosa)) {
    try { $t += $sp.ReadExisting() } catch {}
    Start-Sleep -Milliseconds 50
  }
  return $t
}
try {
  $a = Read-Fino "chiami?" $secondi
  "<< $a"
  if (-not $a.Contains("chiami?")) { throw "domanda non ricevuta" }
  $sp.Write("$nome`r")
  $b = Read-Fino "conoscerti $nome" $secondi
  "<< $b"
  if ($b.Contains("conoscerti $nome")) { "ESITO: OK" } else { "ESITO: risposta non ricevuta" }
} finally { $sp.Close() }
