[CmdletBinding()]
param(
    [switch]$Online,
    [Parameter(Position = 0, ValueFromRemainingArguments = $true)]
    [string[]]$CargoArgs
)

$ErrorActionPreference = 'Stop'

$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
if (-not (Test-Path -LiteralPath $vswhere)) {
    throw 'Visual Studio Installer (vswhere.exe) was not found.'
}

$installationPath = & $vswhere `
    -latest `
    -products '*' `
    -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 `
    -property installationPath

if (-not $installationPath) {
    throw 'Visual Studio C++ Build Tools were not found.'
}

$devShellModule = Join-Path `
    $installationPath `
    'Common7\Tools\Microsoft.VisualStudio.DevShell.dll'

# Some automation hosts inject both `Path` and `PATH`. Visual Studio's shell
# module treats those case-insensitive names as duplicate dictionary keys.
$pathValue = [Environment]::GetEnvironmentVariable('Path', 'Process')
[Environment]::SetEnvironmentVariable('PATH', $null, 'Process')
[Environment]::SetEnvironmentVariable('Path', $pathValue, 'Process')

Import-Module $devShellModule
Enter-VsDevShell `
    -VsInstallPath $installationPath `
    -SkipAutomaticLocation `
    -DevCmdArguments '-arch=x64 -host_arch=x64'

$cargo = Join-Path $env:USERPROFILE '.cargo\bin\cargo.exe'
if (-not (Test-Path -LiteralPath $cargo)) {
    throw 'Cargo was not found in the standard rustup location.'
}

if ($Online) {
    $env:CARGO_NET_OFFLINE = 'false'
}

if (-not $CargoArgs) {
    $CargoArgs = @('test', '--locked', '--features', 'tui test-utils')
}

& $cargo @CargoArgs
exit $LASTEXITCODE
