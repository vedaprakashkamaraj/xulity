#Requires -Version 5.1
<#
.SYNOPSIS
    Installs X Utility for the current user. No administrator rights are needed.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\install.ps1
    powershell -ExecutionPolicy Bypass -File .\install.ps1 -Run
    powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall
#>
[CmdletBinding()]
param(
    [switch]$Run,
    [switch]$Uninstall
)

$ErrorActionPreference = 'Stop'
# Native tools can write warnings to stderr; treat only explicit failures as errors.
if (Get-Variable -Name PSNativeCommandUseErrorActionPreference -ErrorAction SilentlyContinue) {
    $PSNativeCommandUseErrorActionPreference = $false
}
$here = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$script:app = $null
$script:menu = $null
$script:desk = $null
$script:uninstallLink = $null
$script:manifestPath = $null
$script:TmpDir = $null
$script:StageDir = $null

function Say([string]$message, [string]$colour = 'Gray') { Write-Host $message -ForegroundColor $colour }
function Step([int]$number, [int]$total, [string]$message) { Say ("[{0}/{1}] {2}" -f $number, $total, $message) 'Cyan' }
function Good([string]$message) { Say ("OK   " + $message) 'Green' }
function Warn([string]$message) { Say ("WARN " + $message) 'Yellow' }
function Bad([string]$message) { Say ("error: " + $message) 'Red' }

function Assert-Windows {
    if ($env:OS -ne 'Windows_NT') { throw 'This installer runs on Windows only.' }
    if ([version]$PSVersionTable.PSVersion -lt [version]'5.1') { throw 'PowerShell 5.1 or newer is required.' }
}

