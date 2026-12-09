<#
.SYNOPSIS
    Detect the expected locally installed SelfX Service package version.

.DESCRIPTION
    Read-only Intune/SCCM detection for ProgramFiles\SelfXService. Requires App\SelfXService.exe, App\SelfX.exe,
    Config\Tool_Config.xml, a registered SelfXService, an exact match of the code version 3.1.3 and the two file lists of the
    package. The code version is ToolVersion in App\SelfX.Code.json (the version is a property of the code;
    Tool_Config.xml is not read for it). App\SelfX.Code.json and Config\SelfX.Config.json must have the digests that
    tools\New-SelfXIntuneWin.ps1 writes into $ExpectedCodeHash and $ExpectedConfigHash of the Detection.ps1 it creates
    (build\SelfX-Service-<version>.Detection.ps1; upload that file to Intune). The three checks are independent: a new code
    version, changed code files without a new version, and a changed configuration (for example a logo) each fail with their own reason,
    and a changed logo changes only the configuration digest.
    $PackageKind says which package this script belongs to (tools\New-SelfXIntuneWin.ps1 and the assistant write it): Full (default:
    all three checks), FullWithoutConfig (the full package of a setup with a separate configuration package: version and code digest,
    the configuration digest is not compared, so that the full package is not installed again when the configuration package has
    changed the configuration) and ConfigOnly (the configuration package: only the configuration digest; it needs a digest, a
    placeholder is a problem).
    The copy in the repository still has the placeholders: it checks the version only and logs that.
    An installation in the layout of an older version (all files directly in the install folder) or in the former folder ProgramFiles\SelfX is not detected, so Intune
    installs the update. The private copy of the service (System\App\SelfX.Code.json and System\Config\SelfX.Config.json, readable by
    SYSTEM and Administrators only) must hold the same lists: the same version and the same digests as App and Config (with the
    placeholders: the two lists must exist); an installation without it (before 3.1.2) or with another copy is not detected.
    The trust anchor that Install.ps1 writes must exist: HKLM\SOFTWARE\SelfX\Trust (64-bit view) with the value Mode = Hash or
    Signature. The mode itself is not a problem (both are valid and it is only written to the log); a missing key or another
    value is "not detected", so an installation of a version without the anchor is installed again.
    The programs use the .NET 10 runtime (x64) of the device: without a stable 10.0.x from $MinimumRuntime on in the default folder, SelfX is not
    detected (not for ConfigOnly), so Intune installs SelfX together with its dependency. Only the folders are read; rights and a start are the task of
    Install.ps1. The installers of .NET put the new patch in place before they remove the old one (Microsoft Learn, "Install .NET on Windows",
    section "Choose when previous versions are removed"); only the host (host\fxr) is updated in place. A moment without it gives at most one more
    installation of SelfX, never a loop: the detection and Install.ps1 ask for the same runtime.
    Does not start the service, contact the pipe, verify that it is running or execute
    remediation scripts. Writes an installed message and exits 0 when checks pass; for a missing prerequisite or a version
    mismatch it writes nothing and exits 0 as well (no output = not installed for Intune and for Configuration Manager; Configuration
    Manager would read an exit code other than 0 as "unknown" and not install). XML read/parse errors are not caught (an error).
    Logs the result to ProgramData\SelfXService\Logs\Detection_<date>.log when that folder exists.

