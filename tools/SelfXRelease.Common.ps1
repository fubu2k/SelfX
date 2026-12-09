<#
.SYNOPSIS
    Shared functions of the release build: release notes from the changelog, the payload archive, the checksum file and their checks.

.DESCRIPTION
    Dot-sourced by tools\New-SelfXIntuneWin.ps1 (payload archive), by .github\workflows\release.yml (notes, checksums, checks) and by
    tools\Test-SelfXRelease.ps1. The file only defines functions; it changes nothing when it is dot-sourced.

    Release files (Get-SelfXReleaseFileNames), all in one folder, named after the version of Version.txt:
      SelfX-Service-<version>.intunewin          the Intune package with the default configuration
      SelfX-Service-<version>.Detection.ps1      its detection script (with the digests)
      SelfX-Service-<version>-payload.zip        programs, code and default configuration of the package plus the package tools
      SelfX-Service-<version>.sbom.cdx.json      bill of materials
      SelfX-Service-<version>-admx.zip           administrative templates (SelfX.admx, en-US\SelfX.adml, de-DE\SelfX.adml) for group policy and Intune,
                                                 with LICENSE.md
      SHA256SUMS.txt                             SHA-256 of all other files

    The payload archive (New-SelfXPayloadArchive) is the package folder exactly as it is packed into the .intunewin (Install.ps1,
    Uninstall.ps1, Detection.ps1, Bin\, App\ with SelfX.Code.json and the licence texts in App\Licenses, Config\ with SelfX.Config.json and the default configuration,
    Service\*.cs) plus tools\ (the package assistant and the scripts it calls), LICENSE.md, NOTICE.md, NOTICE.en.md and THIRD-PARTY-NOTICES.txt. The set of
    tool files is a fixed list in this file; a new file of the assistant has to be added here, the test fails until it is. The archive
    is reproducible: entries in ordinal order of their names, a fixed time stamp, names with '/'. A link, a name outside the allowed
    characters or two entries with the same name stops the build (fail closed).

    The release notes (New-SelfXReleaseNotes) are short, so the files are near the top of the release page: the fixed block "Needed on the
    device", the table "Downloads", the steps "Before you update" of the version from CHANGELOG.en.md, "What changed" (the topics of the section
    and a link to both changelogs at the tag; Get-SelfXChangelogDigest) and the fixed block "How to verify". A changelog without that section is
    an error (Get-SelfXChangelogSection), so a release without notes cannot be created.

    The checksum file (New-SelfXChecksumFile, Get-SelfXChecksumProblems) has one line "<sha256 in lower case>  <file name>" per file in
    UTF-8 without BOM and LF; lines that start with '#' are comments. The check lists every difference: a changed, a missing or an
    additional file, a line in the wrong format, a name twice.

.NOTES
    Name    : SelfXRelease.Common.ps1
    Package : tools
    Context : Build machine / CI (any user; not installed, not shipped)
    Version : 3.1.9
    Works in Windows PowerShell 5.1 and PowerShell 7.

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               Initial version: release notes from CHANGELOG.en.md, payload archive, checksum file
    3.1.1    2026-11-27  fubu2k               tools\Start-SelfXPackageWizard.cmd (window of the package wizard) in the payload archive
    3.1.2    2026-11-28  fubu2k               tools\Intune (detection script of Intune Remediations, sample data collection rule) in the payload archive
    3.1.3    2026-12-01  fubu2k               THIRD-PARTY-NOTICES.txt (root of the repository) in the payload archive
    3.1.4    2026-12-04  fubu2k               R4: release file SelfX-Service-<version>-policy.zip with the administrative templates of tools\Policy
                                              (New-SelfXPolicyArchive, Get-SelfXPolicyArchiveProblems: exactly the three files); tools\Policy also in the
                                              payload archive; the notes name the file
    3.1.5    2026-12-05  fubu2k               The nine licence texts in App/Licenses are required files of the payload archive ($script:SelfXPayloadLicenseFiles):
                                              the build stops and the check of an archive reports a missing one
    3.1.6    2026-12-05  fubu2k               The release file with the administrative templates also holds LICENSE.md of the repository root
                                              ($script:SelfXPolicyArchiveRootFiles); a missing LICENSE.md stops the build, the check reports it
    3.1.7    2026-12-09  fubu2k               The notes start with what the device needs: the .NET 10 runtime (minimum version) and PowerShell 7
    3.1.8    2026-12-09  fubu2k               The release file with the administrative templates is SelfX-Service-<version>-admx.zip (was -policy.zip)
    3.1.9    2026-12-09  fubu2k               Shorter notes: downloads near the top, only "Before you update" and the topics of the version, a link to the
                                              changelogs at the tag for the details (Get-SelfXChangelogDigest)
