# elsa_fonemi.ps1 - fa pronunciare un testo alla voce italiana "Microsoft Elsa",
# salva l'audio (8 kHz, 16 bit, mono) e i fonemi con la loro posizione temporale.
# Uso: powershell -File elsa_fonemi.ps1 "<testo>" <out.wav> <out_fonemi.csv>
param([string]$testo, [string]$wav, [string]$csv)
Add-Type -AssemblyName System.Speech
Add-Type -ReferencedAssemblies System.Speech -TypeDefinition @"
using System; using System.Collections.Generic; using System.Speech.Synthesis;
using System.Speech.AudioFormat; using System.Text;
public static class Elsa {
  public static List<string> Parla(string testo, string wav, int rate) {
    var righe = new List<string>();
    righe.Add("inizio_ms,durata_ms,fonema,unicode");
    using (var s = new SpeechSynthesizer()) {
      s.SelectVoice("Microsoft Elsa Desktop");
      s.Rate = rate;
      s.SetOutputToWaveFile(wav, new SpeechAudioFormatInfo(8000, AudioBitsPerSample.Sixteen, AudioChannel.Mono));
      s.PhonemeReached += (o, e) => {
        var u = new StringBuilder();
        foreach (char c in e.Phoneme) u.AppendFormat("U+{0:X4} ", (int)c);
        righe.Add(string.Format("{0},{1},{2},{3}", (int)e.AudioPosition.TotalMilliseconds,
                  (int)e.Duration.TotalMilliseconds, e.Phoneme.Replace(",", " "), u.ToString().Trim()));
      };
      s.Speak(testo);
      s.SetOutputToNull();
    }
    return righe;
  }
}
"@
$righe = [Elsa]::Parla($testo, $wav, -1)
[System.IO.File]::WriteAllLines($csv, $righe, (New-Object System.Text.UTF8Encoding($false)))
"fonemi: $($righe.Count - 1)"