.NOTES
    Name    : Detection.ps1
    Package : SelfX Service
    Context : Detection
    Version : 3.1.3
    License : MIT License, Copyright (c) 2026 fubu2k (see LICENSE.md and NOTICE.en.md of the release; source and releases:
              https://github.com/fubu2k/SelfX). This file is also handed out on its own (upload to Intune), so it names its licence here.

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.0.0    2026-11-23  fubu2k               Detect version 3.0.0 (release)
    3.0.1    2026-11-24  fubu2k               Detect version 3.0.1
    3.0.2    2026-11-24  fubu2k               Detect version 3.0.2
    3.0.3    2026-11-27  fubu2k               Two digests (SelfX.Code.json and SelfX.Config.json) instead of the digest of SelfX.Files.json
    3.0.4    2026-11-27  fubu2k               The installed version is read from ToolVersion of SelfX.Code.json, no longer from Tool_Version of Tool_Config.xml;
                                              the check is the function Test-SelfXInstalledPackage (version, code digest, configuration digest)
    3.1.0    2026-11-27  fubu2k               Detect version 3.1.0 in the layout App\ and Config\ (programs and SelfX.Code.json in App, Tool_Config.xml
                                              and SelfX.Config.json in Config); the old layout is not detected
    3.1.0    2026-11-27  fubu2k               The trust anchor HKLM\SOFTWARE\SelfX\Trust must exist with Mode = Hash or Signature (function
                                              Test-SelfXTrustAnchor); the mode is logged, not judged
    3.1.0    2026-11-27  fubu2k               $PackageKind: Full (as before), FullWithoutConfig (configuration digest not compared) and ConfigOnly (only the
                                              configuration digest) for the two Intune packages of a setup with a configuration package
    3.1.0    2026-11-28  fubu2k               "Not detected" ends with exit code 0 and no output (was 1), so the script also works as the detection
                                              method of Configuration Manager (Windows Server); for Intune the result is the same
    3.1.0    2026-12-03  fubu2k               R3: not detected while ProgramFiles\SelfX.UpdateOld exists (an update that did not finish)
    3.1.0    2026-12-03  fubu2k               R3-R: the check is part of Test-SelfXInstalledPackage; SelfX.UpdateDone (mark of a complete update) next to
                                              SelfX.UpdateOld means the update finished
    3.1.0    2026-12-05  fubu2k               Licence notice in the header (MIT, LICENSE.md, source repository): the file is uploaded to Intune on its own
    3.1.1    2026-12-05  fubu2k               Detect version 3.1.1 (first release)
    3.1.1    2026-12-06  fubu2k               F1: the log line is written only when ProgramData\SelfX and Logs are real folders that SYSTEM, administrators
                                              or this account own and that no other account may change (Test-SelfXDetectionLogFolder)
    3.1.1    2026-12-06  fubu2k               F15/F16/F24: the private copy System\App and System\Config must hold the same version and lists as App and
                                              Config (with the placeholders: both lists must exist); otherwise not detected
    3.1.1    2026-12-06  fubu2k               F3: a log line is written only while the install folder exists; the log file is opened first, then both folders
                                              are checked again and the owner of the open file is checked through its handle, and only then the line is written
    3.1.2    2026-12-07  fubu2k               Detect version 3.1.2
    3.1.2    2026-12-08  fubu2k               Folders ProgramFiles\SelfXService and ProgramData\SelfXService
    3.1.2    2026-12-09  fubu2k               Not detected without the .NET 10 runtime that the programs need (Test-SelfXDetectionRuntime)
    3.1.2    2026-12-09  fubu2k               Comment: the order of a .NET update with its source
    3.1.3    2026-12-09  fubu2k               Detect version 3.1.3
#>

$ExpectedVersion = '3.1.3'
# Digests of the two file lists of the package. tools\New-SelfXIntuneWin.ps1 replaces the placeholders in the Detection.ps1 it
# writes to the build folder; the repository copy keeps them (version check only).
$ExpectedCodeHash = '__SELFX_CODE_HASH__'
$ExpectedConfigHash = '__SELFX_CONFIG_HASH__'
# Full | FullWithoutConfig | ConfigOnly (see the description); the packaging tools replace the value for the configuration package and for
# the full package of a setup with a separate configuration package.
$PackageKind = 'Full'
$InstallFolder = Join-Path $env:ProgramFiles 'SelfXService'
# Code in App, configuration in Config (Install.ps1).
$AppFolder = Join-Path $InstallFolder 'App'
$ToolConfigFile = Join-Path $InstallFolder 'Config\Tool_Config.xml'
$LogFolder = Join-Path $env:ProgramData 'SelfXService\Logs'

# F1: true for a real folder (no link) that SYSTEM, the administrators or the account of this process own and that gives no other SID a
# right to change it (write, append, delete, change rights or owner; every allow rule counts). By SID. A folder that cannot be checked is
# not used: a user who owned ProgramData\SelfXService or Logs could otherwise make SYSTEM append to a file of the user's choice through a link.
function Test-SelfXDetectionLogFolder {
	param([string]$Path)
	try {
		$item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
		If(-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $false }
		$trusted = @('S-1-5-18', 'S-1-5-32-544', [Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
		$sections = [Security.AccessControl.AccessControlSections]'Owner, Access'
		If($PSVersionTable.PSEdition -eq 'Core') { $acl = [IO.FileSystemAclExtensions]::GetAccessControl([IO.DirectoryInfo]::new($Path), $sections) }
		Else { $acl = [IO.Directory]::GetAccessControl($Path, $sections) }
		$owner = $acl.GetOwner([Security.Principal.SecurityIdentifier])
		If($null -eq $owner -or $trusted -notcontains $owner.Value) { return $false }
		ForEach($rule in $acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])) {
			If($rule.AccessControlType -ne [Security.AccessControl.AccessControlType]::Allow) { continue }
			# WriteData, AppendData, WriteExtendedAttributes, DeleteSubdirectoriesAndFiles, WriteAttributes, Delete, ChangePermissions,
			# TakeOwnership and the generic rights MAXIMUM_ALLOWED, GENERIC_ALL, GENERIC_WRITE.
			If(([int]$rule.FileSystemRights -band 0x520D0156) -eq 0) { continue }
			If($trusted -notcontains $rule.IdentityReference.Value) { return $false }
		}
		return $true
	} catch { return $false }
}

# F3: true when the open log file is owned by SYSTEM, the administrators or the account of this process, read through the handle of the
# stream (not by path again). A file that cannot be checked is not used.
function Test-SelfXDetectionLogStream {
	param([IO.FileStream]$Stream)
	try {
		$trusted = @('S-1-5-18', 'S-1-5-32-544', [Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
		If($PSVersionTable.PSEdition -eq 'Core') { $acl = [IO.FileSystemAclExtensions]::GetAccessControl($Stream) }
		Else { $acl = $Stream.GetAccessControl() }
		$owner = $acl.GetOwner([Security.Principal.SecurityIdentifier])
		return ($null -ne $owner -and $trusted -contains $owner.Value)
	} catch { return $false }
}

# Detection runs standalone (without the package files): small own logger, only when SelfX was installed
# (the Logs folder exists and is protected by Install.ps1). Never creates folders, never fails detection.
# F1: nothing is written when ProgramData\SelfXService or Logs is a link or another account owns it or may change it.
# F3: nothing is written while the install folder is missing (before the first installation and after an uninstallation a standard user
# can create ProgramData\SelfXService). The file is opened first; then both folders are checked again and the owner of the open file is read
# through its handle, so a folder or file swapped in between the first check and the open is seen and nothing is written.
function Write-DetectionLog {
	param([string]$Message)
	try {
		if (-not (Test-Path -LiteralPath $InstallFolder -PathType Container)) { return }
		if (-not (Test-Path -LiteralPath $LogFolder -PathType Container)) { return }
		$dataFolder = Split-Path -Path $LogFolder -Parent
		if (-not (Test-SelfXDetectionLogFolder -Path $dataFolder) -or -not (Test-SelfXDetectionLogFolder -Path $LogFolder)) { return }
		$path = Join-Path $LogFolder ('Detection_{0:yyyy-MM-dd}.log' -f [datetime]::Now)
		$line = '{0} | {1,-7} | {2,6} | {3}' -f [datetime]::Now.ToString('yyyy-MM-dd HH:mm:ss.fff'), 'Info', $PID, $Message
		$stream = New-Object IO.FileStream($path, [IO.FileMode]::Append, [IO.FileAccess]::Write, [IO.FileShare]::Read)
		try {
			if (-not (Test-SelfXDetectionLogFolder -Path $dataFolder) -or -not (Test-SelfXDetectionLogFolder -Path $LogFolder)) { return }
			if (-not (Test-SelfXDetectionLogStream -Stream $stream)) { return }
			$encoding = New-Object Text.UTF8Encoding($true)
			$bytes = $encoding.GetBytes($line + "`r`n")
			if ($stream.Length -eq 0) { $preamble = $encoding.GetPreamble(); $stream.Write($preamble, 0, $preamble.Length) }
			$stream.Write($bytes, 0, $bytes.Length)
		} finally { $stream.Dispose() }
	} catch { }
}

# Digest of the file list: SHA256 over the lines "<name>=<SHA256>", sorted by name (ordinal), joined by LF, UTF-8.
# The same function is in tools\SelfXPackage.Common.ps1 (Test-Detection.ps1 checks that both give the same value).
function Get-SelfXFilesDigest {
	param([Parameter(Mandatory = $true)][hashtable]$Files)
	$names = [string[]]@($Files.Keys)
	[Array]::Sort($names, [StringComparer]::Ordinal)
	$text = [string]::Join("`n", @($names | ForEach-Object { '{0}={1}' -f $_, "$($Files[$_])".ToUpperInvariant() }))
	$sha = [Security.Cryptography.SHA256]::Create()
	try { return ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($text))) -replace '-', '') }
	finally { $sha.Dispose() }
}

