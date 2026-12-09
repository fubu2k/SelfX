<#
.SYNOPSIS
    CI only: installs the .NET runtime (x64) that the programs of SelfX Service need, with the installer of Microsoft.

.DESCRIPTION
    The runner image can have an older patch than the minimum version of the programs. This script downloads the official installer of exactly that
    version, checks its SHA512 (release metadata of .NET) and its Authenticode signature (Microsoft Corporation) and installs it machine-wide.
    It runs only on a GitHub-hosted runner. SelfX itself never downloads or installs the runtime.

.NOTES
    Name    : Install-DotNetRuntime.ps1
    Context : GitHub-hosted Windows runner (administrator), PowerShell 7
#>
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted') { throw 'This script changes the computer: it runs only on a GitHub-hosted runner.' }

# Change both together with SelfXMinimumRuntime in Directory.Build.props.
$version = '10.0.16'
$sha512 = 'dd733763df4cbcf638d7ab5abc36f401823b0e7d00d29eebaab2317955b3e1c80eec85cf8cad40924212c104908dfaaa2b7c714615985180aaca6d6c791d7890'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. (Join-Path $root 'tools\SelfXBundle.Common.ps1')
$minimum = Get-SelfXMinimumRuntime -ProjectsFolder (Join-Path $root 'SelfX Service\Service\Projects')
if ("$minimum" -ne $version) { throw "The programs need the .NET runtime $minimum, this script installs $version." }

$installer = Join-Path $env:RUNNER_TEMP "dotnet-runtime-$version-win-x64.exe"
Invoke-WebRequest -Uri "https://builds.dotnet.microsoft.com/dotnet/Runtime/$version/dotnet-runtime-$version-win-x64.exe" -OutFile $installer
if ((Get-FileHash -LiteralPath $installer -Algorithm SHA512).Hash -ne $sha512) { throw 'The installer of the .NET runtime has another SHA512.' }
$signature = Get-AuthenticodeSignature -LiteralPath $installer
if ($signature.Status -ne 'Valid' -or "$($signature.SignerCertificate.Subject)" -notmatch '(^|, )O=Microsoft Corporation(,|$)') { throw "The installer is not validly signed by Microsoft ($($signature.Status))." }
$process = Start-Process -FilePath $installer -ArgumentList '/install', '/quiet', '/norestart' -PassThru -Wait
if ($process.ExitCode -notin 0, 3010) { throw "The installer of the .NET runtime ended with $($process.ExitCode)." }
if (-not (Test-Path -LiteralPath (Join-Path $env:ProgramFiles "dotnet\shared\Microsoft.NETCore.App\$version\coreclr.dll"))) { throw "The .NET runtime $version is not in its default folder." }
Get-ChildItem -LiteralPath (Join-Path $env:ProgramFiles 'dotnet\shared\Microsoft.NETCore.App') -Directory | ForEach-Object { "Installed: Microsoft.NETCore.App $($_.Name)" }
