<#
.SYNOPSIS
    Builds the programs of SelfX Service once on a build machine with .NET 10 and writes a SHA256 manifest and
    AppLocker hash rules.

.DESCRIPTION
    The devices do not compile anything. This script builds the three programs from the sources of the package
    with the .NET SDK 10 (dotnet publish, self-contained: no .NET runtime is needed on the devices):

      SelfX Service\Bin\SelfXService.exe          service (Service\SelfXService.cs)
      SelfX Service\Bin\SelfX.exe                 starter without console window (Service\SelfXLauncher.cs)
      SelfX Service\Bin\SelfXSessionStarter.dll   used by Install.ps1 only (Service\SelfXSessionStarter.cs)
      SelfX Service\Bin\Assist\SelfX.Assist.exe   MCP client of the AI help, user context (Service\SelfXAssist.cs)
      SelfX Service\Bin\Search\SelfXSearch.dll    state of the Windows Search catalog, read only, SYSTEM (Service\SelfXSearch.cs)
      SelfX Service\Bin\SelfX.Binaries.json       manifest: SHA256 of the three sources and the three files

    The project files are in SelfX Service\Service\Projects. The packages come from nuget.org: NuGet.config in the
    repository root allows only this source and requires the nuget.org repository signature with the owner Microsoft for
    every package (signatureValidationMode=require). The script checks NuGet.config before every build and restores into a
    fresh package cache inside the repository (.nuget-cache): NuGet checks a signature only when it extracts a package, so
    no package of the user profile may be used. The packages of the lock files (packages.lock.json) are restored in locked
    mode (their contentHash must match too). The NuGet audit runs during the restore; a known vulnerability stops the
    build (Directory.Build.props). The build is reproducible: the same sources, the same packages and the same SDK give the
    same files. The files are not signed (decision 2026-11-22: allow them by hash, no certificate).
    When the AppLocker cmdlets are available, the script also writes build\SelfX.AppLocker.xml with hash rules
    for the three files (AppLocker uses its own Authenticode SHA256, not the file SHA256 of the manifest). The
    rules are not part of the package; merge them into the AppLocker policy before the package is deployed.
    Install.ps1 requires the Bin folder and checks it (see docs\Installation.md).

    Requirement on the build machine: .NET SDK 10 (command dotnet, installed from your own software distribution) and
    access to https://api.nuget.org (HTTPS, TCP 443; also the address of the vulnerability database it names). Run in
    Windows PowerShell 5.1 or PowerShell 7:
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\Build-SelfXBinaries.ps1

.PARAMETER OutputFolder
    Default: "SelfX Service\Bin" of the repository. The folder is not committed (.gitignore).

.NOTES
    Name    : Build-SelfXBinaries.ps1
    Package : tools
    Context : Build machine (administrator of the package; not installed)
    Version : 3.1.0
    Exit code: 0 = built, an exception otherwise

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    2.6.11   2026-11-22  fubu2k               Initial version.
    2.8.18   2026-11-23  fubu2k               Also builds Bin\Audio\SelfXAudio.dll (Service\SelfXAudio.cs)
    2.8.19   2026-11-24  fubu2k               Offline build: packages only from offline-feed (checked against its manifest), own package cache
    2.8.20   2026-11-24  fubu2k               AppLocker rules: SID S-1-1-0 instead of the name Everyone (German Windows), also from PowerShell 7 (New-SelfXAppLockerRules.ps1)
    2.8.21   2026-11-27  fubu2k               ToolVersion of SelfX.Binaries.json comes from Version.txt (no longer from Tool_Config.xml)
     3.1.0    2026-11-28  fubu2k               Also builds Bin\Disturb\SelfXDisturb.dll (Service\SelfXDisturb.cs)
     3.1.0    2026-11-28  fubu2k               Also builds Bin\Native\SelfXNative.dll (Service\SelfXNative.cs)
     3.1.0    2026-11-29  fubu2k               Also builds Bin\Assist\SelfX.Assist.exe (Service\SelfXAssist.cs, one file, self-contained); a folder may hold a program
    3.1.0    2026-11-29  fubu2k               Also builds Bin\Search\SelfXSearch.dll (Service\SelfXSearch.cs); the COM slot order of the built file is checked in a child PowerShell 7 process (Test-SelfXSearchSlotOrder), a difference deletes the file and stops the build
     3.1.0    2026-11-28  fubu2k               Offline feed removed: packages from nuget.org with required repository signature (NuGet.config checked), NuGet audit during the restore; stops when an environment variable would bypass NuGet.config
