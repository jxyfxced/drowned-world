# Build the test copy from this worktree and open it in Studio; returns when the window is up.
# Usage (from the worktree): powershell -NoProfile -File tools/test-place.ps1 [-Close]
# The test copy has a SpawnLocation at the lobby and skips the intro movie (Workspace attribute TestSkipIntro).
param([switch]$Close)
$root = Split-Path -Parent $PSScriptRoot
$out = Join-Path $root 'test-cut.rbxlx'
# close only THIS worktree's test window (full path in the title), never another builder's test-cut window
Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -like "*$out*" } | ForEach-Object { if (-not $_.CloseMainWindow()) { Stop-Process -Id $_.Id -Force } }
if ($Close) { return }
Start-Sleep 2
rojo build (Join-Path $PSScriptRoot 'test.project.json') -o $out
if ($LASTEXITCODE -ne 0) { exit 1 }
# .rbxlx double-click fails on this PC ("Application not found"): open it with Studio's own exe
$studio = Get-ChildItem "$env:LOCALAPPDATA\Roblox\Versions" -Filter RobloxStudioBeta.exe -Recurse -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if ($studio) { Start-Process $studio.FullName -ArgumentList "`"$out`"" } else { Start-Process $out }
for ($i = 0; $i -lt 90; $i++) {
  if (Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -like "*$out*" }) { break }
  Start-Sleep 1
}
Start-Sleep 12
& (Join-Path $PSScriptRoot 'show-test-window.ps1') -Title $out # full screen on the right (main) display
'ready'
