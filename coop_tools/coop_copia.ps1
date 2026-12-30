# COOP v95: prepara a "copia de batalha" (uma 2a janela do jogo so para a batalha entre jogadores).
# O WSE2 so deixa abrir uma copia do jogo por vez (mutex "WSE2 Mutex"). Este script, chamado pelo auxiliar:
#  1) acha o jogo aberto (mb_warband_wse2*.exe, sem os servidores dedicados);
#  2) fecha o handle "WSE2 Mutex" dentro dele (o jogo continua normal; so deixa de bloquear a 2a copia);
#  3) escreve:  OK<TAB>pid<TAB>caminho do exe<TAB>linha de comando   (ou ERRO<TAB>motivo)
# Roda no PowerShell de 64 bits (o jogo e 64 bits).
$ErrorActionPreference = "Stop"
try {
  $src = @'
using System;
using System.Runtime.InteropServices;
public static class CoopMutex {
  [StructLayout(LayoutKind.Sequential)]
  struct ENTRY { public IntPtr Object; public IntPtr Pid; public IntPtr Handle; public uint Access;
                 public ushort Creator; public ushort TypeIndex; public uint Attr; public uint Reserved; }
  [DllImport("ntdll.dll")] static extern int NtQuerySystemInformation(int c, IntPtr b, int l, out int r);
  [DllImport("ntdll.dll")] static extern int NtQueryObject(IntPtr h, int c, IntPtr b, int l, out int r);
  [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(uint a, bool i, int pid);
  [DllImport("kernel32.dll")] static extern IntPtr GetCurrentProcess();
  [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
  [DllImport("kernel32.dll")] static extern bool DuplicateHandle(IntPtr sp, IntPtr sh, IntPtr tp, out IntPtr th, uint a, bool i, uint o);
  static string Nome(IntPtr h) {
    IntPtr b = Marshal.AllocHGlobal(4096); int r;
    try { if (NtQueryObject(h, 1, b, 4096, out r) != 0) return null;
          ushort len = (ushort)Marshal.ReadInt16(b); IntPtr s = Marshal.ReadIntPtr(b, IntPtr.Size);
          return len == 0 || s == IntPtr.Zero ? "" : Marshal.PtrToStringUni(s, len / 2); }
    finally { Marshal.FreeHGlobal(b); }
  }
  // 1 = fechado, 0 = nao havia (ja estava livre), negativo = erro
  public static int Fechar(int pid, string alvo) {
    int tam = 1 << 22, r; IntPtr buf;
    while (true) { buf = Marshal.AllocHGlobal(tam);
      int st = NtQuerySystemInformation(64, buf, tam, out r);
      if (st == unchecked((int)0xC0000004)) { Marshal.FreeHGlobal(buf); tam *= 2; continue; }
      if (st != 0) { Marshal.FreeHGlobal(buf); return -1; }
      break; }
    IntPtr proc = OpenProcess(0x0040, false, pid);
    if (proc == IntPtr.Zero) { Marshal.FreeHGlobal(buf); return -2; }
    long n = Marshal.ReadIntPtr(buf).ToInt64(); int tamE = Marshal.SizeOf(typeof(ENTRY));
    int res = 0;
    for (long i = 0; i < n; i++) {
      ENTRY e = (ENTRY)Marshal.PtrToStructure(new IntPtr(buf.ToInt64() + IntPtr.Size * 2 + i * tamE), typeof(ENTRY));
      if (e.Pid.ToInt64() != pid) continue;
      if (e.Access == 0x0012019f || e.Access == 0x001a019f || e.Access == 0x00120189) continue;
      IntPtr d;
      if (!DuplicateHandle(proc, e.Handle, GetCurrentProcess(), out d, 0, false, 2)) continue;
      string nm = Nome(d); CloseHandle(d);
      if (nm != null && nm.EndsWith("\\" + alvo)) {
        IntPtr x; DuplicateHandle(proc, e.Handle, IntPtr.Zero, out x, 0, false, 1);
        res = 1;
      }
    }
    CloseHandle(proc); Marshal.FreeHGlobal(buf); return res;
  }
}
'@
  Add-Type -TypeDefinition $src
  $jogos = @(Get-CimInstance Win32_Process | Where-Object {
    $_.Name -match '^mb_warband_wse2(_x64)?\.exe$' } | Sort-Object CreationDate)
  if ($jogos.Count -eq 0) { Write-Output "ERRO`tnenhum jogo aberto"; exit 0 }
  foreach ($j in $jogos) { [void][CoopMutex]::Fechar([int]$j.ProcessId, "WSE2 Mutex") }
  $j = $jogos[0]
  Write-Output ("OK`t" + $j.ProcessId + "`t" + $j.ExecutablePath + "`t" + $j.CommandLine)
} catch {
  Write-Output ("ERRO`t" + ($_.Exception.Message -replace "[`r`n`t]", " "))
}
