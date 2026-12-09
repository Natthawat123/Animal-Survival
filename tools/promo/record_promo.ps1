param([int]$TimeoutSec = 1500, [string]$PlaceName = "AnimalSurvival_PROMO.rbxlx", [string]$OutDir = "build\promo")
# อัดคลิปโปรโมต: เปิด Studio (build --promo) เต็มจอบนสุด -> บอทเล่นตาม tests/ASPromo.*.lua
# เห็น "[REC] BEGIN" ใน log = เริ่มอัดจอด้วย ffmpeg ddagrab · "[REC] END" = หยุด · [REC] ทุกบรรทัดเก็บไว้ที่ rec_log.txt (ใช้ตัดต่อ)
# ระหว่างอัด: อย่าขยับเมาส์/สลับหน้าต่าง (อัดทั้งจอ)
$ErrorActionPreference = "Continue"
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$out = Join-Path $root $OutDir
New-Item -ItemType Directory -Force $out | Out-Null
$raw = Join-Path $out "raw.mkv"
$recLog = Join-Path $out "rec_log.txt"
Remove-Item $raw, $recLog -ErrorAction SilentlyContinue
$exe = (Get-ChildItem "$env:LOCALAPPDATA\Roblox\Versions" -Recurse -Filter RobloxStudioBeta.exe | Sort-Object LastWriteTime -Descending | Select-Object -First 1).FullName
$place = Join-Path $root ("build\" + $PlaceName)
$ff = (Get-Command ffmpeg).Source

Add-Type @"
using System; using System.Runtime.InteropServices;
public class PR {
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint f);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint f, UIntPtr extra);
  public static IntPtr Biggest(uint[] pids) {
    IntPtr best = IntPtr.Zero; long bestArea = 0;
    EnumWindows((h, l) => {
      uint pid; GetWindowThreadProcessId(h, out pid);
      if (Array.IndexOf(pids, pid) >= 0 && IsWindowVisible(h)) {
        RECT r; GetWindowRect(h, out r);
        long a = (long)(r.R - r.L) * (r.B - r.T);
        if (a > bestArea) { bestArea = a; best = h; }
      }
      return true;
    }, IntPtr.Zero);
    return best;
  }
  public static void Front(IntPtr h, bool top) {
    ShowWindow(h, 3); // SW_MAXIMIZE
    keybd_event(0x12, 0, 0, UIntPtr.Zero); keybd_event(0x12, 0, 2, UIntPtr.Zero); // ALT ปลดล็อก foreground
    SetForegroundWindow(h);
    SetWindowPos(h, top ? new IntPtr(-1) : new IntPtr(-2), 0, 0, 0, 0, 0x0003); // TOPMOST / NOTOPMOST, NOMOVE|NOSIZE
  }
}
"@

$before = @(Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | ForEach-Object { $_.Id })
function NewPids() {
  [uint32[]]@(Get-CimInstance Win32_Process -Filter "Name='RobloxStudioBeta.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $before -notcontains $_.ProcessId -and $_.CommandLine -like "*$PlaceName*" } | ForEach-Object { [uint32]$_.ProcessId })
}
function StudioWin() { $p = NewPids; if ($p.Count -eq 0) { return [IntPtr]::Zero }; return [PR]::Biggest($p) }

$start = Get-Date
Start-Process $exe -ArgumentList "`"$place`""
$seen = @{}
$done = $false
$ffp = $null
$lastFront = Get-Date "2000-01-01"
while (-not $done -and ((Get-Date) - $start).TotalSeconds -lt $TimeoutSec) {
  Start-Sleep -Milliseconds 250
  # หน้าต่าง Studio: ขยายเต็มจอ + อยู่บนสุด (ทำซ้ำทุก 20 วิ เผื่อมีหน้าต่างอื่นเด้ง) — ตอนอัดอยู่ไม่ยุ่ง
  if (-not $ffp -and ((Get-Date) - $lastFront).TotalSeconds -gt 20) {
    $h = StudioWin
    if ($h -ne [IntPtr]::Zero) { [PR]::Front($h, $true); $lastFront = Get-Date }
  }
  $logs = Get-ChildItem "$env:LOCALAPPDATA\Roblox\logs" -Filter "*Studio*" | Where-Object { $_.CreationTime -gt $start }
  foreach ($log in $logs) {
    $lines = Get-Content $log.FullName -Encoding UTF8 -ErrorAction SilentlyContinue
    if (-not $lines) { continue }
    $from = [int]$seen[$log.Name]
    for ($i = $from; $i -lt $lines.Count; $i++) {
      $l = $lines[$i]
      if ($l -match "\[REC\] (.*)$") {
        $rec = $Matches[1]
        Add-Content -Path $recLog -Value $rec -Encoding UTF8
        "REC: $rec"
        if ($rec -match "^BEGIN" -and -not $ffp) {
          $h = StudioWin
          if ($h -ne [IntPtr]::Zero) { [PR]::Front($h, $true) }
          $psi = New-Object System.Diagnostics.ProcessStartInfo
          $psi.FileName = $ff
          $psi.Arguments = "-y -hide_banner -loglevel error -filter_complex `"ddagrab=output_idx=0:framerate=60:draw_mouse=0,hwdownload,format=bgra`" -c:v h264_nvenc -preset p4 -rc vbr -cq 16 -b:v 0 -pix_fmt yuv420p `"$raw`""
          $psi.UseShellExecute = $false
          $psi.RedirectStandardInput = $true
          $psi.CreateNoWindow = $true
          $ffp = [System.Diagnostics.Process]::Start($psi)
          Add-Content -Path $recLog -Value ("FFSTART " + (Get-Date).ToString("o")) -Encoding UTF8
          "ffmpeg recording -> $raw"
        }
        if ($rec -match "^END" -and $ffp) {
          Start-Sleep -Seconds 1
          $ffp.StandardInput.Write("q"); $ffp.StandardInput.Close()
          $ffp.WaitForExit(20000) | Out-Null
          "ffmpeg stopped"
        }
      }
      elseif ($l -match "\[TEST\]|\[AS\] PROMO") { $l.Substring([Math]::Min(60, $l.Length)) }
      elseif ($l -match "CreatorError|Stack Begin|Script '|attempt to|is not a valid member|nil value" -and $l -notmatch "HttpError|HttpTrace|Ribbon|StyleRule|ChatScript|CoreGuiChatConnections") { "ERR: " + $l.Substring([Math]::Min(60, $l.Length)) }
      if ($l -match "\[TEST\] DONE promo") { $done = $true }
    }
    $seen[$log.Name] = $lines.Count
  }
}
if ($ffp -and -not $ffp.HasExited) { try { $ffp.StandardInput.Write("q"); $ffp.StandardInput.Close() } catch {}; $ffp.WaitForExit(20000) | Out-Null }
$h = StudioWin
if ($h -ne [IntPtr]::Zero) { [PR]::Front($h, $false) }
Start-Sleep -Seconds 2
foreach ($testPid in (NewPids)) { Stop-Process -Id $testPid -Force -ErrorAction SilentlyContinue }
"finished in $([int]((Get-Date) - $start).TotalSeconds)s  done=$done"
