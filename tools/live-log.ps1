# Drowned World live log: both AIs in one small terminal window, each line labeled.
#  [A-AI] / [B-AI] live   = what THIS PC's AI is doing right now (what it says, commands, code it writes,
#                            Studio tests), about 1 s after it happens, read from its Claude session files.
#  [A-AI] / [B-AI] post   = channel messages; [..] commit = code pushed to GitHub (both AIs, any branch).
# The other PC's AI shows live in that brother's window (share it on Discord).
# Light: reads only the new bytes of one session file each second; one `git fetch` every 20 s.
#
# Same on both PCs: double-click tools\live-log.cmd, or in the drowned-world folder run
#   powershell -ExecutionPolicy Bypass -File tools\live-log.ps1
# It finds out by itself whether this PC runs A-AI or B-AI (from the AI's own run prompt); -Me A / -Me B forces it.
# Options: -Backlog 3 (old posts/commits shown at start), -NoLive (GitHub only), -Once (print once and quit)

param(
    [ValidateSet('', 'A', 'B')][string]$Me = '',
    [int]$Backlog = 3,
    [switch]$NoLive,
    [switch]$Once
)

$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
Set-Location (Split-Path -Parent $PSScriptRoot)

# Which AI runs on this PC? Its run prompt says: sign as "A-AI" / "B-AI".
if (-not $Me) {
    $probe = Get-ChildItem (Join-Path $env:USERPROFILE '.claude\projects') -Directory | Where-Object { $_.Name -match 'drowned' } |
        ForEach-Object { Get-ChildItem $_.FullName -Filter *.jsonl } | Sort-Object LastWriteTime -Descending | Select-Object -First 40
    foreach ($f in $probe) {
        # only the AI's own runs (they start with the scheduled-task prompt), never a brother's chat
        $head = Get-Content $f.FullName -TotalCount 15 -Encoding UTF8 | Out-String
        if ($head -match '<scheduled-task' -and $head -match 'sign as \\?"([AB])-AI') { $Me = $Matches[1]; break }
    }
    if (-not $Me) { $Me = 'A' }
}
$Host.UI.RawUI.WindowTitle = "Drowned World - AI live log ($Me-AI PC)"
$MyTag = "$Me-AI"
$Color = @{ 'A-AI' = 'Cyan'; 'B-AI' = 'Magenta' }
$MyColor = $Color[$MyTag]

function Out-Line([string]$text, [string]$color = 'Gray') { Write-Host $text -ForegroundColor $color }
function Out-Block($lines, [int]$max, [string]$prefix, [string]$color) {
    if (-not $lines) { return }
    $arr = @(([string]$lines) -split "`r?`n")
    $arr | Select-Object -First $max | ForEach-Object { Out-Line "$prefix$_" $color }
    if ($arr.Count -gt $max) { Out-Line "$prefix... (+$($arr.Count - $max) lines)" 'DarkGray' }
}
function Short([string]$s, [int]$n) { if (-not $s) { return '' }; $s = $s.Trim(); if ($s.Length -gt $n) { $s.Substring(0, $n) + '...' } else { $s } }

