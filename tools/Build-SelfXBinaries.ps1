<#
.SYNOPSIS
    Builds the programs of SelfX Service once on a build machine with .NET 10 and writes a SHA256 manifest and
    AppLocker hash rules.

.DESCRIPTION
    The devices do not compile anything. This script builds the three programs from the sources of the package
    with the .NET SDK 10 (dotnet publish). The programs bring no .NET runtime: they use the .NET 10 runtime (x64) of the device, from the
    version SelfXMinimumRuntime in Service\Projects\Directory.Build.props on:

      SelfX Service\Bin\SelfXService.exe          service (all .cs files of Service\SelfXService)
      SelfX Service\Bin\SelfX.exe                 starter without console window (Service\SelfXLauncher.cs)
      SelfX Service\Bin\SelfXSessionStarter.dll   used by Install.ps1 only (Service\SelfXSessionStarter.cs)
      SelfX Service\Bin\Search\SelfXSearch.dll    state of the Windows Search catalog, read only, SYSTEM (Service\SelfXSearch.cs)
      SelfX Service\Bin\Licenses\                 licence texts of the third-party code in the programs, copied from the restored
                                                  packages and from tools\Licenses (Export-SelfXLicenseTexts); the package installs
                                                  them into App\Licenses
      SelfX Service\Bin\SelfX.Binaries.json       manifest: SHA256 of the sources, the programs, the libraries and the licence texts

    Every library folder (Audio, Disturb, Native, Search) holds exactly the one library built from this repository: when the
    publish output has another DLL (a third-party library), the build stops. Third-party code is shipped only inside the
    single-file programs (the native starter of .NET and the packages of SelfXService.exe). The build reads the list of files inside both
    programs and stops when a runtime or any other file than the expected ones is in it (SelfXBundle.Common.ps1).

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
    Version : 3.1.4
    Exit code: 0 = built, an exception otherwise

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
     3.1.0    2026-11-28  fubu2k               Also builds Bin\Disturb\SelfXDisturb.dll (Service\SelfXDisturb.cs)
     3.1.0    2026-11-28  fubu2k               Also builds Bin\Native\SelfXNative.dll (Service\SelfXNative.cs)
     3.1.0    2026-11-29  fubu2k               Also builds Bin\Assist\SelfX.Assist.exe (Service\SelfXAssist.cs, one file, self-contained); a folder may hold a program
    3.1.0    2026-11-29  fubu2k               Also builds Bin\Search\SelfXSearch.dll (Service\SelfXSearch.cs); the COM slot order of the built file is checked in a child PowerShell 7 process (Test-SelfXSearchSlotOrder), a difference deletes the file and stops the build
     3.1.0    2026-11-29  fubu2k               Bin\Assist\SelfX.Assist.exe is no longer built (on-premises AI interface removed); the build of a single-file
                                              program in its own folder is gone with it
     3.1.0    2026-11-28  fubu2k               Offline feed removed: packages from nuget.org with required repository signature (NuGet.config checked), NuGet audit during the restore; stops when an environment variable would bypass NuGet.config
    3.1.0    2026-11-29  fubu2k               Bin\WinRT (SelfXWinRT.dll and the Windows SDK projection) is no longer built; a library folder holds only its own DLL
                                              (another DLL in the publish output stops the build); Bin\Licenses with the licence texts of the .NET runtime and
                                              of the packages of the lock files (only MIT is accepted), listed under Licenses in SelfX.Binaries.json
    3.1.1    2026-12-01  fubu2k               Bin\Licenses also holds dotnet-library.LICENSE.txt (Microsoft .NET Library License, from
                                              tools\Licenses): the .NET runtime inside a single-file program for Windows is licensed under it
    3.1.1    2026-12-02  fubu2k               The AppLocker rule script starts in Windows PowerShell 5.1 without PSModulePath (Invoke-SelfXWindowsPowerShell, B7)
    3.1.2    2026-12-05  fubu2k               R7: the source of the service is the folder Service\SelfXService; SelfX.Binaries.json lists every .cs file
                                              of it (Get-SelfXProgramSourceFiles; the folder holds only .cs files, so the listed files are the built files)
    3.1.3    2026-12-09  fubu2k               The programs bring no .NET runtime any more: the content of both programs is checked (SelfXBundle.Common.ps1); the
                                              licence texts come from the signed package of the native starter (Microsoft.NETCore.App.Host.win-x64),
                                              whose starter must be the one of the SDK; SelfX.Binaries.json names MinimumRuntime and HostVersion
    3.1.4    2027-01-01  fubu2k               Comments name AGENTS.md, which replaces CLAUDE.md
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
. (Join-Path $ScriptFolder 'SelfXBundle.Common.ps1')
$MinimumRuntime = Get-SelfXMinimumRuntime -ProjectsFolder $ProjectsFolder

