$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$source = Join-Path $root 'packages\TapMate.exe'
$installer = Join-Path $root 'scripts\install.ps1'
$target = Join-Path $root 'windows'
$settings = @{ InstallDir=$target; NoLaunch=$true; NoShortcut=$true }
& $installer @settings
& $installer @settings
$exe = Join-Path $target 'TapMate.exe'
if ((Get-FileHash $exe).Hash -ne (Get-FileHash $source).Hash) { throw 'Installed file mismatch' }
$assembly = [Reflection.Assembly]::LoadFile($exe)
if ($assembly.GetManifestResourceNames() -notcontains 'TapMate.SelectedPortrait') { throw 'Missing artwork' }
$other = Join-Path $env:TEMP ('TapMate-test-' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $other
$file = Join-Path $other 'TapMate.exe'
try {
    [IO.File]::WriteAllText($file,'unrelated')
    $refused = $false
    try { & $installer -InstallDir $other -NoLaunch -NoShortcut }
    catch { $refused = $_.Exception.Message -like 'Unrecognized file*' }
    if (!$refused -or [IO.File]::ReadAllText($file) -ne 'unrelated') { throw 'Name conflict failed' }
} finally {
    [IO.File]::Delete($file)
    [IO.Directory]::Delete($other)
}
Write-Output 'PASS Windows installation, re-installation, resources and name conflict'
