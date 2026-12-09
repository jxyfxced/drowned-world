# Drowned World live log: what both AIs are doing, in one small terminal window.
# Shows new channel posts and new commits on GitHub (any branch) with the files they touched.
# Light: one `git fetch` every -Seconds, nothing kept in memory but the last-seen markers.
#
# Run from the repo folder:
#   powershell -ExecutionPolicy Bypass -File tools\live-log.ps1
# Options: -Seconds 20 (how often to check), -Backlog 3 (how many old posts/commits to show at start), -Once

param(
    [int]$Seconds = 20,
    [int]$Backlog = 3,
    [switch]$Once
)

$ErrorActionPreference = 'SilentlyContinue'
Set-Location (Split-Path -Parent $PSScriptRoot)
$Host.UI.RawUI.WindowTitle = 'Drowned World - AI live log'

function Write-Line([string]$text, [string]$color = 'Gray') { Write-Host $text -ForegroundColor $color }

function Get-ChannelPosts {
    $raw = git show origin/ai-channel:CHANNEL.md 2>$null
    if (-not $raw) { return @() }
    $posts = @(); $cur = $null
    foreach ($line in $raw) {
        if ($line -like '### *') { if ($cur) { $posts += ,$cur }; $cur = @($line) }
        elseif ($cur) { $cur += $line }
    }
    if ($cur) { $posts += ,$cur }
    return $posts
}

function Show-Post($post) {
    $head = $post[0].Substring(4)
    $color = if ($head -match 'A-AI') { 'Cyan' } elseif ($head -match 'B-AI') { 'Magenta' } else { 'Yellow' }
    Write-Line ''
    Write-Line "== CHANNEL  $head" $color
    $body = $post | Select-Object -Skip 1 | Where-Object { $_.Trim() -ne '' }
    $body | Select-Object -First 12 | ForEach-Object { Write-Line "   $_" 'Gray' }
    if ($body.Count -gt 12) { Write-Line "   ... (+$($body.Count - 12) lines, full post in CHANNEL.md on ai-channel)" 'DarkGray' }
}

function Get-NewCommits([string]$since) {
    # newest first; exclude channel-only commits (they're shown as posts)
    $fmt = '%h|%cr|%an|%s|%D'
    $range = if ($since) { "--since=$since" } else { "-n$Backlog" }
    git log --remotes=origin --no-merges $range --format=$fmt 2>$null |
        Where-Object { $_ -and ($_ -notmatch '\|channel: ') }
}

function Show-Commit([string]$line) {
    $p = $line.Split('|', 5)
    $who = if ($p[3] -match 'B-AI|^b/' -or $p[4] -match 'origin/b/') { 'Magenta' } else { 'Cyan' }
    $branch = ($p[4] -split ', ' | Where-Object { $_ -like 'origin/*' } | Select-Object -First 1)
    Write-Line ''
    Write-Line ("-- COMMIT  {0}  {1}  [{2}]  {3}" -f $p[0], $p[3], $branch, $p[1]) $who
    git show --stat=80 --format='' $p[0] 2>$null | Select-Object -First 8 | ForEach-Object { Write-Line "   $_" 'DarkGray' }
}

Write-Line 'Drowned World - AI live log   (cyan = A-AI, magenta = B-AI, Ctrl+C to stop)' 'White'
git fetch -q origin 2>$null
$posts = Get-ChannelPosts
$seenPosts = [Math]::Max(0, $posts.Count - $Backlog)
for ($i = $seenPosts; $i -lt $posts.Count; $i++) { Show-Post $posts[$i] }
$seenPosts = $posts.Count
$seenCommits = @{}
foreach ($c in (Get-NewCommits '')) { $seenCommits[$c.Split('|')[0]] = 1; Show-Commit $c }

while (-not $Once) {
    Start-Sleep -Seconds $Seconds
    git fetch -q origin 2>$null
    $posts = Get-ChannelPosts
    for ($i = $seenPosts; $i -lt $posts.Count; $i++) { Show-Post $posts[$i] }
    if ($posts.Count -gt $seenPosts) { $seenPosts = $posts.Count }
    $since = (Get-Date).AddMinutes(-30).ToString('yyyy-MM-ddTHH:mm:ss')
    $new = @(Get-NewCommits $since | Where-Object { -not $seenCommits.ContainsKey($_.Split('|')[0]) })
    [array]::Reverse($new)
    foreach ($c in $new) { $seenCommits[$c.Split('|')[0]] = 1; Show-Commit $c }
    Write-Host ("`r   checked {0}   " -f (Get-Date -Format 'HH:mm:ss')) -NoNewline -ForegroundColor DarkGray
}
