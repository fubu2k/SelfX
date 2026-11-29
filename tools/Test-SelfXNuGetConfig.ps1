<#
.SYNOPSIS
    Tests the check of the package source (SelfXNuGet.Common.ps1) and the NuGet settings of the repository.

.DESCRIPTION
    Isolated: works in a temporary folder with changed copies of NuGet.config, changes no repository file, needs no .NET SDK
    and no internet. Checks that the NuGet.config of the repository is accepted and that every change which would let a package
    from another source, without signature or from another signer through is refused. Checks that the NuGet audit is on and
    stops the build, that no project switches it off, and that nothing of the removed offline feed is left.
    Works in Windows PowerShell 5.1 and PowerShell 7.

.NOTES
    Name    : Test-SelfXNuGetConfig.ps1
    Package : tools
    Context : Build machine / CI (any user)
    Version : 3.1.0
    Exit code: 0 = all tests passed, 1 = at least one failed

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-28  fubu2k               Initial version (replaces Test-SelfXOfflineFeed.ps1; the offline feed was removed).
    3.1.0    2026-11-29  fubu2k               Owners Microsoft;ModelContextProtocol: exact value, an additional, a missing or a reordered owner is refused.
#>
$ErrorActionPreference = 'Stop'
$ScriptFolder = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepositoryRoot = Split-Path -Parent $ScriptFolder
. (Join-Path $ScriptFolder 'SelfXNuGet.Common.ps1')

$script:Failed = 0
function Assert {
    param([bool]$Condition, [string]$Name)
    if ($Condition) { Write-Host "  PASS $Name" } else { Write-Host "  FAIL $Name" -ForegroundColor Red; $script:Failed++ }
}
function Assert-Throws {
    param([scriptblock]$Code, [string]$Name, [string]$Pattern = '')
    $message = $null
    try { & $Code | Out-Null } catch { $message = $_.Exception.Message }
    Assert (($null -ne $message) -and ($Pattern -eq '' -or $message -match $Pattern)) $Name
}

