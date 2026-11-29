<#
.SYNOPSIS
    Loads SelfXSearch.dll, the read-only state of the Windows Search catalog, after its SHA256 was checked.

.DESCRIPTION
    Dot-sourced by HealthStatus.ps1 (SYSTEM context, PowerShell 7, started by the service). Nothing is read from or changed on the
    device when the file is loaded.

    SelfXSearch.dll (Service\SelfXSearch.cs) is built once with tools\Build-SelfXBinaries.ps1 and installed into the folder Search
    of the install folder (writable only by administrators). Nothing is compiled on the device. Before the library is loaded, its
    SHA256 is compared with SelfX.Code.json (same check as SelfXNative.ps1): a changed, missing or additional file, a link or an
    invalid list means nothing is loaded.

    Initialize-SelfXSearch  checks and loads the library once per process and returns $true when [SelfX.SelfXSearch] can be used,
                            $false when the check or the load failed (never throws).

    Without the library the row "Windows search" of the device status shows "not checked" and offers no action.

.NOTES
    Name    : SelfXSearch.ps1
    Package : SelfX Service
    Context : SYSTEM (dot-sourced by HealthStatus.ps1; also loaded by Test-SearchLoad.ps1)
    Version : 3.1.0

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-29  fubu2k               Initial version (row "Windows search": state of the catalog, read only).
#>

# Open file handle of the checked DLL; it stays open until the process ends (see above).
if ($null -eq $Script:SelfXSearchHandle) { $Script:SelfXSearchHandle = $null }

# SHA256 of Search/SelfXSearch.dll from SelfX.Code.json of the install folder. Throws when the list is missing, too large, a link,
# invalid or does not list the library.
function Get-SelfXSearchExpectedHash {
	param([Parameter(Mandatory = $true)][string]$InstallFolder)
	$listPath = Join-Path $InstallFolder 'SelfX.Code.json'
	$list = Get-Item -LiteralPath $listPath -Force -ErrorAction SilentlyContinue
	if (-not $list -or $list.PSIsContainer) { throw 'SelfX.Code.json is missing.' }
	if ($list.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'SelfX.Code.json is a link.' }
	if ($list.Length -gt 1048576) { throw 'SelfX.Code.json is too large.' }
	try { $manifest = [IO.File]::ReadAllText($listPath) | ConvertFrom-Json -ErrorAction Stop }
	catch { throw 'SelfX.Code.json is not valid JSON.' }
	if (-not $manifest -or "$($manifest.ManifestVersion)" -ne '1' -or -not $manifest.Files) { throw 'SelfX.Code.json has an unknown format.' }
	$property = $manifest.Files.PSObject.Properties['Search/SelfXSearch.dll']
	if (-not $property) { throw 'SelfXSearch.dll is not listed in SelfX.Code.json.' }
	$hash = "$($property.Value)"
	if ($hash -notmatch '^[0-9A-Fa-f]{64}$') { throw 'SelfX.Code.json has an invalid hash for Search/SelfXSearch.dll.' }
	return $hash.ToUpperInvariant()
}

# Checks the folder Search and the DLL and keeps the DLL open (read sharing only). Throws when anything differs.
function Test-SelfXSearchFiles {
	param([Parameter(Mandatory = $true)][string]$InstallFolder)
	$expected = Get-SelfXSearchExpectedHash -InstallFolder $InstallFolder
	$folderPath = Join-Path $InstallFolder 'Search'
	$folder = Get-Item -LiteralPath $folderPath -Force -ErrorAction SilentlyContinue
	if (-not $folder -or -not $folder.PSIsContainer) { throw 'The folder Search is missing.' }
	if ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'The folder Search is a link.' }
	$entries = @(Get-ChildItem -LiteralPath $folderPath -Force)
	foreach ($entry in $entries) {
		if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Search\$($entry.Name) is a link." }
		if ($entry.PSIsContainer) { throw "Search\$($entry.Name) is a folder." }
		if ($entry.Name -ine 'SelfXSearch.dll') { throw "Search\$($entry.Name) is not expected." }
	}
	if ($entries.Count -ne 1) { throw 'Search\SelfXSearch.dll is missing.' }
	$stream = $null
	try {
		$stream = New-Object IO.FileStream($entries[0].FullName, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
		$actual = [BitConverter]::ToString([Security.Cryptography.SHA256]::HashData($stream)).Replace('-', '')
		if ($actual -ne $expected) { throw 'Search\SelfXSearch.dll does not match SelfX.Code.json.' }
	}
	catch {
		if ($stream) { $stream.Dispose() }
		$cause = if ($_.Exception.InnerException) { $_.Exception.InnerException } else { $_.Exception }
		if ($cause -is [IO.IOException] -or $cause -is [UnauthorizedAccessException]) { throw "Search\SelfXSearch.dll cannot be opened for the check ($($cause.GetType().Name))." }
		throw
	}
	$previous = $Script:SelfXSearchHandle
	$Script:SelfXSearchHandle = $stream
	if ($previous) { $previous.Dispose() }
}

# Checks the file and then loads SelfXSearch.dll. Afterwards the methods of [SelfX.SelfXSearch] are available.
# Throws (nothing is loaded) when the check fails.
function Import-SelfXSearch {
	param([Parameter(Mandatory = $true)][string]$InstallFolder)
	$InstallFolder = [IO.Path]::GetFullPath($InstallFolder).TrimEnd('\')
	Test-SelfXSearchFiles -InstallFolder $InstallFolder
	[void][Reflection.Assembly]::LoadFrom((Join-Path (Join-Path $InstallFolder 'Search') 'SelfXSearch.dll'))
}

function Initialize-SelfXSearch {
	# $true when [SelfX.SelfXSearch] is available (loaded now or before in this process), $false when the check or the load failed.
	param([Parameter(Mandatory = $true)][string]$InstallFolder)
	if ('SelfX.SelfXSearch' -as [type]) { return $true }
	try {
		Import-SelfXSearch -InstallFolder $InstallFolder
		return [bool]('SelfX.SelfXSearch' -as [type])
	}
	catch { return $false }
}