#>

[CmdletBinding()]
param(
    [string]$OutputFolder
)

$ErrorActionPreference = 'Stop'

$ScriptFolder = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepositoryRoot = Split-Path -Parent $ScriptFolder
# Get-SelfXVersionFromFile (the version is read from Version.txt); the file only defines functions.
. (Join-Path $ScriptFolder 'SelfXPackage.Common.ps1')
$PackageFolder = Join-Path $RepositoryRoot 'SelfX Service'
$ProjectsFolder = Join-Path $PackageFolder 'Service\Projects'
if (-not $OutputFolder) { $OutputFolder = Join-Path $PackageFolder 'Bin' }
$NuGetConfig = Join-Path $RepositoryRoot 'NuGet.config'
$PackageCache = Join-Path $RepositoryRoot '.nuget-cache'
. (Join-Path $ScriptFolder 'SelfXNuGet.Common.ps1')

# Source file, project and the file that is taken over into Bin.
$Programs = [ordered]@{
    'Service/SelfXService.cs'        = @{ Project = 'SelfXService';        Output = 'SelfXService.exe' }
    'Service/SelfXLauncher.cs'       = @{ Project = 'SelfXLauncher';       Output = 'SelfX.exe' }
    'Service/SelfXSessionStarter.cs' = @{ Project = 'SelfXSessionStarter'; Output = 'SelfXSessionStarter.dll' }
    # Library for PowerShell 7 (WinRT projection). All its DLLs go into Bin\WinRT and are listed one by one in the manifest.
    'Service/SelfXWinRT.cs'          = @{ Project = 'SelfXWinRT';          Folder = 'WinRT'; Output = 'SelfXWinRT.dll' }
    # Library for PowerShell 7 (Core Audio, action "No sound"). No dependencies: Bin\Audio holds only SelfXAudio.dll.
    'Service/SelfXAudio.cs'          = @{ Project = 'SelfXAudio';          Folder = 'Audio'; Output = 'SelfXAudio.dll' }
    # Library for PowerShell 7 (state of the notification area, hint before disruptive actions). No dependencies: Bin\Disturb holds only SelfXDisturb.dll.
    'Service/SelfXDisturb.cs'        = @{ Project = 'SelfXDisturb';        Folder = 'Disturb'; Output = 'SelfXDisturb.dll' }
    # Library for PowerShell 7 (native calls of the window and the status icon). No dependencies: Bin\Native holds only SelfXNative.dll.
    'Service/SelfXNative.cs'         = @{ Project = 'SelfXNative';         Folder = 'Native'; Output = 'SelfXNative.dll' }
    # MCP client of the AI help (user context, one self-contained file). Bin\Assist holds only SelfX.Assist.exe: the packages are
    # inside the file, and the build stops when the publish folder has any other file (for example a native library to extract).
    'Service/SelfXAssist.cs'         = @{ Project = 'SelfXAssist';         Folder = 'Assist'; Output = 'SelfX.Assist.exe'; Single = $true }
    # Library for PowerShell 7 as SYSTEM (state of the Windows Search catalog, read only). No dependencies: Bin\Search holds only
    # SelfXSearch.dll. SlotCheck: the build runs the check of the COM slot order on the built file (see Test-SelfXSearchSlotOrder).
    'Service/SelfXSearch.cs'         = @{ Project = 'SelfXSearch';         Folder = 'Search'; Output = 'SelfXSearch.dll'; SlotCheck = $true }
}

