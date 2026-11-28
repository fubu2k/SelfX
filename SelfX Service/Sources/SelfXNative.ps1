<#
.SYNOPSIS
    Loads SelfXNative.dll, the native Windows calls of the window and the status icon, after its SHA256 was checked.

.DESCRIPTION
    Dot-sourced by Self_X.ps1 and SelfX_Tray.ps1 (user context, own session). Nothing is read from or changed on the device when the
    file is loaded.

    SelfXNative.dll (Service\SelfXNative.cs) is built once with tools\Build-SelfXBinaries.ps1 and installed into the folder Native
    of the install folder. Nothing is compiled on the device. Before the library is loaded, its SHA256 is compared with
    SelfX.Code.json (same check as SelfXDisturb.ps1): a changed, missing or additional file, a link or an invalid list means nothing
    is loaded.

    Initialize-SelfXNative  checks and loads the library once per process and returns $true when [SelfX.SelfXNative] can be used,
                            $false when the check or the load failed (never throws). Because a loaded library belongs to the whole
                            process, the background runspaces of the window and the status icon (SelfXServiceClient.ps1 as text)
                            use the same checked library and load nothing themselves.

    Without the library: the window has no own taskbar identity, the status icon keeps old icon handles until it ends, and the pipe
    client cannot confirm the service (SelfXServiceClient.ps1), so it sends no action (RUN, APPRETRY) but still reads the status.

.NOTES
    Name    : SelfXNative.ps1
    Package : SelfX Service
    Context : User (dot-sourced by Self_X.ps1 and SelfX_Tray.ps1; also loaded by Test-NativeLoad.ps1)
    Version : 3.1.0

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-28  fubu2k               Initial version (replaces Add-Type with source text in Self_X.ps1, SelfX_Tray.ps1 and
                                              SelfXServiceClient.ps1).
#>

# Open file handle of the checked DLL; it stays open until the process ends (see above).
if ($null -eq $Script:SelfXNativeHandle) { $Script:SelfXNativeHandle = $null }

# SHA256 of Native/SelfXNative.dll from SelfX.Code.json of the install folder. Throws when the list is missing, too large, a link,
# invalid or does not list the library.
function Get-SelfXNativeExpectedHash {
	param([Parameter(Mandatory = $true)][string]$InstallFolder)
	$listPath = Join-Path $InstallFolder 'SelfX.Code.json'
	$list = Get-Item -LiteralPath $listPath -Force -ErrorAction SilentlyContinue
	if (-not $list -or $list.PSIsContainer) { throw 'SelfX.Code.json is missing.' }
	if ($list.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'SelfX.Code.json is a link.' }
	if ($list.Length -gt 1048576) { throw 'SelfX.Code.json is too large.' }
	try { $manifest = [IO.File]::ReadAllText($listPath) | ConvertFrom-Json -ErrorAction Stop }
	catch { throw 'SelfX.Code.json is not valid JSON.' }
	if (-not $manifest -or "$($manifest.ManifestVersion)" -ne '1' -or -not $manifest.Files) { throw 'SelfX.Code.json has an unknown format.' }
	$property = $manifest.Files.PSObject.Properties['Native/SelfXNative.dll']
	if (-not $property) { throw 'SelfXNative.dll is not listed in SelfX.Code.json.' }
	$hash = "$($property.Value)"
	if ($hash -notmatch '^[0-9A-Fa-f]{64}$') { throw 'SelfX.Code.json has an invalid hash for Native/SelfXNative.dll.' }
	return $hash.ToUpperInvariant()
}

# Checks the folder Native and the DLL and keeps the DLL open (read sharing only). Throws when anything differs.
function Test-SelfXNativeFiles {
	param([Parameter(Mandatory = $true)][string]$InstallFolder)
	$expected = Get-SelfXNativeExpectedHash -InstallFolder $InstallFolder
	$folderPath = Join-Path $InstallFolder 'Native'
	$folder = Get-Item -LiteralPath $folderPath -Force -ErrorAction SilentlyContinue
	if (-not $folder -or -not $folder.PSIsContainer) { throw 'The folder Native is missing.' }
	if ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'The folder Native is a link.' }
	$entries = @(Get-ChildItem -LiteralPath $folderPath -Force)
	foreach ($entry in $entries) {
		if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Native\$($entry.Name) is a link." }
		if ($entry.PSIsContainer) { throw "Native\$($entry.Name) is a folder." }
		if ($entry.Name -ine 'SelfXNative.dll') { throw "Native\$($entry.Name) is not expected." }
	}
	if ($entries.Count -ne 1) { throw 'Native\SelfXNative.dll is missing.' }
	$stream = $null
	try {
		$stream = New-Object IO.FileStream($entries[0].FullName, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
		$actual = [BitConverter]::ToString([Security.Cryptography.SHA256]::HashData($stream)).Replace('-', '')
		if ($actual -ne $expected) { throw 'Native\SelfXNative.dll does not match SelfX.Code.json.' }
	}
	catch {
		if ($stream) { $stream.Dispose() }
		$cause = if ($_.Exception.InnerException) { $_.Exception.InnerException } else { $_.Exception }
		if ($cause -is [IO.IOException] -or $cause -is [UnauthorizedAccessException]) { throw "Native\SelfXNative.dll cannot be opened for the check ($($cause.GetType().Name))." }
		throw
	}
	$previous = $Script:SelfXNativeHandle
	$Script:SelfXNativeHandle = $stream
	if ($previous) { $previous.Dispose() }
}

# Checks the file and then loads SelfXNative.dll. Afterwards the methods of [SelfX.SelfXNative] are available.
# Throws (nothing is loaded) when the check fails.
function Import-SelfXNative {
	param([Parameter(Mandatory = $true)][string]$InstallFolder)
	$InstallFolder = [IO.Path]::GetFullPath($InstallFolder).TrimEnd('\')
	Test-SelfXNativeFiles -InstallFolder $InstallFolder
	[void][Reflection.Assembly]::LoadFrom((Join-Path (Join-Path $InstallFolder 'Native') 'SelfXNative.dll'))
}

function Initialize-SelfXNative {
	# $true when [SelfX.SelfXNative] is available (loaded now or before in this process), $false when the check or the load failed.
	param([Parameter(Mandatory = $true)][string]$InstallFolder)
	if ('SelfX.SelfXNative' -as [type]) { return $true }
	try {
		Import-SelfXNative -InstallFolder $InstallFolder
		return [bool]('SelfX.SelfXNative' -as [type])
	}
	catch { return $false }
}