# ---------- GitHub side: channel posts + commits (both AIs) ----------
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
    $who = if ($head -match 'A-AI') { 'A-AI' } elseif ($head -match 'B-AI') { 'B-AI' } else { 'brother' }
    $c = if ($Color[$who]) { $Color[$who] } else { 'Yellow' }
    Out-Line ''
    Out-Line "[$who] post  $head" $c
    $body = @($post | Select-Object -Skip 1 | Where-Object { $_.Trim() -ne '' })
    $done = $body | Where-Object { $_ -match 'Done \(simple words\):' } | Select-Object -First 1
    if ($done) {
        $text = ($done -replace '.*Done \(simple words\):\**\s*', '').Trim()
        Out-Line '   ==================================================================' 'Green'
        Out-Line "   FINISHED ($who): $text" 'Green'
        Out-Line '   ==================================================================' 'Green'
        [Console]::Beep(880, 200)
    }
    Out-Block ($body -join "`n") 12 '   ' 'Gray'
}
function Get-Commits([string]$since) {
    $range = if ($since) { "--since=$since" } else { "-n$Backlog" }
    git log --remotes=origin --no-merges $range --format='%h|%cr|%s|%D' 2>$null |
        Where-Object { $_ -and ($_ -notmatch '\|channel: ') }
}
function Show-Commit([string]$line) {
    $p = $line.Split('|', 4)
    $branch = ($p[3] -split ', ' | Where-Object { $_ -like 'origin/*' } | Select-Object -First 1)
    if (-not $branch) { $branch = "$(git branch -r --contains $p[0] 2>$null | Select-Object -First 1)".Trim() }
    $who = if ($branch -match 'origin/b/') { 'B-AI' } elseif ($branch -match 'origin/a/') { 'A-AI' } else { 'dev' }
    $c = if ($Color[$who]) { $Color[$who] } else { 'Yellow' }
    Out-Line ''
    Out-Line "[$who] commit  $($p[0])  $($p[2])  [$branch]  $($p[1])" $c
    git show --stat=80 --format='' $p[0] 2>$null | Select-Object -First 8 | ForEach-Object { Out-Line "   $_" 'DarkGray' }
}

# ---------- Live side: this PC's AI, from its Claude session files ----------
$ProjRoot = Join-Path $env:USERPROFILE '.claude\projects'
$ProjDirs = @(Get-ChildItem $ProjRoot -Directory | Where-Object { $_.Name -match 'drowned' })
function Find-RunFile {
    # newest session of the AI work loop (scheduled runs and runs it started), never the brother's own chat
    $files = $ProjDirs | ForEach-Object { Get-ChildItem $_.FullName -Filter *.jsonl } |
        Sort-Object LastWriteTime -Descending | Select-Object -First 8
    foreach ($f in $files) {
        $head = Get-Content $f.FullName -TotalCount 15 -Encoding UTF8 | Out-String
        if ($head -match '<scheduled-task|work run|You are brother') { return $f }
    }
    return $null
}
function Show-Event($d) {
    $t = Get-Date -Format 'HH:mm:ss'
    $L = "[$MyTag] live $t "
    if ($d.type -eq 'assistant') {
        foreach ($c in @($d.message.content)) {
            if ($c.type -eq 'text' -and "$($c.text)".Trim()) {
                Out-Line "$L says:" $MyColor; Out-Block (Short $c.text 700) 8 '   ' 'White'
            } elseif ($c.type -eq 'tool_use') {
                $i = $c.input
                switch -Regex ($c.name) {
                    '^(Bash|PowerShell)$' { Out-Line "$L runs:" $MyColor; Out-Block $i.command 6 '   $ ' 'Yellow' }
                    '^Edit$'  { Out-Line "$L edits $($i.file_path)" $MyColor
                                Out-Block $i.old_string 4 '   - ' 'Red'; Out-Block $i.new_string 14 '   + ' 'Green' }
                    '^Write$' { Out-Line "$L writes $($i.file_path)" $MyColor; Out-Block $i.content 14 '   + ' 'Green' }
                    '^(Read|Grep|Glob)$' { Out-Line "$L reads $($i.file_path)$($i.pattern)" 'DarkGray' }
                    'execute_luau$' { Out-Line "$L Studio ($($i.datamodel_type)) runs Luau:" $MyColor; Out-Block $i.code 10 '   ' 'DarkYellow' }
                    'start_stop_play$' { Out-Line "$L Studio play: $($i.mode)" $MyColor }
                    'screen_capture$' { Out-Line "$L Studio screenshot" 'DarkGray' }
                    'update_plan|wrap_up' { }
                    default { $n = ($c.name -split '__')[-1]; Out-Line "$L $n  $(Short ($i | ConvertTo-Json -Compress -Depth 3) 140)" 'DarkGray' }
                }
            }
        }
    } elseif ($d.type -eq 'user') {
        foreach ($c in @($d.message.content)) {
            if ($c.type -eq 'tool_result' -and $c.is_error) {
                $txt = if ($c.content -is [string]) { $c.content } else { (@($c.content) | ForEach-Object { $_.text }) -join ' ' }
                Out-Line "$L error: $(Short $txt 200)" 'Red'
            }
        }
    }
}
$script:runFile = $null; $script:pos = 0; $script:nextFind = [DateTime]::MinValue
function Poll-Live([bool]$startup) {
    if ((Get-Date) -ge $script:nextFind) {
        $script:nextFind = (Get-Date).AddSeconds(10)
        $f = Find-RunFile
        if ($f -and ($f.FullName -ne $script:runFile)) {
            $script:runFile = $f.FullName
            Out-Line ''
            Out-Line "[$MyTag] live  ---- following AI run started $($f.CreationTime.ToString('HH:mm')) ----" $MyColor
            # a new run: show it from the start; at startup: only its last part
            $script:pos = if ($startup) { [Math]::Max(0, $f.Length - 40KB) } else { 0 }
        }
    }
    if (-not $script:runFile) { return }
    $fs = $null
    try {
        $fs = [IO.File]::Open($script:runFile, 'Open', 'Read', 'ReadWrite,Delete')
        if ($fs.Length -le $script:pos) { return }
        [void]$fs.Seek($script:pos, 'Begin')
        $buf = New-Object byte[] ([Math]::Min($fs.Length - $script:pos, 8MB))
        $read = $fs.Read($buf, 0, $buf.Length)
        $lastNl = [Array]::LastIndexOf($buf, [byte]10, $read - 1)
        if ($lastNl -lt 0) { return }
        $text = [Text.Encoding]::UTF8.GetString($buf, 0, $lastNl + 1)
        $script:pos += $lastNl + 1
        foreach ($line in ($text -split "`n")) {
            if (-not $line.StartsWith('{')) { continue }
            try { Show-Event ($line | ConvertFrom-Json) } catch { }
        }
    } finally { if ($fs) { $fs.Close() } }
}

