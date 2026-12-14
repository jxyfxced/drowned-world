# Moves a test Studio window to the main (right) display and maximizes it. Was the left display (brother A, 2026-12-12:
# "bigger test window using full screen on left display screen"); changed 2026-12-13 (boss: "dont use left screen"): the left display is his brother's.
# Usage: powershell -NoProfile -File tools/show-test-window.ps1 -Title test-boats-xx
# Never use it on the real place window "100 Days in Sunny Bay".
param([Parameter(Mandatory = $true)][string]$Title, [string]$Process = "")

Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class Win {
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int hh, uint flags);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
}
"@

if ($Title -like '*Sunny Bay*') { Write-Error "Not the real place window."; exit 1 }
$names = if ($Process) { @($Process) } else { @("RobloxStudioBeta") }
$p = Get-Process $names -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -like "*$Title*" } | Select-Object -First 1
if (-not $p) { Write-Error "No Studio window titled *$Title*"; exit 1 }

$left = [System.Windows.Forms.Screen]::PrimaryScreen
$b = $left.WorkingArea
$h = $p.MainWindowHandle
[Win]::ShowWindow($h, 9) | Out-Null            # restore, so it can move between displays
[Win]::SetWindowPos($h, [IntPtr]::Zero, $b.X, $b.Y, $b.Width, $b.Height, 0x0040) | Out-Null
[Win]::ShowWindow($h, 3) | Out-Null            # maximize on that display
[Win]::SetForegroundWindow($h) | Out-Null
"Moved '$($p.MainWindowTitle)' to display at $($b.X),$($b.Y) ($($b.Width)x$($b.Height)), maximized"