#>

# A release version: <major>.<minor>.<patch> (the release workflow checks the tag against Version.txt with the same rule).
$script:SelfXReleaseVersionPattern = '^[0-9]+\.[0-9]+\.[0-9]+\z'
# The oldest patch of the .NET 10 runtime that the programs accept (Test-DotNetRuntime.ps1 compares it with the build).
$script:SelfXReleaseMinimumRuntime = '10.0.16'
# A file name in the release folder.
$script:SelfXReleaseNamePattern = '^[A-Za-z0-9][A-Za-z0-9._-]*\z'
# A name in the payload archive: plain relative names with '/', never '.' or '..' as a segment (same rule as the lists of the package).
$script:SelfXPayloadNamePattern = '^[A-Za-z0-9_][A-Za-z0-9_ .()\-]*(/[A-Za-z0-9_][A-Za-z0-9_ .()\-]*)*\z'
# Fixed time stamp of all entries (the earliest time a zip file can store), so the same contents give the same archive.
$script:SelfXPayloadTime = New-Object System.DateTimeOffset(1980, 1, 1, 0, 0, 0, [TimeSpan]::Zero)
# Longest text of a GitHub release description is 125000 characters.
$script:SelfXReleaseNotesLimit = 120000

# The scripts of the package assistant and the tools it calls (taken from the repository, not from the package folder).
$script:SelfXPayloadToolFiles = @(
    'tools/Get-SelfXAsrEvents.ps1', 'tools/New-SelfXAppLockerRules.ps1', 'tools/New-SelfXIntuneWin.ps1', 'tools/New-SelfXPackage.ps1',
    'tools/New-SelfXWdacPolicy.ps1', 'tools/SelfXPackage.Common.ps1', 'tools/SelfXPublisherRules.ps1', 'tools/SelfXRelease.Common.ps1',
    'tools/SelfXSigning.ps1', 'tools/Start-SelfXPackageWizard.cmd'
)
# Every file below these folders of the repository is part of the payload.
$script:SelfXPayloadToolFolders = @('tools/Wizard', 'tools/Intune', 'tools/Policy')
# R4: the files of the release file with the administrative templates (folder tools\Policy, names inside the archive).
$script:SelfXPolicyArchiveFiles = @('SelfX.admx', 'de-DE/SelfX.adml', 'en-US/SelfX.adml')
# The licence of SelfX Service from the repository root, at the top of the same release file (the templates are code of SelfX).
$script:SelfXPolicyArchiveRootFiles = @('LICENSE.md')
# Files of the repository root.
$script:SelfXPayloadRootFiles = @('LICENSE.md', 'NOTICE.md', 'NOTICE.en.md', 'THIRD-PARTY-NOTICES.txt')
# The licence texts that the package installs (App/Licenses; the same names as $script:SelfXLicenseFileNames in SelfXPackage.Common.ps1,
# Test-SelfXRelease.ps1 compares both lists). The package wizard builds no package from a payload without them.
$script:SelfXPayloadLicenseFiles = @(
    'App/Licenses/LICENSE.md', 'App/Licenses/NOTICE.en.md', 'App/Licenses/NOTICE.md', 'App/Licenses/THIRD-PARTY-NOTICES.txt',
    'App/Licenses/System.Diagnostics.EventLog.LICENSE.txt', 'App/Licenses/System.ServiceProcess.ServiceController.LICENSE.txt',
    'App/Licenses/dotnet-runtime.LICENSE.TXT', 'App/Licenses/dotnet-runtime.THIRD-PARTY-NOTICES.TXT', 'App/Licenses/dotnet-library.LICENSE.txt'
)
# Files that must be in the payload besides the tool files and the root files.
$script:SelfXPayloadRequired = @(
    'Install.ps1', 'Uninstall.ps1', 'Detection.ps1', 'Bin/SelfX.Binaries.json', 'Bin/SelfXService.exe', 'Bin/SelfX.exe',
    'App/SelfX.Code.json', 'Config/SelfX.Config.json', 'Config/Tool_Config.xml', 'Config/Issues_List.xml',
    'tools/Wizard/SelfXWizard.ps1', 'tools/Wizard/Wizard.de.xml', 'tools/Wizard/Wizard.en.xml',
    'tools/Intune/Detect-SelfXHealth.ps1', 'tools/Intune/SelfX-Inventory-DCR.json'
) + $script:SelfXPayloadLicenseFiles
# The names at the top of the archive: the package folder as it is packed, tools and the files of the root.
$script:SelfXPayloadTopLevel = @(
    'Install.ps1', 'Uninstall.ps1', 'Detection.ps1', 'README.md', 'README.en.md', 'Bin', 'App', 'Config', 'Service', 'tools',
    'LICENSE.md', 'NOTICE.md', 'NOTICE.en.md', 'THIRD-PARTY-NOTICES.txt'
)