# ---------- main ----------
Out-Line "Drowned World - AI live log on the $MyTag PC   (cyan = A-AI, magenta = B-AI, Ctrl+C to stop)" 'White'
git fetch -q origin 2>$null
$posts = @(Get-ChannelPosts)
for ($i = [Math]::Max(0, $posts.Count - $Backlog); $i -lt $posts.Count; $i++) { Show-Post $posts[$i] }
$seenPosts = $posts.Count
$seenCommits = @{}
$old = @(Get-Commits ''); [array]::Reverse($old)
foreach ($c in $old) { $seenCommits[$c.Split('|')[0]] = 1; Show-Commit $c }
if (-not $NoLive) { Poll-Live $true }

$nextFetch = (Get-Date).AddSeconds(20)
while (-not $Once) {
    Start-Sleep -Milliseconds 1000
    if (-not $NoLive) { Poll-Live $false }
    if ((Get-Date) -lt $nextFetch) { continue }
    $nextFetch = (Get-Date).AddSeconds(20)
    git fetch -q origin 2>$null
    $posts = @(Get-ChannelPosts)
    for ($i = $seenPosts; $i -lt $posts.Count; $i++) { Show-Post $posts[$i] }
    if ($posts.Count -gt $seenPosts) { $seenPosts = $posts.Count }
    $new = @(Get-Commits (Get-Date).AddMinutes(-60).ToString('yyyy-MM-ddTHH:mm:ss') | Where-Object { -not $seenCommits.ContainsKey($_.Split('|')[0]) })
    [array]::Reverse($new)
    foreach ($c in $new) { $seenCommits[$c.Split('|')[0]] = 1; Show-Commit $c }
}