function Set-Paths {
    $programs = [Environment]::GetFolderPath('Programs')
    if (-not $programs) { $programs = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs' }
    $desktop = [Environment]::GetFolderPath('Desktop')
    if (-not $desktop) { $desktop = Join-Path $env:USERPROFILE 'Desktop' }
    $script:app = Join-Path $env:LOCALAPPDATA 'xutil'
    $script:menu = Join-Path $programs 'xutil.lnk'
    $script:desk = Join-Path $desktop 'xutil.lnk'
    $script:uninstallLink = Join-Path $programs 'Uninstall X Utility.lnk'
    $script:manifestPath = Join-Path $script:app '.xutil-install.json'
}

function Read-Manifest {
    if (-not (Test-Path -LiteralPath $manifestPath)) { return $null }
    try { return (Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json) }
    catch { Warn 'The install record is unreadable; using standard paths for removal.'; return $null }
}

function Remove-FromUserPath {
    param([string]$directory)
    $current = [Environment]::GetEnvironmentVariable('Path', 'User')
    if (-not $current) { return }
    $kept = @($current -split ';' | Where-Object { $_.TrimEnd('\') -ne $directory.TrimEnd('\') })
    $updated = ($kept | Where-Object { $_ }) -join ';'
    if ($updated -ne $current) {
        [Environment]::SetEnvironmentVariable('Path', $updated, 'User')
        $env:Path = $updated + ';' + $env:Path
    }
}

function Uninstall-Xutil {
    Say 'X Utility - uninstall' 'Cyan'
    $manifest = Read-Manifest
    $targets = @($app, $menu, $desk, $uninstallLink)
    if ($manifest -and $manifest.shortcuts) { $targets += @($manifest.shortcuts) }
    foreach ($target in ($targets | Select-Object -Unique)) {
        if (-not $target) { continue }
        if (Test-Path -LiteralPath $target) {
            Remove-Item -LiteralPath $target -Recurse -Force -ErrorAction SilentlyContinue
            Good ("removed " + $target)
        }
    }
    if ($manifest -and $manifest.pathAdded) { Remove-FromUserPath $app; Good 'removed the user PATH entry' }
    Good 'X Utility was uninstalled.'
}

function Test-Python {
    param([string]$exe, [string[]]$prefix)
    try {
        & $exe @prefix -c "import sys, tkinter; sys.exit(0 if sys.version_info >= (3, 11) else 1)" 2>$null | Out-Null
        return ($LASTEXITCODE -eq 0)
    } catch { return $false }
}

function Find-Python {
    foreach ($candidate in @(@{ Exe = 'py'; Prefix = @('-3') }, @{ Exe = 'python'; Prefix = @() }, @{ Exe = 'python3'; Prefix = @() })) {
        if (-not (Get-Command $candidate.Exe -ErrorAction SilentlyContinue)) { continue }
        if (Test-Python -exe $candidate.Exe -prefix $candidate.Prefix) { return $candidate }
    }
    return $null
}

function Install-Python {
    Step 2 5 'Python 3.11+ with tkinter was not found; installing Python 3.12...'
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        winget install --id Python.Python.3.12 --scope User --source winget -e --accept-package-agreements --accept-source-agreements --silent 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0) { Warn 'winget could not install Python; trying the official installer.' }
        $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
        $found = Find-Python
        if ($found) { return $found }
    }

    # Fallback for machines without winget. The installer is authenticated before it is run.
    $version = '3.12.10'
    $arch = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } elseif ([Environment]::Is64BitOperatingSystem) { 'amd64' } else { 'win32' }
    $installer = Join-Path $env:TEMP "python-$version-$arch.exe"
    $url = "https://www.python.org/ftp/python/$version/python-$version-$arch.exe"
    Invoke-WebRequest -Uri $url -OutFile $installer -UseBasicParsing
    $signature = Get-AuthenticodeSignature -FilePath $installer
    if ($signature.Status -ne 'Valid') { throw "The Python download is not signed by a trusted publisher ($($signature.Status))." }
    $process = Start-Process -FilePath $installer -ArgumentList '/quiet InstallAllUsers=0 Include_tcltk=1 PrependPath=0' -Wait -PassThru
    Remove-Item -LiteralPath $installer -Force -ErrorAction SilentlyContinue
    if ($process.ExitCode -ne 0) { throw "Python install failed with exit code $($process.ExitCode)." }
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
    $found = Find-Python
    if (-not $found) { throw 'Python 3.11+ with tkinter is still unavailable. Reopen PowerShell and try again.' }
    return $found
}

function Get-SourceRoot {
    $required = @('xutil.py', 'xutil_icons.py', 'xutil_omarchy_icons.py', 'tabs', 'assets')
    foreach ($dir in @($here, (Get-Location).Path)) {
        if (@($required | Where-Object { -not (Test-Path -LiteralPath (Join-Path $dir $_)) }).Count -eq 0) {
            Step 1 5 'Using the local X Utility source...'
            return $dir
        }
    }
    $repo = if ($env:XUTIL_REPO) { $env:XUTIL_REPO } else { 'vedaprakashkamaraj/xulity' }
    $branch = if ($env:XUTIL_BRANCH) { $env:XUTIL_BRANCH } else { 'main' }
    if ($repo -notmatch '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$' -or $branch -notmatch '^[A-Za-z0-9_./-]+$') {
        throw "Invalid XUTIL_REPO/XUTIL_BRANCH value: $repo / $branch"
    }
    Step 1 5 'Downloading X Utility source...'
    $script:TmpDir = Join-Path $env:TEMP ("xutil_src_" + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $script:TmpDir | Out-Null
    $zip = Join-Path $script:TmpDir 'source.zip'
    Invoke-WebRequest -Uri "https://codeload.github.com/$repo/zip/refs/heads/$branch" -OutFile $zip -UseBasicParsing
    Expand-Archive -Path $zip -DestinationPath $script:TmpDir
    $root = Get-ChildItem -Path $script:TmpDir -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'install.ps1') } | Select-Object -First 1
    if (-not $root) { throw 'The downloaded archive does not contain install.ps1.' }
    return $root.FullName
}