function Get-SelfXReleaseFileNames {
    # The six files of a release (all in one folder). Throws for a version that is not <major>.<minor>.<patch>.
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Version)
    if ($Version -notmatch $script:SelfXReleaseVersionPattern) { throw "Invalid version '$Version' (expected <major>.<minor>.<patch>)." }
    return [ordered]@{
        Package   = "SelfX-Service-$Version.intunewin"
        Detection = "SelfX-Service-$Version.Detection.ps1"
        Payload   = "SelfX-Service-$Version-payload.zip"
        Sbom      = "SelfX-Service-$Version.sbom.cdx.json"
        Policy    = "SelfX-Service-$Version-admx.zip"
        Checksums = 'SHA256SUMS.txt'
    }
}

# ------------------------------------------------------------------------------------------------ release notes

function Get-SelfXChangelogSection {
    # The text of the section "## <version> ..." of the changelog (without the heading, without blank lines at the start and the end),
    # up to the next heading of level 2. A heading counts only outside of code fences. Throws when the section is missing, exists twice
    # or is empty (a release without notes is not created). "## Unreleased" is no version.
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Version
    )
    if ($Version -notmatch $script:SelfXReleaseVersionPattern) { throw "Invalid version '$Version' (expected <major>.<minor>.<patch>)." }
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "The changelog is missing: $Path" }
    $name = Split-Path -Leaf $Path
    $lines = @([IO.File]::ReadAllText($Path) -split '\r?\n')
    $versionHeading = '^##[ \t]+' + [regex]::Escape($Version) + '(?:[ \t].*)?$'
    $headings = New-Object System.Collections.Generic.List[int]
    $matching = New-Object System.Collections.Generic.List[int]
    $fence = $false
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^[ \t]*(```|~~~)') { $fence = -not $fence; continue }
        if ($fence) { continue }
        if ($lines[$i] -match '^##[ \t]') {
            $headings.Add($i)
            if ($lines[$i] -match $versionHeading) { $matching.Add($i) }
        }
    }
    if ($matching.Count -eq 0) { throw "$name has no section '## $Version'. Add the notes of the release (rename '## Unreleased' to the version) before the tag is set." }
    if ($matching.Count -gt 1) { throw "$name has more than one section '## $Version'." }
    $start = $matching[0]
    $end = $lines.Count
    foreach ($index in $headings) { if ($index -gt $start) { $end = $index; break } }
    $body = New-Object System.Collections.Generic.List[string]
    for ($i = $start + 1; $i -lt $end; $i++) { $body.Add($lines[$i].TrimEnd()) }
    while ($body.Count -gt 0 -and $body[0].Trim().Length -eq 0) { $body.RemoveAt(0) }
    while ($body.Count -gt 0 -and $body[$body.Count - 1].Trim().Length -eq 0) { $body.RemoveAt($body.Count - 1) }
    if ($body.Count -eq 0) { throw "The section '## $Version' of $name is empty." }
    return ($body -join "`n")
}

function Get-SelfXChangelogDigest {
    # Shortens the section of a version for the release notes. Returns the lines below every "### Before you update" (without that
    # heading) and the names of the other subheadings of level 3, in their order. Code fences are kept as they are; a heading inside one
    # does not count. A section without a subheading of level 3 is returned whole as Before (Topics empty, Subheadings 0), so nothing gets lost.
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Section)
    $lines = @($Section -split '\r?\n')
    $before = New-Object System.Collections.Generic.List[string]
    $topics = New-Object System.Collections.Generic.List[string]
    $fence = $false
    $inBefore = $false
    $subheadings = 0
    foreach ($line in $lines) {
        if ($line -match '^[ \t]*(```|~~~)') { $fence = -not $fence }
        elseif (-not $fence -and $line -match '^###[ \t]+(.+?)[ \t]*$') {
            $subheadings++
            $title = $Matches[1]
            $inBefore = ($title -eq 'Before you update')
            if (-not $inBefore -and -not $topics.Contains($title)) { $topics.Add($title) }
            continue
        }
        if ($inBefore) { $before.Add($line) }
    }
    if ($subheadings -eq 0) { return [pscustomobject]@{ Before = $Section.Trim(); Topics = @(); Subheadings = 0 } }
    return [pscustomobject]@{ Before = (($before -join "`n").Trim()); Topics = @($topics); Subheadings = $subheadings }
}

