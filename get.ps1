#Requires -Version 5.1
<#
.SYNOPSIS
    One-line bootstrap for X Utility on Windows.

.EXAMPLE
    irm https://raw.githubusercontent.com/vedaprakashkamaraj/xulity/main/get.ps1 | iex

.NOTES
    Override XUTIL_REPO / XUTIL_BRANCH to install a fork or a different branch.
    This only downloads the source archive; install.ps1 handles requirements,
    shortcuts, PATH and uninstall.
#>
$ErrorActionPreference = 'Stop'
$Repo   = if ($env:XUTIL_REPO)   { $env:XUTIL_REPO }   else { 'vedaprakashkamaraj/xulity' }
$Branch = if ($env:XUTIL_BRANCH) { $env:XUTIL_BRANCH } else { 'main' }

if ($Repo -notmatch '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$') {
    throw "Invalid XUTIL_REPO value '$Repo'. Expected OWNER/REPO."
}
if ($Branch -notmatch '^[A-Za-z0-9_./-]+$') {
    throw "Invalid XUTIL_BRANCH value '$Branch'."
}

$tmp = Join-Path $env:TEMP ("xutil_" + [guid]::NewGuid().ToString('N'))
try {
    Write-Host 'X Utility - download' -ForegroundColor Cyan
    New-Item -ItemType Directory -Path $tmp | Out-Null
    $zip = Join-Path $tmp 'xutil.zip'
    $url = "https://codeload.github.com/$Repo/zip/refs/heads/$Branch"
    Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing
    Expand-Archive -Path $zip -DestinationPath $tmp

    $root = Get-ChildItem -Path $tmp -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'install.ps1') } | Select-Object -First 1
    if (-not $root) { throw 'The downloaded archive does not contain install.ps1.' }

    Write-Host 'X Utility - install' -ForegroundColor Cyan
    $shell = (Get-Process -Id $PID).Path
    & $shell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root.FullName 'install.ps1') -Run
    if ($LASTEXITCODE -ne 0) { throw "Installation failed with exit code $LASTEXITCODE." }
} catch {
    Write-Host "error: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
} finally {
    Remove-Item -Path $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