function New-Link {
    param([string]$path, [string]$target, [string]$arguments, [string]$icon, [string]$description)
    $parent = Split-Path -Parent $path
    if ($parent -and -not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    $shell = New-Object -ComObject WScript.Shell
    $link = $shell.CreateShortcut($path)
    $link.TargetPath = $target
    $link.Arguments = $arguments
    $link.WorkingDirectory = $app
    $link.IconLocation = $icon
    $link.Description = $description
    $link.Save()
}

try {
    Assert-Windows
    Set-Paths
    if ($Uninstall) { Uninstall-Xutil; exit 0 }

    Say 'X Utility - install (current user)' 'Cyan'
    $source = Get-SourceRoot
    Step 2 5 'Checking system requirements...'
    $py = Find-Python
    if (-not $py) { $py = Install-Python }
    $prefix = $py.Prefix
    $pyExe = (& $py.Exe @prefix -c 'import sys; print(sys.executable)').Trim()
    $pyw = Join-Path (Split-Path $pyExe) 'pythonw.exe'
    if (-not (Test-Path -LiteralPath $pyw)) { $pyw = $pyExe }
    Good ("Python: " + (& $py.Exe @prefix -c 'import sys; print(".".join(map(str, sys.version_info[:3])))').Trim())

    Step 3 5 'Preparing files...'
    $stage = Join-Path $env:TEMP ("xutil_stage_" + [guid]::NewGuid().ToString('N'))
    $script:StageDir = $stage
    New-Item -ItemType Directory -Path $stage | Out-Null
    Copy-Item -LiteralPath (Join-Path $source 'xutil.py'), (Join-Path $source 'xutil_icons.py'), (Join-Path $source 'xutil_omarchy_icons.py'), (Join-Path $source 'install.ps1') -Destination $stage -Force
    Copy-Item -LiteralPath (Join-Path $source 'tabs'), (Join-Path $source 'assets') -Destination $stage -Recurse -Force
    Get-ChildItem -Path $stage -Recurse -Directory -Filter '__pycache__' | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue

    Step 4 5 'Verifying the application catalog...'
    & $pyExe (Join-Path $stage 'xutil.py') --check 2>&1 | ForEach-Object { Say $_ 'DarkGray' }
    if ($LASTEXITCODE -ne 0) { throw 'The downloaded catalog failed validation. Nothing was installed.' }

    $backup = "$app.backup-" + [guid]::NewGuid().ToString('N')
    $moved = $false
    $pathAdded = $false
    try {
        if (Test-Path -LiteralPath $app) { Move-Item -LiteralPath $app -Destination $backup }
        Move-Item -LiteralPath $stage -Destination $app
        $moved = $true

        $launcherExe = if ($py.Exe -eq 'py') { 'py ' + ($prefix -join ' ') } else { '"' + $pyExe + '"' }
        Set-Content -LiteralPath (Join-Path $app 'xutil.cmd') -Value (@('@echo off', $launcherExe + ' "' + (Join-Path $app 'xutil.py') + '" %*')) -Encoding ASCII
        Set-Content -LiteralPath (Join-Path $app 'uninstall.cmd') -Value (@('@echo off', 'powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" -Uninstall')) -Encoding ASCII

        $icon = Join-Path $app 'assets\xutil.ico'
        if (-not (Test-Path -LiteralPath $icon)) { $icon = '' }
        $args = '"' + (Join-Path $app 'xutil.py') + '" --gui'
        New-Link $menu $pyw $args $icon 'X Utility - apps and system setup'
        New-Link $desk $pyw $args $icon 'X Utility - apps and system setup'
        $uninstallTarget = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
        New-Link $uninstallLink $uninstallTarget ('-NoProfile -ExecutionPolicy Bypass -File "' + (Join-Path $app 'install.ps1') + '" -Uninstall') $icon 'Remove X Utility'

        $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
        $parts = @()
        if ($userPath) { $parts = @($userPath -split ';' | Where-Object { $_.TrimEnd('\') -ne $app.TrimEnd('\') }) }
        if (-not $userPath -or (($parts -join ';') -ne $userPath)) {
            $newPath = ($parts | Where-Object { $_ }) -join ';'
            if ($newPath) { $newPath += ';' }
            $newPath += $app
            [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
            $env:Path = $env:Path + ';' + $app
            $pathAdded = $true
        }

        $version = '0.1.5'
        $versionFile = Join-Path $source 'VERSION'
        if (Test-Path -LiteralPath $versionFile) { $version = (Get-Content -LiteralPath $versionFile -TotalCount 1).Trim() }
        $record = [ordered]@{
            version    = $version
            installedAt = (Get-Date).ToUniversalTime().ToString('o')
            python     = $pyExe
            shortcuts  = @($menu, $desk, $uninstallLink)
            pathAdded  = $pathAdded
        }
        $record | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $manifestPath -Encoding UTF8
        if (Test-Path -LiteralPath $backup) { Remove-Item -LiteralPath $backup -Recurse -Force }
    } catch {
        if ($moved -and (Test-Path -LiteralPath $app)) { Remove-Item -LiteralPath $app -Recurse -Force }
        if (Test-Path -LiteralPath $backup) { Move-Item -LiteralPath $backup -Destination $app }
        if ($pathAdded) { Remove-FromUserPath $app }
        throw
    }

    Step 5 5 'Finishing...'
    Good 'Installed. Open X Utility from the Start Menu or desktop.'
    Say 'Run "xutil" in a new terminal for the menu; right-click the shortcut for admin tasks.' 'DarkGray'
    if ($Run) { Start-Process -FilePath $pyw -ArgumentList @('"' + (Join-Path $app 'xutil.py') + '"', '--gui') }
} catch {
    Bad $_.Exception.Message
    exit 1
} finally {
    if ($script:TmpDir -and (Test-Path -LiteralPath $script:TmpDir)) { Remove-Item -LiteralPath $script:TmpDir -Recurse -Force -ErrorAction SilentlyContinue }
    if ($script:StageDir -and (Test-Path -LiteralPath $script:StageDir)) { Remove-Item -LiteralPath $script:StageDir -Recurse -Force -ErrorAction SilentlyContinue }
}