function New-SelfXReleaseNotes {
    # The description of the release, short so the files are near the top of the release page:
    #   "Needed on the device", the table "Downloads", the steps "Before you update" of the version (from CHANGELOG.en.md),
    #   "What changed" (the topics of the section and a link to both changelogs at the tag) and "How to verify".
    # The full text of the version stays in the changelog. Attested = $true adds the verification of the build provenance of the payload archive.
    param(
        [Parameter(Mandatory = $true)][string]$ChangelogPath,
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Version,
        [Parameter(Mandatory = $true)][string]$Repository,
        [bool]$Attested = $true
    )
    if ($Repository -notmatch '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+\z') { throw "Invalid repository name '$Repository' (expected <owner>/<name>)." }
    $section = Get-SelfXChangelogSection -Path $ChangelogPath -Version $Version
    $digest = Get-SelfXChangelogDigest -Section $section
    $names = Get-SelfXReleaseFileNames -Version $Version
    $downloads = @'
## Downloads

| File | What it is |
| --- | --- |
| `{PAYLOAD}` | Programs, code and default configuration plus the package tools, to configure and package SelfX for your company. |
| `{PACKAGE}` | Intune Win32 app with the default configuration, for tests. |
| `{DETECTION}` | Detection script for that package. Upload this file to Intune, not the copy in the repository. |
| `{POLICY}` | Administrative templates (`SelfX.admx`, `en-US\SelfX.adml`, `de-DE\SelfX.adml`) for group policy and Intune, with `LICENSE.md`. |
| `{SBOM}` | Software bill of materials (CycloneDX 1.5). |
| `{CHECKSUMS}` | SHA-256 of all other files. Check the files before you use them (see *How to verify*). |
'@
    $verify = @'
## How to verify

Download all files into one folder and run this in PowerShell in that folder:

```powershell
Get-Content -LiteralPath .\SHA256SUMS.txt | ForEach-Object {
    if ($_ -match '^([0-9a-f]{64})  (\S+)$') {
        $hash = (Get-FileHash -LiteralPath $Matches[2] -Algorithm SHA256).Hash.ToLowerInvariant()
        '{0}  {1}' -f $(if ($hash -eq $Matches[1]) { 'OK    ' } else { 'FAILED' }), $Matches[2]
    }
}
```

Every line must start with `OK`. A line with `FAILED` or an error means the file was changed or is incomplete: do not use it.
{ATTESTATION}
The release workflow published this release only after all tests of the CI had passed for the tagged commit and the files had been checked against `SHA256SUMS.txt`.
'@
    $attestation = ''
    if ($Attested) {
        $attestation = "`nBuild provenance of the payload archive (needs the GitHub CLI):`n`n``````powershell`ngh attestation verify .\{PAYLOAD} --repo {REPOSITORY}`n```````n"
    }
    $verify = $verify.Replace('{ATTESTATION}', $attestation)
    $changelogLinks = "[CHANGELOG.en.md](https://github.com/$Repository/blob/v$Version/CHANGELOG.en.md) (English), [CHANGELOG.md](https://github.com/$Repository/blob/v$Version/CHANGELOG.md) (German)"
    $parts = New-Object System.Collections.Generic.List[string]
    $parts.Add("## Needed on the device`n`n- .NET 10 runtime (x64), $($script:SelfXReleaseMinimumRuntime) or a newer 10.0 patch, machine-wide. It is not part of this release: install it first (docs/Installation.md). Without it the installation changes nothing and ends with 1618.`n- PowerShell 7 (x64), machine-wide.")
    $parts.Add($downloads)
    if ($digest.Before.Length -gt 0) {
        $heading = $(if ($digest.Subheadings -gt 0) { '## Before you update' } else { '## Changes' })
        # Relative links of the changelog point to files of the repository; on the release page they need the full address at the tag.
        $before = [regex]::Replace($digest.Before, '\]\((?![A-Za-z][A-Za-z0-9+.-]*:|#)([^)\s]+)\)', { param($m) '](https://github.com/' + $Repository + '/blob/v' + $Version + '/' + $m.Groups[1].Value + ')' })
        $parts.Add("$heading`n`n$before")
    }
    $changed = "## What changed`n`n"
    if ($digest.Topics.Count -gt 0) { $changed += (($digest.Topics | ForEach-Object { "- $_" }) -join "`n") + "`n`n" }
    $changed += "All details of $Version, also what was not tried on a device: $changelogLinks."
    $parts.Add($changed)
    $parts.Add($verify)
    $notes = (($parts | ForEach-Object { ($_ -replace '\r?\n', "`n").Trim() }) -join "`n`n") + "`n"
    $notes = $notes.Replace('{PACKAGE}', $names.Package).Replace('{DETECTION}', $names.Detection).Replace('{PAYLOAD}', $names.Payload)
    $notes = $notes.Replace('{SBOM}', $names.Sbom).Replace('{POLICY}', $names.Policy).Replace('{CHECKSUMS}', $names.Checksums).Replace('{REPOSITORY}', $Repository)
    if ($notes.Length -gt $script:SelfXReleaseNotesLimit) { throw "The release notes have $($notes.Length) characters; GitHub allows at most 125000." }
    return $notes
}