function Test-SelfXSearchSlotOrder {
    # Runs SelfXSearch.VerifySlotLayout() of the built library in a child PowerShell 7 process (so no file stays locked in this
    # process). A difference in the vtable order of the declared COM interfaces would turn a read into a rebuild of the search
    # index; the build then deletes the file and stops.
    param([Parameter(Mandatory = $true)][string]$DllPath)
    $pwsh = $null
    if ($PSVersionTable.PSEdition -eq 'Core') { $pwsh = (Get-Process -Id $PID).Path }
    else { $found = Get-Command -Name pwsh.exe -ErrorAction SilentlyContinue; if ($found) { $pwsh = $found.Source } }
    if (-not $pwsh) { Remove-Item -LiteralPath $DllPath -Force -ErrorAction SilentlyContinue; throw 'PowerShell 7 (pwsh.exe) is needed to check the COM slot order of SelfXSearch.dll. Install it and build again.' }
    $escaped = $DllPath.Replace("'", "''")
    $script = "`$ErrorActionPreference = 'Stop'; [void][Reflection.Assembly]::LoadFrom('$escaped'); `$problems = @([SelfX.SelfXSearch]::VerifySlotLayout()); if (`$problems.Count -gt 0) { `$problems | ForEach-Object { [Console]::Error.WriteLine(`$_) }; exit 1 }; exit 0"
    $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($script))
    $output = & $pwsh -NoProfile -NonInteractive -ExecutionPolicy Bypass -EncodedCommand $encoded 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) {
        Remove-Item -LiteralPath $DllPath -Force -ErrorAction SilentlyContinue
        throw "The COM slot order of SelfXSearch.dll does not match searchapi.h; the file was deleted. $("$output".Trim())"
    }
}

# The .NET SDK 10 is required: another major version would build other files than the ones that were tested.
$dotnet = Get-Command -Name dotnet -ErrorAction SilentlyContinue
if (-not $dotnet) { throw 'The command dotnet was not found. Install the .NET SDK 10 (https://dotnet.microsoft.com/download) and open a new PowerShell window.' }
# global.json in the repository root selects the SDK 10 even when a newer SDK is installed too, so the command
# runs in the repository root.
Push-Location -LiteralPath $RepositoryRoot
try { $sdkVersion = ((& $dotnet.Source --version 2>&1) | Select-Object -First 1).ToString().Trim(); $sdkExit = $LASTEXITCODE }
finally { Pop-Location }
if ($sdkExit -ne 0 -or $sdkVersion -notmatch '^10\.') { throw "The .NET SDK 10 is required, found '$sdkVersion'. Install the .NET SDK 10 (https://dotnet.microsoft.com/download/dotnet/10.0)." }

# No telemetry and no welcome text on the build machine.
$env:DOTNET_CLI_TELEMETRY_OPTOUT = '1'
$env:DOTNET_NOLOGO = '1'

# Package source: NuGet.config must allow only nuget.org and require its repository signature. Checked before anything is built.
$trustedCertificates = Test-SelfXNuGetConfig -Path $NuGetConfig
Write-Output "Package source nuget.org, repository signature required ($trustedCertificates trusted certificates, owner Microsoft)."
# Environment variables would bypass NuGet.config (other sources, fallback folders without signature check, hidden audit).
$unsafeVariables = Get-SelfXUnsafeBuildVariable
if ($unsafeVariables.Count -gt 0) { throw "These environment variables would bypass NuGet.config: $($unsafeVariables -join ', '). Remove them for the build (docs\Installation.md, 'Package source')." }
# A fresh package cache inside the repository: NuGet checks the signature when it extracts a package, so every package is
# downloaded and checked again, and no old package of the user profile can be used.
if (Test-Path -LiteralPath $PackageCache) { Remove-Item -LiteralPath $PackageCache -Recurse -Force }
New-Item -ItemType Directory -Path $PackageCache | Out-Null
$env:NUGET_PACKAGES = $PackageCache

