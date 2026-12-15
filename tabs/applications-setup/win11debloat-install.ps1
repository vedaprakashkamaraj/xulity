# Downloads Win11Debloat (Windows 10/11) from the official GitHub release and opens its wizard.
# The release archive is verified against SHA256SUMS before anything is extracted or run.
. "$PSScriptRoot\..\common-script.ps1"
Assert-Admin
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$api = if ($env:WIN11DEBLOAT_API) { $env:WIN11DEBLOAT_API } else { 'https://api.github.com/repos/Raphire/Win11Debloat/releases/latest' }

Write-Info 'Looking up the latest Win11Debloat release...'
$rel = Invoke-RestMethod $api -Headers @{ 'User-Agent' = 'xutil' }
$zip = $rel.assets | Where-Object { $_.name -eq 'Win11Debloat.zip' } | Select-Object -First 1
$sum = $rel.assets | Where-Object { $_.name -eq 'SHA256SUMS' } | Select-Object -First 1
if (-not $zip -or -not $sum) { Write-Fail 'Could not find Win11Debloat.zip and SHA256SUMS in the latest release.'; exit 1 }

$tmp = Join-Path $env:TEMP ('win11debloat_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $tmp | Out-Null
try {
    $file = Join-Path $tmp $zip.name
    $sumFile = Join-Path $tmp 'SHA256SUMS'
    Write-Warn "Downloading $($zip.name) from $($rel.tag_name)"
    Invoke-WebRequest $zip.browser_download_url -OutFile $file
    Invoke-WebRequest $sum.browser_download_url -OutFile $sumFile

    $expected = Get-Content $sumFile | ForEach-Object {
        $parts = $_ -split '\s+'
        if ($parts.Count -ge 2 -and $parts[1].TrimStart('*') -eq $zip.name) { $parts[0] }
    } | Select-Object -First 1
    $actual = (Get-FileHash $file -Algorithm SHA256).Hash
    if (-not $expected -or $expected -ne $actual) { Write-Fail 'Checksum verification FAILED. Nothing was extracted or run.'; exit 1 }
    Write-Ok 'Checksum OK'

    $extract = Join-Path $tmp 'app'
    Expand-Archive -Path $file -DestinationPath $extract -Force
    $entry = Get-ChildItem $extract -Recurse -Filter 'Win11Debloat.ps1' | Select-Object -First 1
    if (-not $entry) { Write-Fail 'Win11Debloat.ps1 was not found in the release archive.'; exit 1 }

    Write-Warn 'Win11Debloat opens a wizard — review each tweak before applying it.'
    & $entry.FullName
    Write-Ok 'Win11Debloat finished. Restart Windows if it asks.'
} finally {
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
