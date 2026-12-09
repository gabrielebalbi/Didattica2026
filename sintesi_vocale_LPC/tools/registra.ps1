# registra.ps1 - registra dal microfono del laptop (MCI/winmm, nessuna installazione).
# Uso:
#   powershell -File registra.ps1 <out.wav> <secondi> [file_da_riprodurre.wav]
# Se si da' un file da riprodurre, lo suona dagli altoparlanti mentre registra
# (anello acustico altoparlante -> aria -> microfono). Senza, registra e basta
# (es. per ascoltare l'LM386 pilotato dal Cmod).
param([string]$out, [double]$secondi, [string]$suona = "", [int]$fs = 16000, [int]$ch = 1)
Add-Type -Namespace W -Name Mci -MemberDefinition @"
[System.Runtime.InteropServices.DllImport("winmm.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
public static extern int mciSendString(string cmd, System.Text.StringBuilder ret, int len, System.IntPtr cb);
"@
function Invoke-Mci([string]$c) {
  $r = [W.Mci]::mciSendString($c, $null, 0, [IntPtr]::Zero)
  if ($r -ne 0) { throw "MCI '$c' errore $r" }
}
Invoke-Mci "open new type waveaudio alias mic"
Invoke-Mci "set mic time format ms bitspersample 16 channels $ch samplespersec $fs bytespersec $($fs*2*$ch) alignment $(2*$ch)"
Invoke-Mci "record mic"
Start-Sleep -Milliseconds 300
if ($suona) { (New-Object System.Media.SoundPlayer $suona).PlaySync() }
$resto = [int]($secondi * 1000) - 300
if ($suona) { $resto = 600 }
if ($resto -gt 0) { Start-Sleep -Milliseconds $resto }
Invoke-Mci "stop mic"
Invoke-Mci "save mic `"$out`""
Invoke-Mci "close mic"
"registrato: $out"