# Version of the installed code: ToolVersion of SelfX.Code.json (a version file of the project, never the configuration). Returns $null when
# the list is missing, too large, not valid JSON or has no version of 1 to 30 letters, digits, '.' or '-'.
function Get-SelfXInstalledVersion {
	param([Parameter(Mandatory = $true)][string]$Path)
	Try
	{
		$item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
		If($item.PSIsContainer -or $item.Length -gt 1048576) { return $null }
		$list = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
		If(-not $list) { return $null }
		$version = "$($list.ToolVersion)".Trim()
		If($version -notmatch '^[0-9A-Za-z.\-]{1,30}\z') { return $null }
		return $version
	}
	Catch { return $null }
}

# Returns $null when the installed file list (SelfX.Code.json or SelfX.Config.json) has the expected digest, otherwise the reason.
function Test-SelfXFilesList {
	param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)][string]$ExpectedHash)
	$name = Split-Path -Leaf $Path
	If(-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return "$name missing" }
	Try
	{
		$list = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
		If(-not $list -or "$($list.ManifestVersion)" -ne '1' -or -not $list.Files) { return "$name has an unknown format" }
		$files = @{}
		ForEach($property in @($list.Files.PSObject.Properties)) { $files[$property.Name] = "$($property.Value)" }
		If($files.Count -eq 0) { return "$name lists no files" }
		If((Get-SelfXFilesDigest -Files $files) -ne $ExpectedHash.ToUpperInvariant()) { return "$name differs from the package" }
	}
	Catch { return "$name cannot be read" }
	return $null
}

