#requires -Version 5.1
[CmdletBinding()]
param(
    [string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'Programs\TapMate'),
    [switch]$NoLaunch,
    [switch]$NoShortcut
)
$ErrorActionPreference = 'Stop'
if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { throw 'This installer needs Windows.' }
$net = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full' -Name Release -ErrorAction SilentlyContinue
if (!$net -or $net.Release -lt 528040) { throw 'Install Microsoft .NET Framework 4.8 or newer first.' }

$expected = '82EDD5DBB2E9F753A98EE24F610B8D4C1864DF3F8FE12CA8A20EEB4B62ED50A1'
$previous = @(
    '0C3DCF6E0D84837845D6B27AC510D955E405F7A892F901B1565580B8DDEE7FF7'
    'E6AE2BCFBCC2B086B54B811E6CE62F07587FF0EC02D914EF50EE20AFBEF566CF'
)
$dir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($InstallDir)
$dest = Join-Path $dir 'TapMate.exe'
$old = $null
if (Test-Path -LiteralPath $dest) {
    $old = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash
    if ($old -ne $expected -and $old -notin $previous) {
        throw "Unrecognized file at $dest. Use -InstallDir with a different directory."
    }
}

if ($old -ne $expected) {
    if ($old -and (Get-Process -Name TapMate -ErrorAction SilentlyContinue | Where-Object Path -eq $dest)) {
        throw 'Quit TapMate using its menu before upgrading, then run this command again.'
    }
    $null = [IO.Directory]::CreateDirectory($dir)
    $tmp = Join-Path $dir ([IO.Path]::GetRandomFileName())
    try {
        if ($PSScriptRoot) {
            $source = Join-Path (Split-Path -Parent $PSScriptRoot) 'packages\TapMate.exe'
            [IO.File]::Copy($source, $tmp)
        } else {
            Invoke-WebRequest -UseBasicParsing -Uri 'https://raw.githubusercontent.com/A97ya/TapMate-Stitch/main/packages/TapMate.exe' -OutFile $tmp
        }
        if ((Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash -ne $expected) {
            throw 'TapMate download failed the SHA-256 check.'
        }
        if ($old) {
            if ((Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash -ne $old) {
                throw 'The destination changed during installation. Retry after checking it.'
            }
            $backup = Join-Path $dir ('TapMate-' + [Guid]::NewGuid().ToString('N') + '.bak')
            [IO.File]::Replace($tmp, $dest, $backup)
        } else {
            [IO.File]::Move($tmp, $dest)
        }
    } finally {
        if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) }
    }
}
if ((Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash -ne $expected) {
    throw 'Installed file failed verification.'
}
if (!$NoShortcut) {
    $desktop = [Environment]::GetFolderPath('DesktopDirectory')
    if ($desktop) {
        $link = Join-Path $desktop 'TapMate.lnk'
        if (!(Test-Path -LiteralPath $link)) {
            $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($link)
            $shortcut.TargetPath = $dest
            $shortcut.WorkingDirectory = $dir
            $shortcut.IconLocation = $dest + ',0'
            $shortcut.Save()
        }
    }
}
Write-Output "TapMate ready: $dest"
if (!$NoLaunch -and !(Get-Process -Name TapMate -ErrorAction SilentlyContinue)) {
    Start-Process -FilePath $dest -WorkingDirectory $dir
}