# Source (a file, or the folder of the service: every .cs file in it, Get-SelfXProgramSourceFiles), project and the file that is taken over
# into Bin. Same sources as $script:SelfXProgramSources in SelfXPackage.Common.ps1.
$Programs = [ordered]@{
    'Service/SelfXService'           = @{ Project = 'SelfXService';        Output = 'SelfXService.exe'
        Contents = @('SelfXService.dll', 'SelfXService.runtimeconfig.json', 'SelfXService.deps.json', 'System.Diagnostics.EventLog.dll', 'System.Diagnostics.EventLog.Messages.dll', 'System.ServiceProcess.ServiceController.dll') }
    'Service/SelfXLauncher.cs'       = @{ Project = 'SelfXLauncher';       Output = 'SelfX.exe'
        Contents = @('SelfX.dll', 'SelfX.runtimeconfig.json', 'SelfX.deps.json') }
    'Service/SelfXSessionStarter.cs' = @{ Project = 'SelfXSessionStarter'; Output = 'SelfXSessionStarter.dll' }
    # Library for PowerShell 7 (Core Audio, action "No sound"). No dependencies: Bin\Audio holds only SelfXAudio.dll.
    'Service/SelfXAudio.cs'          = @{ Project = 'SelfXAudio';          Folder = 'Audio'; Output = 'SelfXAudio.dll' }
    # Library for PowerShell 7 (state of the notification area, hint before disruptive actions). No dependencies: Bin\Disturb holds only SelfXDisturb.dll.
    'Service/SelfXDisturb.cs'        = @{ Project = 'SelfXDisturb';        Folder = 'Disturb'; Output = 'SelfXDisturb.dll' }
    # Library for PowerShell 7 (native calls of the window and the status icon). No dependencies: Bin\Native holds only SelfXNative.dll.
    'Service/SelfXNative.cs'         = @{ Project = 'SelfXNative';         Folder = 'Native'; Output = 'SelfXNative.dll' }
    # Library for PowerShell 7 as SYSTEM (state of the Windows Search catalog, read only). No dependencies: Bin\Search holds only
    # SelfXSearch.dll. SlotCheck: the build runs the check of the COM slot order on the built file (see Test-SelfXSearchSlotOrder).
    'Service/SelfXSearch.cs'         = @{ Project = 'SelfXSearch';         Folder = 'Search'; Output = 'SelfXSearch.dll'; SlotCheck = $true }
}

# Licence of the third-party code that is shipped: only these SPDX expressions are accepted (an unknown or missing licence stops the
# build, AGENTS.md 3.5). The native starter of .NET is the base: the LICENSE.TXT of its package is the MIT text of dotnet/runtime.
$script:SelfXAllowedLicenses = @('MIT')
# The native starter inside a program for Windows counts as a part of the .NET runtime and is licensed under the Microsoft .NET Library License
# (license information of .NET for Windows, github.com/dotnet/core, license-information-windows.md). The text is the LICENSE.txt
# of the .NET SDK for Windows, kept in the repository so that the build gives the same file on every machine.
$script:SelfXLibraryLicenseSource = Join-Path $PSScriptRoot 'Licenses\dotnet-library.LICENSE.txt'
$script:SelfXHostPackId = 'microsoft.netcore.app.host.win-x64'

