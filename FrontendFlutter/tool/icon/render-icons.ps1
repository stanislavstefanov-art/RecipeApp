# Renders the launcher-icon PNGs from the SVG sources in assets/icon/src (the SVGs are the source of truth).
#
#   pwsh FrontendFlutter/tool/icon/render-icons.ps1
#   dart run flutter_launcher_icons        # from FrontendFlutter/, turns the PNGs into the Android resources
#   python FrontendFlutter/tool/icon/verify_icons.py
#
# Needs Chrome, Chromium or Edge (any Chromium that supports --headless=new --screenshot). Not part of the app build:
# the generated PNGs are committed, so you only run this after changing an SVG.
[CmdletBinding()]
param(
    [string]$Browser
)

$ErrorActionPreference = 'Stop'
$iconDir = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'assets\icon'
$srcDir = Join-Path $iconDir 'src'

if (-not $Browser) {
    $candidates = @(
        "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
        "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
        "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
        "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"
    )
    $Browser = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
}
if (-not $Browser -or -not (Test-Path $Browser)) { throw 'No Chromium-based browser found; pass -Browser <path>.' }

# svg -> png, and whether the PNG keeps a transparent background (the adaptive foreground and the themed layer do).
$jobs = @(
    @{ Svg = 'icon.svg';       Png = 'icon.png';            Transparent = $false },
    @{ Svg = 'background.svg'; Png = 'icon_background.png'; Transparent = $false },
    @{ Svg = 'foreground.svg'; Png = 'icon_foreground.png'; Transparent = $true },
    @{ Svg = 'monochrome.svg'; Png = 'icon_monochrome.png'; Transparent = $true }
)

$work = Join-Path ([System.IO.Path]::GetTempPath()) "recipes-icons-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
New-Item -ItemType Directory -Force $work | Out-Null
try {
    foreach ($job in $jobs) {
        $svgUri = 'file:///' + ((Join-Path $srcDir $job.Svg) -replace '\\', '/')
        $page = Join-Path $work ($job.Svg + '.html')
        Set-Content -Path $page -Encoding utf8 -Value "<!doctype html><html><body style=`"margin:0;background:transparent`"><img src=`"$svgUri`" width=`"1024`" height=`"1024`" style=`"display:block`"></body></html>"
        $out = Join-Path $iconDir $job.Png
        if (Test-Path $out) { Remove-Item -LiteralPath $out -Force }

        # The launcher process can exit before the browser has finished writing the PNG, so wait for the file to
        # appear and stop growing instead of trusting the exit. Retry a few times if it never shows up.
        for ($attempt = 1; $attempt -le 4 -and -not (Test-Path $out); $attempt++) {
            $args2 = @('--headless=new', '--disable-gpu', '--hide-scrollbars', '--force-device-scale-factor=1',
                "--user-data-dir=$(Join-Path $work 'profile')", '--window-size=1024,1024', "--screenshot=$out")
            if ($job.Transparent) { $args2 += '--default-background-color=00000000' }
            $args2 += ('file:///' + ($page -replace '\\', '/'))
            $p = Start-Process -FilePath $Browser -ArgumentList $args2 -PassThru -NoNewWindow
            if (-not $p.WaitForExit(60000)) { Stop-Process -Id $p.Id -Force }

            $previous = -1
            for ($i = 0; $i -lt 40; $i++) {
                if (Test-Path $out) {
                    $size = (Get-Item $out).Length
                    if ($size -gt 0 -and $size -eq $previous) { break }
                    $previous = $size
                }
                Start-Sleep -Milliseconds 500
            }
        }
        if (-not (Test-Path $out)) { throw "Could not render $($job.Svg)" }
        Write-Host ("{0,-22} -> {1} ({2:N0} KB)" -f $job.Svg, $job.Png, ((Get-Item $out).Length / 1KB))
    }
}
finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