# ------------------------------------------------------------------------------------------------ payload archive

function Get-SelfXPayloadEntries {
    # The entries of the payload archive: name (relative, '/') -> path of the file. Package folder (Stage), then the tool files and
    # the files of the root from the repository. Throws for a link, a name outside the allowed characters, a name twice and a missing
    # required file (fail closed). The result is sorted by name (ordinal).
    param(
        [Parameter(Mandatory = $true)][string]$Stage,
        [Parameter(Mandatory = $true)][string]$RepositoryRoot
    )
    $map = @{}
    $add = {
        param([string]$Name, [string]$Path)
        if ($Name -notmatch $script:SelfXPayloadNamePattern -or $Name -match '(^|/)\.\.?(/|$)') { throw "The name '$Name' is not allowed in the payload archive." }
        if ($map.ContainsKey($Name.ToLowerInvariant())) { throw "The name '$Name' is in the payload archive twice." }
        $map[$Name.ToLowerInvariant()] = [pscustomobject]@{ Name = $Name; Path = $Path }
    }
    $walk = {
        param([string]$Root, [string]$Prefix)
        $rootFull = (Get-Item -LiteralPath $Root -Force).FullName.TrimEnd('\', '/')
        foreach ($item in @(Get-ChildItem -LiteralPath $rootFull -Recurse -Force)) {
            if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "A link is not allowed in the payload: $($item.FullName.Substring($rootFull.Length + 1))" }
            if ($item.PSIsContainer) { continue }
            $relative = $item.FullName.Substring($rootFull.Length + 1).Replace('\', '/')
            & $add ($Prefix + $relative) $item.FullName
        }
    }
    if (-not (Test-Path -LiteralPath $Stage -PathType Container)) { throw "The package folder is missing: $Stage" }
    & $walk $Stage ''
    foreach ($entry in @($map.Values)) {
        $top = $entry.Name.Split('/')[0]
        if ($top -notin $script:SelfXPayloadTopLevel) { throw "The package folder has '$top' at the top, which is not part of the payload layout. Add it to SelfXPayloadTopLevel in tools\SelfXRelease.Common.ps1 if it belongs there." }
        if ($top -eq 'tools' -or $entry.Name -in $script:SelfXPayloadRootFiles) { throw "The package folder must not contain '$($entry.Name)' (the payload adds it from the repository)." }
    }
    foreach ($relative in @($script:SelfXPayloadToolFiles) + @($script:SelfXPayloadRootFiles)) {
        $path = [IO.Path]::Combine($RepositoryRoot, $relative.Replace('/', [string][IO.Path]::DirectorySeparatorChar))
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "The file '$relative' of the repository is missing." }
        if ((Get-Item -LiteralPath $path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "A link is not allowed in the payload: $relative" }
        & $add $relative $path
    }
    foreach ($folder in $script:SelfXPayloadToolFolders) {
        $path = [IO.Path]::Combine($RepositoryRoot, $folder.Replace('/', [string][IO.Path]::DirectorySeparatorChar))
        if (-not (Test-Path -LiteralPath $path -PathType Container)) { throw "The folder '$folder' of the repository is missing." }
        & $walk $path ($folder + '/')
    }
    $missing = @($script:SelfXPayloadRequired | Where-Object { -not $map.ContainsKey($_.ToLowerInvariant()) })
    if ($missing.Count -gt 0) { throw "The payload misses required files: $($missing -join ', ')." }
    $names = @($map.Values | ForEach-Object { $_.Name })
    [Array]::Sort($names, [StringComparer]::Ordinal)
    return @($names | ForEach-Object { $map[$_.ToLowerInvariant()] })
}

function New-SelfXPayloadArchive {
    # Writes the payload archive Target (replaces an existing file). The file is written next to Target and renamed at the end, so
    # an error leaves no incomplete archive.
    param(
        [Parameter(Mandatory = $true)][string]$Stage,
        [Parameter(Mandatory = $true)][string]$RepositoryRoot,
        [Parameter(Mandatory = $true)][string]$Target
    )
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $entries = @(Get-SelfXPayloadEntries -Stage $Stage -RepositoryRoot $RepositoryRoot)
    $targetFull = [IO.Path]::GetFullPath($Target)
    $folder = Split-Path -Parent $targetFull
    if (-not (Test-Path -LiteralPath $folder -PathType Container)) { throw "The folder of the payload archive is missing: $folder" }
    $temp = $targetFull + '.tmp'
    try {
        $stream = [IO.File]::Open($temp, [IO.FileMode]::Create, [IO.FileAccess]::Write, [IO.FileShare]::None)
        $zip = New-Object System.IO.Compression.ZipArchive($stream, [IO.Compression.ZipArchiveMode]::Create, $false)
        try {
            foreach ($entry in $entries) {
                $zipEntry = $zip.CreateEntry($entry.Name, [IO.Compression.CompressionLevel]::Optimal)
                $zipEntry.LastWriteTime = $script:SelfXPayloadTime
                $out = $zipEntry.Open()
                try {
                    $in = [IO.File]::OpenRead($entry.Path)
                    try { $in.CopyTo($out) } finally { $in.Dispose() }
                } finally { $out.Dispose() }
            }
        } finally { $zip.Dispose() }
        Move-Item -LiteralPath $temp -Destination $targetFull -Force
    } catch {
        Remove-Item -LiteralPath $temp -Force -ErrorAction SilentlyContinue
        throw
    }
    return $entries.Count
}

function New-SelfXPolicyArchive {
    # R4: writes the release file with the administrative templates (Target, replaces an existing file): exactly the files of
    # SelfXPolicyArchiveFiles from tools\Policy of the repository and of SelfXPolicyArchiveRootFiles from the repository root (LICENSE.md),
    # in ordinal order, with the fixed time stamp of the payload. A missing file or a link stops it (fail closed). Written next to Target
    # and renamed at the end.
    param(
        [Parameter(Mandatory = $true)][string]$RepositoryRoot,
        [Parameter(Mandatory = $true)][string]$Target
    )
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $names = @($script:SelfXPolicyArchiveFiles)
    [Array]::Sort($names, [StringComparer]::Ordinal)
    $found = New-Object System.Collections.Generic.List[object]
    foreach ($name in $names) {
        $path = [IO.Path]::Combine($RepositoryRoot, 'tools', 'Policy', $name.Replace('/', [string][IO.Path]::DirectorySeparatorChar))
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "The file 'tools/Policy/$name' of the repository is missing." }
        if ((Get-Item -LiteralPath $path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "A link is not allowed: tools/Policy/$name" }
        $found.Add([pscustomobject]@{ Name = $name; Path = $path })
    }
    foreach ($name in $script:SelfXPolicyArchiveRootFiles) {
        $path = [IO.Path]::Combine($RepositoryRoot, $name)
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "The file '$name' of the repository is missing." }
        if ((Get-Item -LiteralPath $path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "A link is not allowed: $name" }
        $found.Add([pscustomobject]@{ Name = $name; Path = $path })
    }
    $allNames = @($found | ForEach-Object { $_.Name })
    [Array]::Sort($allNames, [StringComparer]::Ordinal)
    $entries = foreach ($name in $allNames) { $found | Where-Object { $_.Name -ceq $name } }
    $targetFull = [IO.Path]::GetFullPath($Target)
    $temp = $targetFull + '.tmp'
    try {
        $stream = [IO.File]::Open($temp, [IO.FileMode]::Create, [IO.FileAccess]::Write, [IO.FileShare]::None)
        $zip = New-Object System.IO.Compression.ZipArchive($stream, [IO.Compression.ZipArchiveMode]::Create, $false)
        try {
            foreach ($entry in $entries) {
                $zipEntry = $zip.CreateEntry($entry.Name, [IO.Compression.CompressionLevel]::Optimal)
                $zipEntry.LastWriteTime = $script:SelfXPayloadTime
                $out = $zipEntry.Open()
                try {
                    $in = [IO.File]::OpenRead($entry.Path)
                    try { $in.CopyTo($out) } finally { $in.Dispose() }
                } finally { $out.Dispose() }
            }
        } finally { $zip.Dispose() }
        Move-Item -LiteralPath $temp -Destination $targetFull -Force
    } catch {
        Remove-Item -LiteralPath $temp -Force -ErrorAction SilentlyContinue
        throw
    }
    return @($entries).Count
}

function Get-SelfXPolicyArchiveProblems {
    # R4: checks the release file with the administrative templates: exactly the files of SelfXPolicyArchiveFiles and
    # SelfXPolicyArchiveRootFiles (LICENSE.md), no folder entry, no other name. Returns the list of problems (empty = fine).
    param([Parameter(Mandatory = $true)][string]$Path)
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $problems = New-Object System.Collections.Generic.List[string]
    try { $zip = [IO.Compression.ZipFile]::OpenRead($Path) }
    catch { return @("The archive of the administrative templates cannot be read: $($_.Exception.Message)") }
    try {
        $names = @($zip.Entries | ForEach-Object { $_.FullName })
        $expected = @($script:SelfXPolicyArchiveFiles) + @($script:SelfXPolicyArchiveRootFiles)
        foreach ($name in $names) { if ($name -cnotin $expected) { $problems.Add("Not an administrative template: '$name'.") } }
        foreach ($name in $expected) { if (@($names | Where-Object { $_ -ceq $name }).Count -ne 1) { $problems.Add("Missing or twice: '$name'.") } }
    } finally { $zip.Dispose() }
    return $problems.ToArray()
}

function Get-SelfXPayloadArchiveProblems {
    # Checks a payload archive and returns the list of problems (empty = fine): unreadable file, a name outside the allowed
    # characters, a name twice, a folder entry, a name at the top that is not part of the layout, a missing required file, a file
    # in tools\ that is not on the list of the assistant.
    param([Parameter(Mandatory = $true)][string]$Path)
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $problems = New-Object System.Collections.Generic.List[string]
    try { $zip = [IO.Compression.ZipFile]::OpenRead($Path) }
    catch { return @("The payload archive cannot be read: $($_.Exception.Message)") }
    try {
        $seen = @{}
        foreach ($entry in $zip.Entries) {
            $name = $entry.FullName
            if ($name.EndsWith('/')) { $problems.Add("Folder entry '$name'."); continue }
            if ($name -notmatch $script:SelfXPayloadNamePattern -or $name -match '(^|/)\.\.?(/|$)') { $problems.Add("Name not allowed: '$name'."); continue }
            if ($seen.ContainsKey($name.ToLowerInvariant())) { $problems.Add("Name twice: '$name'."); continue }
            $seen[$name.ToLowerInvariant()] = $true
            $top = $name.Split('/')[0]
            if ($top -notin $script:SelfXPayloadTopLevel) { $problems.Add("Not part of the layout: '$name'."); continue }
            if ($top -eq 'tools' -and $name -notin $script:SelfXPayloadToolFiles) {
                $inFolder = $false
                foreach ($folder in $script:SelfXPayloadToolFolders) { if ($name.StartsWith($folder + '/')) { $inFolder = $true } }
                if (-not $inFolder) { $problems.Add("Not on the list of the assistant: '$name'.") }
            }
        }
        $required = @($script:SelfXPayloadRequired) + @($script:SelfXPayloadToolFiles) + @($script:SelfXPayloadRootFiles)
        foreach ($name in $required) { if (-not $seen.ContainsKey($name.ToLowerInvariant())) { $problems.Add("Missing: '$name'.") } }
    } finally { $zip.Dispose() }
    return $problems.ToArray()
}

# ------------------------------------------------------------------------------------------------ checksum file

function New-SelfXChecksumFile {
    # Writes SHA256SUMS.txt into Folder: one line "<sha256>  <name>" for every file of the folder (sorted by name, ordinal), then the
    # comment lines. Throws for a subfolder, a link, a name outside the allowed characters and an empty folder (fail closed).
    param(
        [Parameter(Mandatory = $true)][string]$Folder,
        [string[]]$Comment = @()
    )
    if (-not (Test-Path -LiteralPath $Folder -PathType Container)) { throw "The folder is missing: $Folder" }
    $root = (Get-Item -LiteralPath $Folder -Force).FullName
    $files = @{}
    foreach ($item in @(Get-ChildItem -LiteralPath $root -Force)) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "A link is not allowed in the release folder: $($item.Name)" }
        if ($item.PSIsContainer) { throw "A folder is not allowed in the release folder: $($item.Name)" }
        if ($item.Name -eq 'SHA256SUMS.txt') { continue }
        if ($item.Name -notmatch $script:SelfXReleaseNamePattern) { throw "The file name '$($item.Name)' is not allowed in the release folder." }
        $files[$item.Name] = $item.FullName
    }
    if ($files.Count -eq 0) { throw "The release folder has no files: $Folder" }
    $names = @($files.Keys)
    [Array]::Sort($names, [StringComparer]::Ordinal)
    $lines = New-Object System.Collections.Generic.List[string]
    foreach ($name in $names) {
        $lines.Add(('{0}  {1}' -f (Get-FileHash -LiteralPath $files[$name] -Algorithm SHA256).Hash.ToLowerInvariant(), $name))
    }
    foreach ($text in $Comment) {
        if ($text -match '[\x00-\x1F\x7F]') { throw 'A comment of the checksum file must be one line without control characters.' }
        $lines.Add('# ' + $text)
    }
    [IO.File]::WriteAllText((Join-Path $root 'SHA256SUMS.txt'), (($lines -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))
    return $names.Count
}