function Get-SelfXNuspecLicense {
    # Reads id, version, licence expression, copyright and repository of a package from its nuspec (XML without DTD). Throws when
    # the licence is not an SPDX expression of the allowed list.
    param([Parameter(Mandatory = $true)][string]$PackageFolder)
    $nuspec = @(Get-ChildItem -LiteralPath $PackageFolder -Filter '*.nuspec' -File)
    if ($nuspec.Count -ne 1) { throw "The package folder $(Split-Path -Leaf $PackageFolder) has no single nuspec." }
    $settings = New-Object System.Xml.XmlReaderSettings
    $settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
    $settings.XmlResolver = $null
    $reader = [System.Xml.XmlReader]::Create($nuspec[0].FullName, $settings)
    try { $document = New-Object System.Xml.XmlDocument; $document.Load($reader) } finally { $reader.Dispose() }
    $metadata = $document.DocumentElement.SelectSingleNode("*[local-name()='metadata']")
    $value = { param($name) "$($metadata.SelectSingleNode("*[local-name()='$name']").InnerText)".Trim() }
    $licenseNode = $metadata.SelectSingleNode("*[local-name()='license']")
    $id = & $value 'id'
    if (-not $licenseNode -or $licenseNode.GetAttribute('type') -ne 'expression' -or $script:SelfXAllowedLicenses -notcontains $licenseNode.InnerText.Trim()) {
        throw "The package $id has no allowed licence expression ($($script:SelfXAllowedLicenses -join ', ')) in its nuspec; it must not be shipped."
    }
    $repository = $metadata.SelectSingleNode("*[local-name()='repository']")
    [pscustomobject]@{
        Id = $id; Version = & $value 'version'; License = $licenseNode.InnerText.Trim(); Copyright = & $value 'copyright'
        Repository = $(if ($repository) { $repository.GetAttribute('url') } else { '' })
    }
}