# Checks the installed package against what this script expects and returns an object with Reason (the first problem, $null when all
# checks pass) and Notes (messages for the log). First: an update that did not finish (work folder UpdateOld without UpdateDone next to the
# install folder) is never detected. The three checks are independent of each other:
#   1. the code version: ToolVersion of SelfX.Code.json must equal ExpectedVersion (Tool_Config.xml is not read for it),
#   2. the code files: SelfX.Code.json must have the digest ExpectedCodeHash,
#   3. the configuration files: SelfX.Config.json must have the digest ExpectedConfigHash.
# A digest that is still the placeholder (a copy of the repository) is not checked; a digest that is neither a placeholder nor 64 hex
# characters is a problem.
function Test-SelfXInstalledPackage {
	param(
		[Parameter(Mandatory = $true)][string]$InstallFolder,
		[Parameter(Mandatory = $true)][string]$ExpectedVersion,
		[Parameter(Mandatory = $true)][string]$ExpectedCodeHash,
		[Parameter(Mandatory = $true)][string]$ExpectedConfigHash,
		[string]$Kind = 'Full'
	)
	$notes = New-Object System.Collections.Generic.List[string]
	If(@('Full', 'FullWithoutConfig', 'ConfigOnly') -cnotcontains $Kind) { return [pscustomobject]@{ Reason = 'invalid package kind in this script'; Notes = $notes.ToArray() } }
	# R3: while the work folder of an update with the version of before exists and the mark of a complete update does not, the update did not
	# finish (Install.ps1 finishes or undoes it at its next run): not installed, whatever the install folder holds at this moment.
	$UpdateRoot = [IO.Path]::GetFullPath($InstallFolder).TrimEnd('\')
	If((Test-Path -LiteralPath ($UpdateRoot + '.UpdateOld')) -and -not (Test-Path -LiteralPath ($UpdateRoot + '.UpdateDone'))) { return [pscustomobject]@{ Reason = 'an update did not finish (SelfXService.UpdateOld exists)'; Notes = $notes.ToArray() } }
	# Compare the package catalog version, not the service protocol version. The configuration package does not check the code.
	If($Kind -ne 'ConfigOnly')
	{
		$installedVersion = Get-SelfXInstalledVersion -Path (Join-Path $InstallFolder 'App\SelfX.Code.json')
		If($null -eq $installedVersion) { return [pscustomobject]@{ Reason = 'no code version in SelfX.Code.json'; Notes = $notes.ToArray() } }
		If($installedVersion -ne $ExpectedVersion) { return [pscustomobject]@{ Reason = "installed version $installedVersion"; Notes = $notes.ToArray() } }
		# F15/F16/F24: the private copy that the service reads has the same code version.
		$systemVersion = Get-SelfXInstalledVersion -Path (Join-Path $InstallFolder 'System\App\SelfX.Code.json')
		If($null -eq $systemVersion) { return [pscustomobject]@{ Reason = 'no private copy System\App\SelfX.Code.json'; Notes = $notes.ToArray() } }
		If($systemVersion -ne $ExpectedVersion) { return [pscustomobject]@{ Reason = "private copy of version $systemVersion"; Notes = $notes.ToArray() } }
	}
	# The two file lists of the package: changed files without a new version are an update too.
	$checks = @(
		@{ File = 'SelfX.Code.json'; Folder = 'App'; Expected = $ExpectedCodeHash; Placeholder = '__SELFX_CODE_HASH__' },
		@{ File = 'SelfX.Config.json'; Folder = 'Config'; Expected = $ExpectedConfigHash; Placeholder = '__SELFX_CONFIG_HASH__' }
	)
	ForEach($check in $checks)
	{
		If(($Kind -eq 'ConfigOnly') -and ($check.File -eq 'SelfX.Code.json')) { continue }
		If(($Kind -eq 'FullWithoutConfig') -and ($check.File -eq 'SelfX.Config.json')) { $notes.Add('The configuration is delivered by a separate package: SelfX.Config.json is not compared here.'); continue }
		If(($Kind -eq 'ConfigOnly') -and ($check.Expected -ceq $check.Placeholder)) { return [pscustomobject]@{ Reason = 'no digest of SelfX.Config.json in this script (it is not a script of the assistant)'; Notes = $notes.ToArray() } }
		# F15/F16/F24: the list of App or Config and its private copy in System for the service.
		$paths = @((Join-Path (Join-Path $InstallFolder $check.Folder) $check.File), (Join-Path (Join-Path (Join-Path $InstallFolder 'System') $check.Folder) $check.File))
		If($check.Expected -match '^[0-9A-Fa-f]{64}\z')
		{
			ForEach($path in $paths)
			{
				$problem = Test-SelfXFilesList -Path $path -ExpectedHash $check.Expected
				If($problem) { return [pscustomobject]@{ Reason = $(If($path -ceq $paths[1]) { "private copy: $problem" } Else { $problem }); Notes = $notes.ToArray() } }
			}
		}
		ElseIf($check.Expected -ceq $check.Placeholder)
		{
			$notes.Add("No digest of $($check.File) embedded (script not created by New-SelfXIntuneWin.ps1): version check only.")
			If(-not (Test-Path -LiteralPath $paths[1] -PathType Leaf)) { return [pscustomobject]@{ Reason = "private copy: $($check.File) missing"; Notes = $notes.ToArray() } }
		}
		Else { return [pscustomobject]@{ Reason = "invalid digest of $($check.File) in this script"; Notes = $notes.ToArray() } }
	}
	return [pscustomobject]@{ Reason = $null; Notes = $notes.ToArray() }
}

# The trust anchor of Install.ps1: the key must exist and Mode must be the text Hash or Signature. Returns an object with Reason ($null
# when the anchor is there) and Mode. Which of the two modes is set is not a problem. Read from the 64-bit view of the registry, also
# when the script runs in a 32-bit process. Hive and SubKey are parameters for the tests only.
function Test-SelfXTrustAnchor {
	param(
		[ValidateSet('LocalMachine', 'CurrentUser')][string]$Hive = 'LocalMachine',
		[string]$SubKey = 'SOFTWARE\SelfX\Trust'
	)
	Try
	{
		$mode = $null
		$base = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]$Hive, [Microsoft.Win32.RegistryView]::Registry64)
		Try
		{
			$key = $base.OpenSubKey($SubKey, $false)
			If($null -eq $key) { return [pscustomobject]@{ Reason = 'trust anchor missing'; Mode = $null } }
			Try { $mode = $key.GetValue('Mode', $null) } Finally { $key.Dispose() }
		}
		Finally { $base.Dispose() }
		If(($mode -is [string]) -and (($mode -ceq 'Hash') -or ($mode -ceq 'Signature'))) { return [pscustomobject]@{ Reason = $null; Mode = $mode } }
		return [pscustomobject]@{ Reason = 'trust anchor has no valid mode'; Mode = $null }
	}
	Catch { return [pscustomobject]@{ Reason = 'trust anchor cannot be read'; Mode = $null } }
}