function Get-SelfXChecksumProblems {
    # Checks the files of Folder against Folder\SHA256SUMS.txt and returns the list of problems (empty = fine): the list is missing,
    # a line has the wrong format, a name is twice in the list or SHA256SUMS.txt lists itself, a listed file is missing or has another
    # hash, a file is not listed, a subfolder or a link exists. With ExpectedFiles the files of the folder (without SHA256SUMS.txt
    # and with it) must be exactly these.
    param(
        [Parameter(Mandatory = $true)][string]$Folder,
        [string[]]$ExpectedFiles
    )
    $problems = New-Object System.Collections.Generic.List[string]
    $listPath = Join-Path $Folder 'SHA256SUMS.txt'
    if (-not (Test-Path -LiteralPath $listPath -PathType Leaf)) { return @('SHA256SUMS.txt is missing.') }
    $listed = @{}
    foreach ($line in @([IO.File]::ReadAllText($listPath) -split '\r?\n')) {
        if ($line.Length -eq 0 -or $line.StartsWith('#')) { continue }
        if ($line -cmatch '^([0-9a-f]{64})  ([A-Za-z0-9][A-Za-z0-9._-]*)\z') {
            $hash = $Matches[1]
            $name = $Matches[2]
        } else { $problems.Add("Line in the wrong format: '$line'."); continue }
        if ($name -eq 'SHA256SUMS.txt') { $problems.Add('SHA256SUMS.txt lists itself.'); continue }
        if ($listed.ContainsKey($name)) { $problems.Add("Listed twice: '$name'."); continue }
        $listed[$name] = $hash
    }
    if ($listed.Count -eq 0) { $problems.Add('SHA256SUMS.txt lists no file.') }
    $present = New-Object System.Collections.Generic.List[string]
    foreach ($item in @(Get-ChildItem -LiteralPath $Folder -Force)) {
        if ($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { $problems.Add("Folder or link in the release folder: '$($item.Name)'."); continue }
        $present.Add($item.Name)
    }
    foreach ($name in $listed.Keys) {
        $path = Join-Path $Folder $name
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { $problems.Add("Listed but missing: '$name'."); continue }
        $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($hash -ne $listed[$name]) { $problems.Add("Hash does not match: '$name'.") }
    }
    foreach ($name in $present) {
        if ($name -ne 'SHA256SUMS.txt' -and -not $listed.ContainsKey($name)) { $problems.Add("Not listed in SHA256SUMS.txt: '$name'.") }
    }
    if ($PSBoundParameters.ContainsKey('ExpectedFiles')) {
        foreach ($name in $ExpectedFiles) { if ($name -notin $present) { $problems.Add("Expected file is missing: '$name'.") } }
        foreach ($name in $present) { if ($name -notin $ExpectedFiles) { $problems.Add("Unexpected file: '$name'.") } }
    }
    return $problems.ToArray()
}
