# Lists the Roblox games most people are playing right now (public charts, no sign-in).
#   powershell -ExecutionPolicy Bypass -File tools\top-games.ps1            (top 15 by players now)
# Start one in the Roblox app:  Start-Process "roblox://experiences/start?placeId=<placeId>"
param([int]$Top = 15)
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$url = "https://apis.roblox.com/explore-api/v1/get-sorts?sessionId=$([guid]::NewGuid())&device=computer&country=all"
$d = Invoke-RestMethod -Uri $url -TimeoutSec 20
$seen = @{}
$games = foreach ($s in $d.sorts) {
    foreach ($g in @($s.games)) {
        if ($g.rootPlaceId -and -not $seen.ContainsKey($g.rootPlaceId)) {
            $seen[$g.rootPlaceId] = 1
            [pscustomobject]@{ Players = [int]$g.playerCount; Game = $g.name; PlaceId = $g.rootPlaceId; Chart = $s.sortDisplayName }
        }
    }
}
$games | Sort-Object Players -Descending | Select-Object -First $Top | Format-Table -AutoSize
