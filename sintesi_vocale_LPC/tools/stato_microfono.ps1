# stato_microfono.ps1 - legge (e se richiesto corregge) muto e volume del microfono predefinito
# tramite Core Audio (IAudioEndpointVolume). Uso: powershell -File stato_microfono.ps1 [-Riattiva]
param([switch]$Riattiva)
Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices;
[Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IAudioEndpointVolume {
  int f(); int g(); int h(); int i();
  int SetMasterVolumeLevelScalar(float level, Guid ctx); int j();
  int GetMasterVolumeLevelScalar(out float level);
  int k(); int l(); int m(); int n();
  int SetMute([MarshalAs(UnmanagedType.Bool)] bool mute, Guid ctx);
  int GetMute([MarshalAs(UnmanagedType.Bool)] out bool mute);
}
[Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMDevice { int Activate(ref Guid id, int ctx, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object o); }
[Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IMMDeviceEnumerator { int f(); int GetDefaultAudioEndpoint(int flow, int role, out IMMDevice d); }
[ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class MMDeviceEnumerator { }
public static class Mic {
  static IAudioEndpointVolume Vol() {
    var en = (IMMDeviceEnumerator)(new MMDeviceEnumerator());
    IMMDevice dev; Marshal.ThrowExceptionForHR(en.GetDefaultAudioEndpoint(1, 0, out dev));  // 1 = cattura
    var iid = typeof(IAudioEndpointVolume).GUID; object o;
    Marshal.ThrowExceptionForHR(dev.Activate(ref iid, 23, IntPtr.Zero, out o));
    return (IAudioEndpointVolume)o;
  }
  public static string Stato() { var v = Vol(); float l; bool m; v.GetMasterVolumeLevelScalar(out l); v.GetMute(out m);
    return string.Format("muto={0} volume={1:P0}", m, l); }
  public static void Riattiva(float livello) { var v = Vol(); v.SetMute(false, Guid.Empty); v.SetMasterVolumeLevelScalar(livello, Guid.Empty); }
}
"@
"prima:  " + [Mic]::Stato()
if ($Riattiva) { [Mic]::Riattiva(0.8); "dopo:   " + [Mic]::Stato() }