# A fresh output folder, so no file of an older build survives.
if (Test-Path -LiteralPath $OutputFolder) { Remove-Item -LiteralPath $OutputFolder -Recurse -Force }
New-Item -ItemType Directory -Path $OutputFolder -Force | Out-Null

$publishRoot = Join-Path ([IO.Path]::GetTempPath()) ('SelfX-Build-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $publishRoot | Out-Null
$manifestSources = [ordered]@{}
$manifestBinaries = [ordered]@{}
Push-Location -LiteralPath $RepositoryRoot
try {
    foreach ($relative in $Programs.Keys) {
        $definition = $Programs[$relative]
        $project = Join-Path $ProjectsFolder ("{0}\{0}.csproj" -f $definition.Project)
        $publishFolder = Join-Path $publishRoot $definition.Project
        & $dotnet.Source publish $project -c Release -o $publishFolder --nologo -v minimal "-p:RestoreConfigFile=$NuGetConfig"
        if ($LASTEXITCODE -ne 0) { throw "dotnet publish failed for $($definition.Project) (exit code $LASTEXITCODE). Restore errors: NU1301 = nuget.org not reachable; NU3004, NU3034 = package not signed by nuget.org for the owner Microsoft (if nuget.org changed its certificate, see docs\Installation.md, 'Package source'); NU1901 to NU1904 = known vulnerability; NU1004 = lock file does not match." }
        $built = Join-Path $publishFolder $definition.Output
        if (-not (Test-Path -LiteralPath $built -PathType Leaf)) { throw "dotnet publish did not create $($definition.Output)." }
        $sourcePath = Join-Path $PackageFolder $relative.Replace('/', '\')
        $manifestSources[$relative] = (Get-FileHash -LiteralPath $sourcePath -Algorithm SHA256).Hash
        if ($definition.Single) {
            # One program in its own folder: the publish folder must hold exactly this file.
            $others = @(Get-ChildItem -LiteralPath $publishFolder -Recurse -File | Where-Object { $_.Name -ne $definition.Output })
            if ($others.Count -gt 0) { throw "dotnet publish of $($definition.Project) created more than $($definition.Output): $(($others | ForEach-Object Name) -join ', ')." }
            $targetFolder = Join-Path $OutputFolder $definition.Folder
            New-Item -ItemType Directory -Path $targetFolder -Force | Out-Null
            Copy-Item -LiteralPath $built -Destination (Join-Path $targetFolder $definition.Output) -Force
            $manifestBinaries["$($definition.Folder)/$($definition.Output)"] = (Get-FileHash -LiteralPath (Join-Path $targetFolder $definition.Output) -Algorithm SHA256).Hash
            continue
        }
        if ($definition.Folder) {
            # The library and the Windows SDK projection DLLs it needs, each with its own SHA256.
            $targetFolder = Join-Path $OutputFolder $definition.Folder
            New-Item -ItemType Directory -Path $targetFolder -Force | Out-Null
            foreach ($dll in Get-ChildItem -LiteralPath $publishFolder -Filter '*.dll' -File | Sort-Object Name) {
                Copy-Item -LiteralPath $dll.FullName -Destination (Join-Path $targetFolder $dll.Name) -Force
                if ($definition.SlotCheck -and $dll.Name -eq $definition.Output) { Test-SelfXSearchSlotOrder -DllPath (Join-Path $targetFolder $dll.Name) }
                $manifestBinaries["$($definition.Folder)/$($dll.Name)"] = (Get-FileHash -LiteralPath (Join-Path $targetFolder $dll.Name) -Algorithm SHA256).Hash
            }
            continue
        }
        $outputPath = Join-Path $OutputFolder $definition.Output
        Copy-Item -LiteralPath $built -Destination $outputPath -Force
        $manifestBinaries[$definition.Output] = (Get-FileHash -LiteralPath $outputPath -Algorithm SHA256).Hash
    }
}
finally {
    Pop-Location
    Remove-Item -LiteralPath $publishRoot -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $PackageCache -Recurse -Force -ErrorAction SilentlyContinue
    # dotnet leaves obj and bin next to the project files; they are not needed and must not end up in a package.
    Get-ChildItem -LiteralPath $ProjectsFolder -Directory -ErrorAction SilentlyContinue | ForEach-Object {
        foreach ($name in 'obj', 'bin') { Remove-Item -LiteralPath (Join-Path $_.FullName $name) -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

$manifest = [ordered]@{
    ManifestVersion = 3
    SdkVersion      = $sdkVersion
    ToolVersion     = Get-SelfXVersionFromFile -Path (Join-Path $PackageFolder 'Version.txt')
    BuiltUtc        = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ')
    Sources         = $manifestSources
    Binaries        = $manifestBinaries
}
$manifestPath = Join-Path $OutputFolder 'SelfX.Binaries.json'
[IO.File]::WriteAllText($manifestPath, ($manifest | ConvertTo-Json -Depth 4), (New-Object System.Text.UTF8Encoding($false)))

Write-Output "Built with .NET SDK $sdkVersion in $OutputFolder (not signed):"
foreach ($name in $manifestBinaries.Keys) { Write-Output ('  {0}  {1}' -f $manifestBinaries[$name], $name) }

# AppLocker hash rules for exactly these files (everyone, SID S-1-1-0; exe rules for the programs, DLL rules for the libraries).
# tools\New-SelfXAppLockerRules.ps1 needs Windows PowerShell 5.1; in PowerShell 7 it is started in powershell.exe.
# The rules are a convenience: a problem here must not fail the build.
$buildFolder = Join-Path $RepositoryRoot 'build'
New-Item -ItemType Directory -Path $buildFolder -Force | Out-Null
$policyPath = Join-Path $buildFolder 'SelfX.AppLocker.xml'
$rulesScript = Join-Path $ScriptFolder 'New-SelfXAppLockerRules.ps1'
$pathList = (@($manifestBinaries.Keys | ForEach-Object { Join-Path $OutputFolder $_.Replace('/', '\') })) -join '|'
$rulePrefix = 'SelfX ' + $manifest.ToolVersion
$rulesOutput = $null
$rulesExit = 1
try {
    if ($PSVersionTable.PSEdition -eq 'Desktop') {
        $rulesOutput = & $rulesScript -PathList $pathList -OutputFile $policyPath -RuleNamePrefix $rulePrefix 2>&1 | Out-String
        $rulesExit = $LASTEXITCODE
    }
    else {
        $windowsPowerShell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        if (-not (Test-Path -LiteralPath $windowsPowerShell -PathType Leaf)) { throw 'Windows PowerShell 5.1 was not found.' }
        $rulesOutput = & $windowsPowerShell -NoProfile -ExecutionPolicy Bypass -File $rulesScript -PathList $pathList -OutputFile $policyPath -RuleNamePrefix $rulePrefix 2>&1 | Out-String
        $rulesExit = $LASTEXITCODE
    }
}
catch { $rulesOutput = $_.Exception.Message }
if ($rulesExit -eq 0 -and (Test-Path -LiteralPath $policyPath -PathType Leaf)) {
    Write-Output "AppLocker hash rules: $policyPath (merge into your policy; replace the rules of the previous build)."
}
else {
    Remove-Item -LiteralPath $policyPath -Force -ErrorAction SilentlyContinue
    Write-Warning "The AppLocker hash rules could not be created: $("$rulesOutput".Trim()) Create the rules from the files in Bin on a computer with the AppLocker module."
}
Write-Output 'Package the folder with tools\New-SelfXIntuneWin.ps1; Install.ps1 then installs these files instead of compiling.'
