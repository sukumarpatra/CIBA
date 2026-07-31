# Downloads every image referenced by the CIBA research pages into a local
# "Research Paper\images" folder and rewrites the .htm files to point at the
# local copies, so the Research tab works offline and images always render.
#
# Originals are backed up to "Research Paper\_original_backup" before any edit.

$ErrorActionPreference = 'Continue'

$root   = Split-Path -Parent $MyInvocation.MyCommand.Path
$paper  = Join-Path $root 'Research Paper'
$imgDir = Join-Path $paper 'images'
$backup = Join-Path $paper '_original_backup'

if (-not (Test-Path $paper)) {
    Write-Host "Could not find a 'Research Paper' folder next to this script." -ForegroundColor Red
    Read-Host 'Press Enter to close'
    exit 1
}

New-Item -ItemType Directory -Force -Path $imgDir | Out-Null
New-Item -ItemType Directory -Force -Path $backup | Out-Null

try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}

# The pages reference two CIBA hosts and use http in places. Try each in turn.
$hostList = @('https://ciba.res.in', 'https://ciba.icar.gov.in', 'http://ciba.res.in')
$rx       = [regex]'(?i)(https?://[^"''\s>]+?\.(?:png|jpe?g|gif|webp))'

$files = Get-ChildItem -LiteralPath $paper -Filter *.htm
if ($files.Count -eq 0) {
    Write-Host "No .htm files found in 'Research Paper'." -ForegroundColor Red
    Read-Host 'Press Enter to close'
    exit 1
}

Write-Host ''
Write-Host 'Scanning pages for image links...' -ForegroundColor Cyan

$urls = @()
foreach ($f in $files) {
    $html = [IO.File]::ReadAllText($f.FullName)
    foreach ($m in $rx.Matches($html)) { $urls += $m.Groups[1].Value }
}
$urls = $urls | Sort-Object -Unique

Write-Host ("Found {0} unique images." -f $urls.Count) -ForegroundColor Cyan
Write-Host ''

$map  = @{}
$i    = 0
$ok   = 0
$miss = 0

foreach ($u in $urls) {
    $i++
    $path = $u -replace '^https?://[^/]+', ''
    $name = ($path.TrimStart('/') -replace '[\\/]', '_') -replace '[^A-Za-z0-9._-]', '_'
    $dest = Join-Path $imgDir $name

    if ((Test-Path $dest) -and ((Get-Item $dest).Length -gt 0)) {
        $map[$u] = "images/$name"; $ok++
        Write-Host ("  [{0}/{1}] have  {2}" -f $i, $urls.Count, $name) -ForegroundColor DarkGray
        continue
    }

    $done = $false
    foreach ($h in $hostList) {
        try {
            Invoke-WebRequest -Uri ($h + $path) -OutFile $dest -TimeoutSec 30 -UseBasicParsing
            if ((Test-Path $dest) -and ((Get-Item $dest).Length -gt 0)) { $done = $true; break }
        } catch { }
    }

    if ($done) {
        $map[$u] = "images/$name"; $ok++
        Write-Host ("  [{0}/{1}] saved {2}" -f $i, $urls.Count, $name) -ForegroundColor Green
    } else {
        $miss++
        if (Test-Path $dest) { Remove-Item -LiteralPath $dest -Force }
        Write-Host ("  [{0}/{1}] MISS  {2}" -f $i, $urls.Count, $name) -ForegroundColor DarkYellow
    }
}

Write-Host ''
Write-Host 'Rewriting pages to use the local copies...' -ForegroundColor Cyan

$utf8 = New-Object Text.UTF8Encoding($false)
foreach ($f in $files) {
    Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $backup $f.Name) -Force
    $html = [IO.File]::ReadAllText($f.FullName)
    foreach ($k in $map.Keys) { $html = $html.Replace($k, $map[$k]) }
    [IO.File]::WriteAllText($f.FullName, $html, $utf8)
    Write-Host ("  updated {0}" -f $f.Name) -ForegroundColor Green
}

Write-Host ''
Write-Host ("Done. {0} images saved locally, {1} unavailable." -f $ok, $miss) -ForegroundColor Cyan
Write-Host ("Originals backed up to: {0}" -f $backup) -ForegroundColor DarkGray
Write-Host 'Open the dashboard and click the Research tab to check.' -ForegroundColor Cyan
Write-Host ''
Read-Host 'Press Enter to close'