$repositoryConfig = Join-Path $RepositoryRoot 'NuGet.config'
# Line ends do not matter for the test (Git may check the file out with CRLF or LF).
$original = [IO.File]::ReadAllText($repositoryConfig).Replace("`r`n", "`n")
$work = Join-Path ([IO.Path]::GetTempPath()) ('SelfX-NuGetTest-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $work | Out-Null
try {
    # A copy of the repository NuGet.config with one change; returns its path.
    $script:Counter = 0
    function New-Config {
        param([string]$Find, [string]$Replace)
        if ($Find -and -not $original.Contains($Find)) { throw "Test setup: '$Find' is not in NuGet.config." }
        $text = if ($Find) { $original.Replace($Find, $Replace) } else { $Replace }
        $script:Counter++
        $path = Join-Path $work ("NuGet{0}.config" -f $script:Counter)
        [IO.File]::WriteAllText($path, $text, (New-Object System.Text.UTF8Encoding($false)))
        return $path
    }

    Write-Host 'NuGet.config of the repository'
    $count = Test-SelfXNuGetConfig -Path $repositoryConfig
    Assert ($count -ge 1) "the repository NuGet.config is accepted ($count trusted certificates)"
    Assert ($original -match '<add key="signatureValidationMode" value="require" />') 'signatureValidationMode is require'
    Assert ($original -match '1F4B311D9ACC115C8DC8018B5A49E00FCE6DA8E2855F9F014CA6F34570BC482D') 'the current nuget.org repository certificate (valid until 2027-05-18) is trusted'
    Assert ($original -notmatch 'offline-feed|SelfXOffline') 'NuGet.config names no offline feed any more'

    Write-Host 'Refused configurations'
    $sourceLine = '<add key="nuget.org" value="https://api.nuget.org/v3/index.json" protocolVersion="3" />'
    $modeLine = '<add key="signatureValidationMode" value="require" />'
    $owners = '<owners>Microsoft;ModelContextProtocol</owners>'
    $cert = '1F4B311D9ACC115C8DC8018B5A49E00FCE6DA8E2855F9F014CA6F34570BC482D" hashAlgorithm="SHA256" allowUntrustedRoot="false"'
    Assert-Throws { Test-SelfXNuGetConfig -Path (Join-Path $work 'missing.config') } 'file missing' 'is missing'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Replace '<configuration><packageSources>') } 'not valid XML' 'not valid XML'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Replace '<?xml version="1.0"?><!DOCTYPE c [<!ENTITY x "y">]><configuration/>') } 'a DTD is refused' 'not valid XML'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Replace '<settings/>') } 'wrong root element' 'no element configuration'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find '<configuration>' -Replace '<configuration x="1">') } 'an attribute on the root is refused' 'no element configuration'
    # Sources
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find $sourceLine -Replace ($sourceLine + '<add key="other" value="https://example.org/v3/index.json" />')) } 'a second source is refused' '<packageSources> must contain exactly'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find $sourceLine -Replace '<add key="local" value="offline-feed" protocolVersion="3" />') } 'a local folder as source is refused' 'the package source must have'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find 'value="https://api.nuget.org/v3/index.json" protocolVersion' -Replace 'value="http://api.nuget.org/v3/index.json" protocolVersion') } 'http instead of https is refused' 'the package source must have value'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find "<packageSources>`n    <clear />" -Replace '<packageSources>') } 'sources of the user are not cleared' '<packageSources> must contain exactly'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find $sourceLine -Replace ($sourceLine + '<clear />')) } 'a <clear /> after the source is refused' '<packageSources> must contain exactly'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find '<package pattern="*" />' -Replace '<package pattern="Microsoft.*" />') } 'another package pattern is refused' 'the package pattern'
    # Signature mode: NuGet lets a later <clear /> or <add> undo the setting, so the section holds exactly this one line.
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find $modeLine -Replace '<add key="signatureValidationMode" value="accept" />') } 'signatureValidationMode accept is refused' 'signatureValidationMode must have value'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find $modeLine -Replace '<add key="signatureValidationMode" value="Require" />') } 'another spelling of require is refused' 'signatureValidationMode must have value'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find $modeLine -Replace '') } 'signatureValidationMode missing is refused' '<config> must contain exactly'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find $modeLine -Replace ($modeLine + '<clear />')) } 'a <clear /> after signatureValidationMode is refused' '<config> must contain exactly'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find $modeLine -Replace ($modeLine + '<add key="SignatureValidationMode" value="accept" />')) } 'a second mode in another spelling is refused' '<config> must contain exactly'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find $modeLine -Replace ($modeLine + '<add key="globalPackagesFolder" value="C:\cache" />')) } 'an own package folder is refused' '<config> must contain exactly'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find '</configuration>' -Replace '<config><add key="signatureValidationMode" value="accept" /></config></configuration>') } 'a second config section is refused' '<configuration> must contain exactly'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find "<config>`n    $modeLine`n  </config>" -Replace "<Config>$modeLine</Config>") } 'a section name in another spelling is refused' '<configuration> must contain exactly'
    # Other sections
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find "<fallbackPackageFolders>`n    <clear />" -Replace '<fallbackPackageFolders><clear /><add key="x" value="C:\packages" />') } 'a fallback folder is refused' '<fallbackPackageFolders> must contain exactly'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find '</configuration>' -Replace '<packageSourceCredentials><nuget.org><add key="Username" value="x" /></nuget.org></packageSourceCredentials></configuration>') } 'credentials are refused' '<configuration> must contain exactly'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find '</configuration>' -Replace '<disabledPackageSources><add key="nuget.org" value="true" /></disabledPackageSources></configuration>') } 'disabled sources are refused' '<configuration> must contain exactly'
    # Trusted signers
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find $owners -Replace '') } 'no owner restriction is refused' 'certificates, then <owners>'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find $owners -Replace '<owners>Microsoft;ModelContextProtocol;Contoso</owners>') } 'an additional owner is refused' 'owners Microsoft;ModelContextProtocol'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find $owners -Replace '<owners>Microsoft;Contoso</owners>') } 'another owner instead of ModelContextProtocol is refused' 'owners Microsoft;ModelContextProtocol'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find $owners -Replace '<owners>Microsoft</owners>') } 'Microsoft alone does not match (the SDK of SelfX.Assist.exe would not restore)' 'owners Microsoft;ModelContextProtocol'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find $owners -Replace '<owners>ModelContextProtocol;Microsoft</owners>') } 'another order of the owners is refused (exact value)' 'owners Microsoft;ModelContextProtocol'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find $owners -Replace '<owners>microsoft;modelcontextprotocol</owners>') } 'owners in lower case are refused' 'owners Microsoft;ModelContextProtocol'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find $owners -Replace ('<certificate fingerprint="AA" hashAlgorithm="SHA256" allowUntrustedRoot="false" />' + $owners)) } 'an invalid fingerprint is refused' 'not a SHA256 fingerprint'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find '1F4B311D9ACC115C8DC8018B5A49E00FCE6DA8E2855F9F014CA6F34570BC482D' -Replace '1f4b311d9acc115c8dc8018b5a49e00fce6da8e2855f9f014ca6f34570bc482d') } 'a fingerprint in lower case is refused' 'not a SHA256 fingerprint'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find $cert -Replace '1F4B311D9ACC115C8DC8018B5A49E00FCE6DA8E2855F9F014CA6F34570BC482D" hashAlgorithm="SHA256" allowUntrustedRoot="true"') } 'allowUntrustedRoot=true is refused' 'allowUntrustedRoot="false"'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find $cert -Replace '1F4B311D9ACC115C8DC8018B5A49E00FCE6DA8E2855F9F014CA6F34570BC482D" hashAlgorithm="SHA1" allowUntrustedRoot="false"') } 'a fingerprint other than SHA256 is refused' 'hashAlgorithm="SHA256"'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find $cert -Replace ($cert + ' extra="1"')) } 'an additional attribute of a certificate is refused' 'every certificate'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find '<trustedSigners>' -Replace '<trustedSigners><author name="x"><certificate fingerprint="1F4B311D9ACC115C8DC8018B5A49E00FCE6DA8E2855F9F014CA6F34570BC482D" hashAlgorithm="SHA256" allowUntrustedRoot="false" /></author>') } 'a trusted author is refused' '<trustedSigners> must contain exactly'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find "<trustedSigners>`n    <clear />" -Replace '<trustedSigners>') } 'trusted signers of the user are not cleared' '<trustedSigners> must contain exactly'
    Assert-Throws { Test-SelfXNuGetConfig -Path (New-Config -Find '</trustedSigners>' -Replace '<clear /></trustedSigners>') } 'a <clear /> after the trusted repository is refused' '<trustedSigners> must contain exactly'

    Write-Host 'Environment variables of the build'
    $saved = @{}
    foreach ($name in $script:SelfXUnsafeBuildVariables) { $saved[$name] = [Environment]::GetEnvironmentVariable($name, 'Process'); [Environment]::SetEnvironmentVariable($name, $null, 'Process') }
    try {
        Assert ((Get-SelfXUnsafeBuildVariable).Count -eq 0) 'no variable set: nothing is reported'
        foreach ($name in 'RestoreFallbackFolders', 'NUGET_FALLBACK_PACKAGES', 'RestoreSources', 'NoWarn', 'CustomAfterMicrosoftCommonTargets') {
            [Environment]::SetEnvironmentVariable($name, 'C:\x', 'Process')
            Assert ((Get-SelfXUnsafeBuildVariable) -contains $name) "$name is reported"
            [Environment]::SetEnvironmentVariable($name, $null, 'Process')
        }
        [Environment]::SetEnvironmentVariable('restorefallbackfolders', 'C:\x', 'Process')
        Assert ((Get-SelfXUnsafeBuildVariable).Count -eq 1) 'a name in other letter case is reported'
        [Environment]::SetEnvironmentVariable('restorefallbackfolders', $null, 'Process')
        [Environment]::SetEnvironmentVariable('NUGET_CERT_REVOCATION_MODE', 'offline', 'Process')
        Assert ((Get-SelfXUnsafeBuildVariable) -contains 'NUGET_CERT_REVOCATION_MODE') 'an offline revocation mode is reported'
        [Environment]::SetEnvironmentVariable('NUGET_CERT_REVOCATION_MODE', $null, 'Process')
        [Environment]::SetEnvironmentVariable('SELFX_UNRELATED', 'x', 'Process')
        Assert ((Get-SelfXUnsafeBuildVariable).Count -eq 0) 'an unrelated variable is not reported'
        [Environment]::SetEnvironmentVariable('SELFX_UNRELATED', $null, 'Process')
    }
    finally { foreach ($name in $saved.Keys) { [Environment]::SetEnvironmentVariable($name, $saved[$name], 'Process') } }
    $buildText = Get-Content -LiteralPath (Join-Path $ScriptFolder 'Build-SelfXBinaries.ps1') -Raw
    Assert ($buildText -match 'Get-SelfXUnsafeBuildVariable' -and $buildText -match 'would bypass NuGet.config') 'Build-SelfXBinaries.ps1 stops when such a variable is set'

    Write-Host 'Audit and projects'
    $props = Get-Content -LiteralPath (Join-Path $RepositoryRoot 'SelfX Service\Service\Projects\Directory.Build.props') -Raw
    Assert ($props -match '<NuGetAudit>true</NuGetAudit>') 'NuGetAudit is on'
    Assert ($props -match '<NuGetAuditMode>all</NuGetAuditMode>') 'the audit also checks transitive packages'
    foreach ($code in 'NU1901', 'NU1902', 'NU1903', 'NU1904', 'NU1905') { Assert ($props -match "<WarningsAsErrors>[^<]*$code") "$code stops the build" }
    Assert ($props -match '<DisableTransitiveFrameworkReferenceDownloads>true</DisableTransitiveFrameworkReferenceDownloads>') 'runtime packs of unused frameworks are not requested'
    foreach ($project in Get-ChildItem -LiteralPath (Join-Path $RepositoryRoot 'SelfX Service\Service\Projects') -Recurse -Filter '*.csproj') {
        $text = Get-Content -LiteralPath $project.FullName -Raw
        Assert ($text -notmatch '<NuGetAudit>\s*false|<NoWarn>[^<]*NU19|RestoreSources|RestoreAdditionalProjectSources|RestoreFallbackFolders') "$($project.Name): no setting that switches off the audit or adds a package source"
        if ($text -match 'PackageReference') { Assert ($text -match '<RestoreLockedMode>true</RestoreLockedMode>') "$($project.Name): packages are restored in locked mode" }
    }

    Write-Host 'Build script'
    $build = Get-Content -LiteralPath (Join-Path $ScriptFolder 'Build-SelfXBinaries.ps1') -Raw
    Assert ($build -match 'Test-SelfXNuGetConfig') 'Build-SelfXBinaries.ps1 checks NuGet.config before the build'
    Assert ($build -match 'RestoreConfigFile=\$NuGetConfig') 'Build-SelfXBinaries.ps1 passes the NuGet.config of the repository'
    Assert ($build -match 'NUGET_PACKAGES = \$PackageCache') 'Build-SelfXBinaries.ps1 restores into a fresh package cache'

    Write-Host 'No remains of the offline feed'
    Assert (-not (Test-Path -LiteralPath (Join-Path $RepositoryRoot 'offline-feed'))) 'the folder offline-feed is gone'
    foreach ($name in 'Export-SelfXOfflineFeed.ps1', 'SelfXOfflineFeed.Common.ps1', 'Test-SelfXOfflineFeed.ps1') {
        Assert (-not (Test-Path -LiteralPath (Join-Path $ScriptFolder $name))) "tools\$name is gone"
    }
    $gitignore = Get-Content -LiteralPath (Join-Path $RepositoryRoot '.gitignore') -Raw
    Assert ($gitignore -match '(?m)^/\.nuget-cache/') 'the package cache of the build is excluded from Git'
}
finally { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }

if ($script:Failed -gt 0) { Write-Host "$script:Failed test(s) failed." -ForegroundColor Red; exit 1 }
Write-Host 'All tests passed.'
exit 0
