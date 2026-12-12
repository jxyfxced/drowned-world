# Build the test copy from this worktree and open it in Studio; returns when the window is up.
# Usage (from the worktree): powershell -NoProfile -File tools/test-place.ps1 [-Close]
# The test copy has a SpawnLocation at the lobby and skips the intro movie (Workspace attribute TestSkipIntro).
param([switch]$Close)
$root = Split-Path -Parent $PSScriptRoot
$out = Join-Path $root 'test-cut.rbxlx'
Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -like '*test-cut.rbxlx*' } | Stop-Process -Force
if ($Close) { return }
Start-Sleep 2
rojo build (Join-Path $PSScriptRoot 'test.project.json') -o $out
if ($LASTEXITCODE -ne 0) { exit 1 }
Start-Process $out
for ($i = 0; $i -lt 90; $i++) {
  if (Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -like '*test-cut.rbxlx*' }) { break }
  Start-Sleep 1
}
Start-Sleep 12
& (Join-Path $PSScriptRoot 'show-test-window.ps1') -Title 'test-cut.rbxlx' # full screen on the left display
'ready'
