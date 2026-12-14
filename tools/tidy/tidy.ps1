# Keeps the boss's screens tidy without any AI: dashboard on the LEFT screen, Overmind on the RIGHT, closes known
# pop-ups and leftover test windows, and writes what else is open to tools/tidy/last.txt (unknown windows are only listed).
# Run once: powershell -NoProfile -File tools/tidy/tidy.ps1 ; every hour: add -Loop
param([switch]$Loop, [int]$Minutes = 60)
Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System;using System.Text;using System.Runtime.InteropServices;
public struct RECT{public int L,T,R,B;}
public static class TW{public delegate bool P(IntPtr h,IntPtr l);
[DllImport("user32.dll")]public static extern bool EnumWindows(P p,IntPtr l);
[DllImport("user32.dll")]public static extern int GetWindowText(IntPtr h,StringBuilder s,int n);
[DllImport("user32.dll")]public static extern bool IsWindowVisible(IntPtr h);
[DllImport("user32.dll")]public static extern bool GetWindowRect(IntPtr h,out RECT r);
[DllImport("user32.dll")]public static extern uint GetWindowThreadProcessId(IntPtr h,out uint p);
[DllImport("user32.dll")]public static extern bool ShowWindow(IntPtr h,int c);
[DllImport("user32.dll")]public static extern bool SetWindowPos(IntPtr h,IntPtr a,int x,int y,int w,int hh,uint f);
[DllImport("user32.dll")]public static extern IntPtr PostMessage(IntPtr h,uint m,IntPtr w,IntPtr l);}
"@
$EDGE = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
$OUT = Join-Path $PSScriptRoot 'last.txt'
$POPUPS = 'mighty'          # window titles (regex) that are always closed

function Get-Wins {
  $list = New-Object System.Collections.ArrayList
  [TW]::EnumWindows({ param($h, $l)
      if ([TW]::IsWindowVisible($h)) {
        $s = New-Object Text.StringBuilder 256; [TW]::GetWindowText($h, $s, 256) | Out-Null
        $r = New-Object RECT; [TW]::GetWindowRect($h, [ref]$r) | Out-Null
        $p = 0; [TW]::GetWindowThreadProcessId($h, [ref]$p) | Out-Null
        if (($r.R - $r.L) -gt 50) { [void]$list.Add([pscustomobject]@{H = $h; Title = $s.ToString(); Pid = [int]$p; X = $r.L }) }
      }; $true }, [IntPtr]::Zero) | Out-Null
  $list
}
function Find-App($urlPart) {
  Get-CimInstance Win32_Process -Filter "Name='msedge.exe'" | Where-Object { $_.CommandLine -like "*--app=*$urlPart*" -and $_.CommandLine -notlike '*--type=*' } | Select-Object -First 1
}
function Place($proc, [bool]$left) {
  $w = Get-Wins | Where-Object { $_.Pid -eq $proc.ProcessId -and $_.Title } | Select-Object -First 1
  if (-not $w) { return 'no window' }
  $scr = [System.Windows.Forms.Screen]::AllScreens | Where-Object { $_.Primary -ne $left } | Select-Object -First 1
  if (-not $scr) { $scr = [System.Windows.Forms.Screen]::PrimaryScreen }
  $b = $scr.WorkingArea
  [TW]::ShowWindow($w.H, 9) | Out-Null
  [TW]::SetWindowPos($w.H, [IntPtr]::Zero, $b.X, $b.Y, $b.Width, $b.Height, 0x0040) | Out-Null
  [TW]::ShowWindow($w.H, 3) | Out-Null
  if ($left) { 'LEFT' } else { 'RIGHT' }
}
function Tidy {
  $log = @("tidy $(Get-Date -Format 'yyyy-MM-dd HH:mm')")
  # 1. dashboard (left) and Overmind (right): reopen if missing
  $d = Find-App '127.0.0.1:8765'
  if (-not $d) { Start-Process $EDGE -ArgumentList '--app=http://127.0.0.1:8765', '--new-window'; Start-Sleep 6; $d = Find-App '127.0.0.1:8765'; $log += 'reopened dashboard' }
  $o = Find-App 'localhost:8766'
  if (-not $o) { Start-Process $EDGE -ArgumentList '--user-data-dir=C:\Users\glory\AppData\Local\BloopEdge', '--app=http://localhost:8766/', '--use-fake-ui-for-media-stream', '--autoplay-policy=no-user-gesture-required', '--remote-debugging-port=9333', '--no-first-run'; Start-Sleep 6; $o = Find-App 'localhost:8766'; $log += 'reopened Overmind' }
  if ($d) { $log += "dashboard -> $(Place $d $true)" }
  if ($o) { $log += "Overmind -> $(Place $o $false)" }
  # 2. close pop-ups and leftovers that are ours
  foreach ($w in Get-Wins) {
    # a titleless full-size window inside the dashboard/Overmind browser is a pop-up (MightyText showed up this way)
    $ours = @($d.ProcessId, $o.ProcessId) -contains $w.Pid
    if ($ours -and -not $w.Title) { [TW]::PostMessage($w.H, 0x10, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null; $log += 'closed untitled pop-up over dashboard/Overmind'; continue }
    if ($w.Title -match $POPUPS) { [TW]::PostMessage($w.H, 0x10, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null; $log += "closed pop-up: $($w.Title)" }
  }
  Get-CimInstance Win32_Process -Filter "Name='msedge.exe'" | Where-Object { $_.CommandLine -like '*--headless*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
  Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -like '*test-*' } | ForEach-Object { $_.CloseMainWindow() | Out-Null; $log += "closed test Studio: $($_.MainWindowTitle)" }
  # 3. list everything else (never closed automatically)
  $log += 'open windows:'
  foreach ($w in Get-Wins | Where-Object { $_.Title }) { $n = (Get-Process -Id $w.Pid -ErrorAction SilentlyContinue).ProcessName; $log += "  $n | $($w.Title)" }
  $log | Set-Content -Encoding utf8 $OUT
  $log -join "`n"
}
do { Tidy; if ($Loop) { Start-Sleep -Seconds ($Minutes * 60) } } while ($Loop)