function Export-SelfXLicenseTexts {
    # Writes the licence texts of the shipped third-party code into LicenseFolder and returns name -> SHA256:
    #   dotnet-runtime.LICENSE.TXT, dotnet-runtime.THIRD-PARTY-NOTICES.TXT  from the package of the native starter that both programs
    #                                                                       contain (exactly one version in the package cache, the starter
    #                                                                       in it is byte for byte the one of the SDK in SdkRoot)
    #   dotnet-library.LICENSE.txt                                          the Microsoft .NET Library License from tools\Licenses (the
    #                                                                       native starter inside the programs for Windows)
    #   <package id>.LICENSE.txt                                            for every package of the RID part (win-x64) of the lock files
    #                                                                       of the programs: id, version, licence and copyright of the
    #                                                                       nuspec, then the MIT text of dotnet/runtime
    # Fail closed: a missing file, another licence, another starter or more than one version stops the build.
    param([Parameter(Mandatory = $true)][string]$PackageCache, [Parameter(Mandatory = $true)][string]$LicenseFolder, [Parameter(Mandatory = $true)][string[]]$LockFiles, [Parameter(Mandatory = $true)][string]$SdkRoot)
    $runtimeRoot = Join-Path $PackageCache $script:SelfXHostPackId
    $versions = @(Get-ChildItem -LiteralPath $runtimeRoot -Directory -ErrorAction SilentlyContinue)
    if ($versions.Count -ne 1) { throw "Expected exactly one version of the package of the native .NET starter in the package cache, found $($versions.Count)." }
    $runtime = Get-SelfXNuspecLicense -PackageFolder $versions[0].FullName
    $runtimeLicense = Join-Path $versions[0].FullName 'LICENSE.TXT'
    $runtimeNotices = Join-Path $versions[0].FullName 'THIRD-PARTY-NOTICES.TXT'
    foreach ($file in $runtimeLicense, $runtimeNotices) { if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "The package of the native .NET starter $($runtime.Version) has no $(Split-Path -Leaf $file)." } }
    # The programs get their starter from the SDK: it must be the file of the signed package, so version and texts belong to what is shipped.
    $starter = 'runtimes\win-x64\native\apphost.exe'
    $packageStarter = Join-Path $versions[0].FullName $starter
    $sdkStarter = Join-Path (Join-Path $SdkRoot "packs\Microsoft.NETCore.App.Host.win-x64\$($runtime.Version)") $starter
    foreach ($file in $packageStarter, $sdkStarter) { if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "The native .NET starter $($runtime.Version) is missing: $file" } }
    if ((Get-FileHash -LiteralPath $packageStarter -Algorithm SHA256).Hash -ne (Get-FileHash -LiteralPath $sdkStarter -Algorithm SHA256).Hash) { throw "The native .NET starter $($runtime.Version) of the SDK is not the one of the package signed by nuget.org." }
    $mitText = [IO.File]::ReadAllText($runtimeLicense)
    if (-not $mitText.StartsWith('The MIT License (MIT)')) { throw 'LICENSE.TXT of the package of the native .NET starter is not the MIT licence.' }
    New-Item -ItemType Directory -Path $LicenseFolder -Force | Out-Null
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    $written = [ordered]@{}
    Copy-Item -LiteralPath $runtimeLicense -Destination (Join-Path $LicenseFolder 'dotnet-runtime.LICENSE.TXT')
    Copy-Item -LiteralPath $runtimeNotices -Destination (Join-Path $LicenseFolder 'dotnet-runtime.THIRD-PARTY-NOTICES.TXT')
    # Microsoft .NET Library License: only this text, recognized by its title and its section on distributable code (fail closed).
    if (-not (Test-Path -LiteralPath $script:SelfXLibraryLicenseSource -PathType Leaf)) { throw 'tools\Licenses\dotnet-library.LICENSE.txt is missing.' }
    $libraryText = [IO.File]::ReadAllText($script:SelfXLibraryLicenseSource)
    if (-not ($libraryText.StartsWith('MICROSOFT SOFTWARE LICENSE TERMS') -and $libraryText -match 'MICROSOFT \.NET LIBRARY' -and $libraryText -match 'DISTRIBUTABLE CODE')) {
        throw 'tools\Licenses\dotnet-library.LICENSE.txt is not the Microsoft .NET Library License.'
    }
    Copy-Item -LiteralPath $script:SelfXLibraryLicenseSource -Destination (Join-Path $LicenseFolder 'dotnet-library.LICENSE.txt')
    # Packages of the RID part (win-x64) of the lock files: they are embedded in the programs. The project folder
    # names the program (SelfXService -> SelfXService.exe, SelfXLauncher -> SelfX.exe).
    $programOf = @{ SelfXService = 'SelfXService.exe'; SelfXLauncher = 'SelfX.exe' }
    $packages = New-Object 'System.Collections.Generic.SortedDictionary[string,object]' ([StringComparer]::OrdinalIgnoreCase)
    foreach ($lockFile in $LockFiles) {
        $project = Split-Path -Leaf (Split-Path -Parent $lockFile)
        $lock = Get-Content -LiteralPath $lockFile -Raw | ConvertFrom-Json
        foreach ($framework in @($lock.dependencies.PSObject.Properties | Where-Object { $_.Name -match '/win-x64$' })) {
            if (-not $programOf.ContainsKey($project)) { throw "The lock file of $project has packages for win-x64, but $project is no program of the package." }
            foreach ($package in $framework.Value.PSObject.Properties) {
                $key = "$($package.Name)|$($package.Value.resolved)"
                if (-not $packages.ContainsKey($key)) { $packages[$key] = New-Object System.Collections.Generic.SortedSet[string] }
                [void]$packages[$key].Add($programOf[$project])
            }
        }
    }
    foreach ($key in $packages.Keys) {
        $id, $version = $key.Split('|')
        $folder = Join-Path (Join-Path $PackageCache $id.ToLowerInvariant()) $version
        if (-not (Test-Path -LiteralPath $folder -PathType Container)) { throw "The package $id $version of the lock files is not in the package cache." }
        $info = Get-SelfXNuspecLicense -PackageFolder $folder
        $header = "Package: $($info.Id) $($info.Version)`r`nLicence: $($info.License) (SPDX expression in the nuspec of the package signed by nuget.org)`r`n" +
            "Copyright: $($info.Copyright)`r`nSource: $($info.Repository)`r`nEmbedded in: $(@($packages[$key]) -join ', ')`r`n`r`n"
        $target = Join-Path $LicenseFolder "$($info.Id).LICENSE.txt"
        if (Test-Path -LiteralPath $target) { throw "The package $($info.Id) is used in more than one version; give all projects the same version." }
        [IO.File]::WriteAllText($target, $header + $mitText, $utf8)
    }
    foreach ($item in @(Get-ChildItem -LiteralPath $LicenseFolder -File | Sort-Object Name)) { $written[$item.Name] = (Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash }
    return [pscustomobject]@{ Files = $written; HostVersion = $runtime.Version }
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

# The folder of the SDK that builds (the command dotnet can be a link to it): "10.0.x [<root>\sdk]" of --list-sdks.
Push-Location -LiteralPath $RepositoryRoot
try { $sdkLine = @(& $dotnet.Source --list-sdks | Where-Object { "$_".StartsWith("$sdkVersion [") }) } finally { Pop-Location }
if ($sdkLine.Count -ne 1 -or $sdkLine[0] -notmatch '\[(.+)\\sdk\]\s*$') { throw "The folder of the .NET SDK $sdkVersion was not found." }
$sdkRoot = $Matches[1]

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
        # R7: every source file of the program (the folder of the service holds only .cs files, all of them are built).
        foreach ($sourceFile in (Get-SelfXProgramSourceFiles -PackageFolder $PackageFolder -Source $relative)) {
            $manifestSources[$sourceFile] = (Get-FileHash -LiteralPath (Join-Path $PackageFolder $sourceFile.Replace('/', '\')) -Algorithm SHA256).Hash
        }
        if ($definition.Folder) {
            # Only the library built from this repository: any other DLL in the publish output is third-party code (AGENTS.md 3.5).
            $others = @(Get-ChildItem -LiteralPath $publishFolder -Filter '*.dll' -File | Where-Object { $_.Name -ne $definition.Output })
            if ($others.Count -gt 0) { throw "$($definition.Project) needs other DLLs ($(($others.Name) -join ', ')); a library folder may hold only $($definition.Output)." }
            $targetFolder = Join-Path $OutputFolder $definition.Folder
            New-Item -ItemType Directory -Path $targetFolder -Force | Out-Null
            $target = Join-Path $targetFolder $definition.Output
            Copy-Item -LiteralPath $built -Destination $target -Force
            if ($definition.SlotCheck) { Test-SelfXSearchSlotOrder -DllPath $target }
            $manifestBinaries["$($definition.Folder)/$($definition.Output)"] = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash
            continue
        }
        if ($definition.Contents) {
            # No runtime in the program and none next to it: exactly the expected files inside, nothing but the program in the output folder.
            $problem = Get-SelfXBundleProblem -Info (Get-SelfXBundleInfo -Path $built) -ExpectedFiles $definition.Contents -MinimumRuntime $MinimumRuntime
            if ($problem) { throw "$($definition.Output) must not be shipped: $problem." }
            $extra = @(Get-ChildItem -LiteralPath $publishFolder -Recurse -File | Where-Object { $_.Name -ne $definition.Output })
            if ($extra.Count -gt 0) { throw "dotnet publish of $($definition.Project) wrote more than $($definition.Output): $(@($extra | Select-Object -First 5 -ExpandProperty Name) -join ', ')." }
            Write-Output "$($definition.Output): no .NET runtime inside, needs .NET $MinimumRuntime or a newer 10.0 patch on the device."
        }
        $outputPath = Join-Path $OutputFolder $definition.Output
        Copy-Item -LiteralPath $built -Destination $outputPath -Force
        $manifestBinaries[$definition.Output] = (Get-FileHash -LiteralPath $outputPath -Algorithm SHA256).Hash
    }
    # Licence texts of the third-party code, read from the packages that were just restored (before the cache is deleted).
    $lockFiles = @(Get-ChildItem -LiteralPath $ProjectsFolder -Recurse -Filter 'packages.lock.json' -File | Sort-Object FullName | ForEach-Object { $_.FullName })
    $licenses = Export-SelfXLicenseTexts -PackageCache $PackageCache -LicenseFolder (Join-Path $OutputFolder 'Licenses') -LockFiles $lockFiles -SdkRoot $sdkRoot
    Write-Output "Licence texts of the native .NET starter $($licenses.HostVersion) and of the packages in Bin\Licenses."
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
    Licenses        = $licenses.Files
    MinimumRuntime  = $MinimumRuntime
    HostVersion     = $licenses.HostVersion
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
        # Without PSModulePath (B7): a build started from PowerShell 7 must not hand that module path to Windows PowerShell.
        $rulesRun = Invoke-SelfXWindowsPowerShell -Path $windowsPowerShell -Arguments @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $rulesScript, '-PathList', $pathList, '-OutputFile', $policyPath, '-RuleNamePrefix', $rulePrefix)
        $rulesOutput = ($rulesRun.Output -join [Environment]::NewLine)
        $rulesExit = $rulesRun.ExitCode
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