# The .NET runtime of the programs (the same rule as Test-SelfXDotNetRuntime in Install.ps1, without the rights): registered nowhere or in the default
# folder (32-bit view of the registry, as the installers of .NET write it), host\fxr with a version, and a stable 10.0.x from Minimum on with its list.
# Returns $null or the reason. Root and Registered are parameters for the tests only.
$MinimumRuntime = '10.0.16'
function Test-SelfXDetectionRuntime {
	param([string]$Root = '', $Registered = $null, [version]$Minimum = $MinimumRuntime)
	Try
	{
		If(-not $Root)
		{
			$Root = Join-Path $env:ProgramFiles 'dotnet'
			If("$([Microsoft.Win32.Registry]::GetValue('HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager\Environment', 'PROCESSOR_ARCHITECTURE', ''))" -ieq 'ARM64') { $Root = Join-Path $Root 'x64' }
		}
		If($null -eq $Registered)
		{
			$Registered = ''
			$base = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry32)
			Try
			{
				$key = $base.OpenSubKey('SOFTWARE\dotnet\Setup\InstalledVersions\x64', $false)
				If($null -ne $key) { Try { $Registered = "$($key.GetValue('InstallLocation', ''))" } Finally { $key.Dispose() } }
			}
			Finally { $base.Dispose() }
		}
		If("$Registered" -and ("$Registered".TrimEnd('\') -ine $Root.TrimEnd('\'))) { return '.NET runtime registered in another folder' }
		$hosts = @(Get-ChildItem -LiteralPath (Join-Path $Root 'host\fxr') -Directory -Force -ErrorAction SilentlyContinue | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'hostfxr.dll') -PathType Leaf })
		If($hosts.Count -eq 0) { return '.NET runtime missing' }
		ForEach($folder in @(Get-ChildItem -LiteralPath (Join-Path $Root 'shared\Microsoft.NETCore.App') -Directory -Force -ErrorAction SilentlyContinue))
		{
			If($folder.Name -cnotmatch '^10\.0\.(0|[1-9][0-9]{0,4})\z') { continue }
			If(([version]$folder.Name -ge $Minimum) -and (Test-Path -LiteralPath (Join-Path $folder.FullName 'Microsoft.NETCore.App.deps.json') -PathType Leaf)) { return $null }
		}
		return ".NET runtime $Minimum or a newer 10.0 patch missing"
	}
	Catch { return '.NET runtime cannot be checked' }
}

