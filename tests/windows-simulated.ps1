# Simulated Windows install/uninstall check for install.ps1.
# Runs in a PowerShell container on Linux; WScript.Shell and Python are stubbed.
# This is NOT a native Windows install test - it checks script logic, paths,
# copied payload, shortcuts bookkeeping, manifest and rollback-friendly flow.
$ErrorActionPreference = 'Stop'

class FakeShortcut {
    [string]$TargetPath
    [string]$Arguments
    [string]$WorkingDirectory
    [string]$IconLocation
    [string]$Description
    [void] Save() {}
}
class FakeShell {
    [FakeShortcut] CreateShortcut([string]$path) { return [FakeShortcut]::new() }
}
function Join-Path {
    param([string]$Path, [string]$ChildPath)
    if ([string]::IsNullOrWhiteSpace($Path)) { return $ChildPath }
    return [System.IO.Path]::Combine($Path, $ChildPath)
}
function New-Object {
    param([string]$ComObject)
    if ($ComObject -eq 'WScript.Shell') { return [FakeShell]::new() }
    throw "Unexpected New-Object: $ComObject"
}

$repo = if ($args.Count -gt 0) { $args[0] } else { '/work' }
$script = Join-Path $repo 'install.ps1'
$base = Join-Path ([System.IO.Path]::GetTempPath()) 'xutil-win-sim'
Remove-Item -LiteralPath $base -Recurse -Force -ErrorAction SilentlyContinue
$bin = Join-Path $base 'bin'
New-Item -ItemType Directory -Path $bin -Force | Out-Null

# Minimal stand-in for python: satisfies requirement probes and --check.
$fakePython = Join-Path $bin 'python'
Set-Content -LiteralPath $fakePython -Value @(
    '#!/bin/sh',
    'if [ "$1" = "-c" ]; then',
    '  case "$2" in',
    '    *tkinter*) exit 0 ;;',
    '    *executable*) echo "$0"; exit 0 ;;',
    '    *version_info*) echo 3.12.10; exit 0 ;;',
    '  esac',
    'fi',
    'exit 0'
)
chmod +x $fakePython

$env:PATH = $bin + ':' + $env:PATH
$env:OS = 'Windows_NT'
$env:LOCALAPPDATA = Join-Path $base 'AppData/Local'
$env:APPDATA = Join-Path $base 'AppData/Roaming'
$env:USERPROFILE = $base
$env:TEMP = Join-Path $base 'temp'
$env:WINDIR = Join-Path $base 'Windows'
New-Item -ItemType Directory -Path $env:TEMP -Force | Out-Null
New-Item -ItemType Directory -Path $env:LOCALAPPDATA -Force | Out-Null

& $script
if ($LASTEXITCODE -ne 0) { throw "install exited $LASTEXITCODE" }
$app = Join-Path $env:LOCALAPPDATA 'xutil'
foreach ($f in @('xutil.py', 'xutil_icons.py', 'xutil_omarchy_icons.py', 'install.ps1', 'xutil.cmd', 'uninstall.cmd', '.xutil-install.json')) {
    if (-not (Test-Path -LiteralPath (Join-Path $app $f))) { throw "missing installed file: $f" }
}
if (-not (Test-Path -LiteralPath (Join-Path $app 'tabs/tabs.toml'))) { throw 'tabs were not copied' }
if (-not (Test-Path -LiteralPath (Join-Path $app 'assets/xutil.ico'))) { throw 'assets were not copied' }
$manifest = Get-Content -LiteralPath (Join-Path $app '.xutil-install.json') -Raw | ConvertFrom-Json
if ($manifest.version -ne (Get-Content -LiteralPath (Join-Path $repo 'VERSION') -TotalCount 1).Trim()) { throw "manifest version mismatch" }
if (@($manifest.shortcuts).Count -ne 3) { throw 'expected three shortcuts in the manifest' }
Write-Host 'PASS simulated Windows install: payload, launchers, manifest, shortcuts'

& $script -Uninstall
if ($LASTEXITCODE -ne 0) { throw "uninstall exited $LASTEXITCODE" }
if (Test-Path -LiteralPath $app) { throw 'app directory survived uninstall' }
Write-Host 'PASS simulated Windows uninstall removed the app directory'