function Exit-Detection {
	param([int]$Code, [string]$Reason)
	Write-DetectionLog ("SelfX {0}: {1}" -f $ExpectedVersion, $Reason)
	if ($Code -eq 0) { Write-Output $(if ($PackageKind -eq 'ConfigOnly') { 'The SelfX configuration is installed' } else { "SelfX $ExpectedVersion is installed" }) }
	# Not detected ($Code 1) is no error: no output and exit code 0. Intune and Configuration Manager both read that as "not installed";
	# Configuration Manager reads any other exit code as "unknown" and would not install SelfX.
	exit 0
}

If(-not (Test-Path -LiteralPath (Join-Path $AppFolder 'SelfXService.exe'))) { Exit-Detection 1 'not detected (App\SelfXService.exe missing)' }
If(-not (Test-Path -LiteralPath (Join-Path $AppFolder 'SelfX.exe'))) { Exit-Detection 1 'not detected (App\SelfX.exe missing)' }
If(-not (Test-Path -LiteralPath $ToolConfigFile)) { Exit-Detection 1 'not detected (Config\Tool_Config.xml missing)' }
# Registration is sufficient here; detection does not require the service to be running.
If(-not (Get-Service -Name 'SelfXService' -ErrorAction SilentlyContinue)) { Exit-Detection 1 'not detected (service SelfXService not registered)' }

# The installed package: code version, code files, configuration files (each with its own reason).
$Result = Test-SelfXInstalledPackage -InstallFolder $InstallFolder -ExpectedVersion $ExpectedVersion -ExpectedCodeHash $ExpectedCodeHash -ExpectedConfigHash $ExpectedConfigHash -Kind $PackageKind
ForEach($Note in @($Result.Notes)) { Write-DetectionLog $Note }
If($Result.Reason) { Exit-Detection 1 "not detected ($($Result.Reason))" }

# The trust anchor must exist; the mode (Hash or Signature) is only logged.
$Anchor = Test-SelfXTrustAnchor
If($Anchor.Reason) { Exit-Detection 1 "not detected ($($Anchor.Reason))" }
Write-DetectionLog "Trust mode: $($Anchor.Mode)."

If($PackageKind -cne 'ConfigOnly')
{
	$RuntimeProblem = Test-SelfXDetectionRuntime
	If($RuntimeProblem) { Exit-Detection 1 "not detected ($RuntimeProblem)" }
}

Exit-Detection 0 'detected'
