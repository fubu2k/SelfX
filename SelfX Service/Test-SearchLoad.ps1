<#
.SYNOPSIS
    Tests the check of SelfXSearch.dll before it is loaded (state of the Windows Search catalog) and the COM slot order.

.DESCRIPTION
    Dot-sources Sources\SelfXSearch.ps1 and runs it against a temporary "install folder" with a stand-in file (plain bytes, no
    real DLL), a hash list like the one the package build writes and, where Windows allows it, junctions. Nothing is
    installed and nothing on this computer is changed.
    Checked: the unchanged folder is accepted and the DLL stays open; a changed, missing, additional or unlisted file, a sub
    folder, a link, a missing, broken, oversized or unknown list, an invalid hash and a list without SelfXSearch.dll are refused
    and leave no handle open; Import-SelfXSearch refuses before it loads anything; Initialize-SelfXSearch returns $false when the
    check fails. With a built Bin\Search\SelfXSearch.dll the real library is also loaded: exactly the four public methods, the
    slot check of the COM interfaces passes and detects a shifted order (a swap of GetCatalogStatus and Reset, an inserted and
    a missing method), GetCatalogState returns a result without an exception. The test never calls ResetCatalog, Reset or any
    other writing method of the catalog. Source scans: the library calls Reset exactly once (in ResetCatalog, on a worker thread
    with a timeout of 60 s and no second thread) and no Reindex or other write method; the loader and HealthStatus.ps1 compile
    nothing on the device.
    PowerShell 7 (the loader needs SHA256.HashData): pwsh -NoProfile -File .\Test-SearchLoad.ps1

.NOTES
    Name    : Test-SearchLoad.ps1
    Package : SelfX Service
    Context : Packaging test (run by the administrator or the CI; not installed)
    Version : 3.1.0
    Exit code: 0 = all checks passed, 1 = errors found

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-29  fubu2k               Initial version (check of SelfXSearch.dll before it is loaded, slot order).
    3.1.0    2026-11-29  fubu2k               Slot 7 is declared as Reset (name in the expected lists); four public methods with
                                              ResetCatalog; source scans: one Reset call, timeout 60 s, no second reset thread.
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ("$Actual" -ne "$Expected") { $script:errors.Add("$Message (expected '$Expected', found '$Actual')") }
}
function Assert-Throws([scriptblock]$Action, [string]$Pattern, [string]$Message) {
	$script:checks++
	try { & $Action | Out-Null; $script:errors.Add("$Message (no error)") }
	catch { if ($_.Exception.Message -notmatch $Pattern) { $script:errors.Add("$Message (wrong error: $($_.Exception.Message))") } }
}

$sources = Join-Path $PSScriptRoot 'Sources'
. (Join-Path $sources 'SelfXSearch.ps1')

$root = Join-Path ([IO.Path]::GetTempPath()) ('SelfXSearchTest_' + [guid]::NewGuid().ToString('N'))
$install = Join-Path $root 'install'
$searchFolder = Join-Path $install 'Search'
$dll = Join-Path $searchFolder 'SelfXSearch.dll'

function Get-Hash([string]$Path) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }
function Close-Handle { if ($Script:SelfXSearchHandle) { $Script:SelfXSearchHandle.Dispose(); $Script:SelfXSearchHandle = $null } }
function Write-List([hashtable]$Files, [int]$Version = 1) {
	$json = [ordered]@{ ManifestVersion = $Version; ToolVersion = '9.9.9'; Files = $Files } | ConvertTo-Json -Depth 4
	[IO.File]::WriteAllText((Join-Path $install 'SelfX.Code.json'), $json)
}
function New-Install {
	Close-Handle
	if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
	New-Item -ItemType Directory -Path $searchFolder -Force | Out-Null
	[IO.File]::WriteAllBytes($dll, [byte[]](1, 2, 3, 4))
	[IO.File]::WriteAllText((Join-Path $install 'Tool_Config.xml'), '<GUI_Config/>')
	Write-List @{ 'Tool_Config.xml' = (Get-Hash (Join-Path $install 'Tool_Config.xml')); 'Search/SelfXSearch.dll' = (Get-Hash $dll) }
}
function Assert-Refused([string]$Pattern, [string]$Message) {
	Assert-Throws { Test-SelfXSearchFiles -InstallFolder $install } $Pattern $Message
	Assert-Equal ($null -eq $Script:SelfXSearchHandle) $true "${Message}: no handle stays open"
}
function Test-CanWrite([string]$Path) {
	try { $stream = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Write, [IO.FileShare]::ReadWrite); $stream.Dispose(); return $true } catch { return $false }
}

try {
	# --- accepted ---
	New-Install
	Test-SelfXSearchFiles -InstallFolder $install
	Assert-Equal ($null -ne $Script:SelfXSearchHandle) $true 'accepted: the DLL is kept open'
	if ($IsWindows) {
		Assert-Equal (Test-CanWrite $dll) $false 'accepted: SelfXSearch.dll cannot be written while the handle is open'
		Assert-Throws { Remove-Item -LiteralPath $dll -Force } '.' 'accepted: SelfXSearch.dll cannot be deleted or replaced while the handle is open'
	}
	Test-SelfXSearchFiles -InstallFolder $install
	Assert-Equal ($null -ne $Script:SelfXSearchHandle) $true 'accepted: a second check replaces the handle'
	Close-Handle
	Assert-Equal (Test-CanWrite $dll) $true 'accepted: after closing the handle the file can be written again (test setup works)'

	# --- changed, missing, additional ---
	New-Install; [IO.File]::WriteAllBytes($dll, [byte[]](1, 2, 3, 9))
	Assert-Refused 'SelfXSearch.dll does not match' 'a changed SelfXSearch.dll is refused'
	New-Install; Remove-Item -LiteralPath $dll
	Assert-Refused 'SelfXSearch.dll is missing' 'a missing SelfXSearch.dll is refused'
	New-Install; [IO.File]::WriteAllBytes((Join-Path $searchFolder 'Extra.dll'), [byte[]](1))
	Assert-Refused 'Extra.dll is not expected' 'an additional DLL is refused'
	New-Install; New-Item -ItemType Directory -Path (Join-Path $searchFolder 'sub') | Out-Null
	Assert-Refused 'is a folder' 'a sub folder in Search is refused'
	New-Install; Remove-Item -LiteralPath $searchFolder -Recurse -Force
	Assert-Refused 'folder Search is missing' 'a missing folder Search is refused'

	# --- the list ---
	New-Install; Remove-Item -LiteralPath (Join-Path $install 'SelfX.Code.json')
	Assert-Refused 'SelfX.Code.json is missing' 'a missing list is refused'
	New-Install; [IO.File]::WriteAllText((Join-Path $install 'SelfX.Code.json'), '{ not json')
	Assert-Refused 'not valid JSON' 'a broken list is refused'
	New-Install; Write-List @{ 'Search/SelfXSearch.dll' = (Get-Hash $dll) } 2
	Assert-Refused 'unknown format' 'an unknown list format is refused'
	New-Install; Write-List @{ 'Tool_Config.xml' = (Get-Hash (Join-Path $install 'Tool_Config.xml')) }
	Assert-Refused 'SelfXSearch.dll is not listed' 'a list without SelfXSearch.dll is refused'
	New-Install; Write-List @{ 'Search/SelfXSearch.dll' = 'ABC' }
	Assert-Refused 'invalid hash' 'an invalid hash in the list is refused'
	New-Install; [IO.File]::WriteAllText((Join-Path $install 'SelfX.Code.json'), ('{"ManifestVersion":1,"Files":{"x":"' + ('A' * 1100000) + '"}}'))
	Assert-Refused 'too large' 'an oversized list is refused'
	# The hash of the WinRT library must not be accepted for the native library.
	New-Install; Write-List @{ 'WinRT/SelfXSearch.dll' = (Get-Hash $dll) }
	Assert-Refused 'SelfXSearch.dll is not listed' 'an entry outside Search is not used'

	# --- links (needs Windows; skipped where junctions cannot be created) ---
	$linkTarget = Join-Path $root 'target'
	New-Install; New-Item -ItemType Directory -Path $linkTarget | Out-Null
	Copy-Item -LiteralPath $dll -Destination $linkTarget
	$junctionOk = [bool]$IsWindows
	if ($junctionOk) { try { Remove-Item -LiteralPath $searchFolder -Recurse -Force; New-Item -ItemType Junction -Path $searchFolder -Target $linkTarget | Out-Null } catch { $junctionOk = $false } }
	if ($junctionOk) {
		Assert-Refused 'folder Search is a link' 'a junction instead of the folder Search is refused'
		New-Install; New-Item -ItemType Directory -Path $linkTarget | Out-Null
		New-Item -ItemType Junction -Path (Join-Path $searchFolder 'jl') -Target $linkTarget | Out-Null
		Assert-Refused 'is a link' 'a junction inside Search is refused'
	}

	# --- Import-SelfXSearch: nothing is loaded when the check fails; with a valid check it gets to the loader ---
	New-Install; [IO.File]::WriteAllBytes($dll, [byte[]](9, 9, 9, 9))
	Assert-Throws { Import-SelfXSearch -InstallFolder $install } 'does not match' 'Import-SelfXSearch: a changed DLL is refused before the loader'
	Assert-Equal @([AppDomain]::CurrentDomain.GetAssemblies() | Where-Object { try { $_.Location -and $_.Location.StartsWith($root, [StringComparison]::OrdinalIgnoreCase) } catch { $false } }).Count 0 'Import-SelfXSearch: no assembly of the test folder was loaded'
	New-Install
	Assert-Throws { Import-SelfXSearch -InstallFolder $install } 'load|format|assembly' 'Import-SelfXSearch: a checked file reaches the loader (stand-in bytes are no assembly)'
	Close-Handle

	# --- Initialize-SelfXSearch: a failed check gives $false (nothing loaded), never an error ---
	New-Install; [IO.File]::WriteAllBytes($dll, [byte[]](9, 9, 9, 9))
	Assert-Equal (Initialize-SelfXSearch -InstallFolder $install) $false 'Initialize-SelfXSearch: a changed DLL gives $false'
	Close-Handle
	New-Install; Remove-Item -LiteralPath $dll
	Assert-Equal (Initialize-SelfXSearch -InstallFolder $install) $false 'Initialize-SelfXSearch: a missing DLL gives $false'
	New-Install; Remove-Item -LiteralPath (Join-Path $install 'SelfX.Code.json')
	Assert-Equal (Initialize-SelfXSearch -InstallFolder $install) $false 'Initialize-SelfXSearch: a missing list gives $false'
	Assert-Equal (Initialize-SelfXSearch -InstallFolder (Join-Path $root 'does-not-exist')) $false 'Initialize-SelfXSearch: a missing install folder gives $false'
	New-Install
	Assert-Equal (Initialize-SelfXSearch -InstallFolder $install) $false 'Initialize-SelfXSearch: stand-in bytes are no assembly, the result is $false'
	Close-Handle
	Assert-Equal ($null -eq ('SelfX.SelfXSearch' -as [type])) $true 'no type SelfX.SelfXSearch was created by the stand-in tests'

	# --- the real library (only with a built Bin\Search; SELFX_REQUIRE_BIN=1 makes it required) ---
	$built = Join-Path $PSScriptRoot 'Bin\Search\SelfXSearch.dll'
	if (Test-Path -LiteralPath $built -PathType Leaf) {
		New-Install
		Copy-Item -LiteralPath $built -Destination $dll -Force
		Write-List @{ 'Tool_Config.xml' = (Get-Hash (Join-Path $install 'Tool_Config.xml')); 'Search/SelfXSearch.dll' = (Get-Hash $dll) }
		Assert-Equal (Initialize-SelfXSearch -InstallFolder $install) $true 'built library: the checked DLL is loaded'
		Assert-Equal (Initialize-SelfXSearch -InstallFolder (Join-Path $root 'does-not-exist')) $true 'built library: a second call uses the loaded library'
		$methods = @([SelfX.SelfXSearch].GetMethods([Reflection.BindingFlags]'Public,Static,DeclaredOnly') | ForEach-Object Name | Sort-Object -Unique)
		Assert-Equal ($methods -join ',') 'CheckInterfaceSlots,GetCatalogState,ResetCatalog,VerifySlotLayout' 'built library: exactly the four public methods'
		# Slot order: the declarations match searchapi.h.
		Assert-Equal @([SelfX.SelfXSearch]::VerifySlotLayout()).Count 0 'built library: the COM slot order is in order'
		$catalogType = [SelfX.SelfXSearch].Assembly.GetTypes() | Where-Object Name -eq 'ISearchCatalogManager'
		$managerType = [SelfX.SelfXSearch].Assembly.GetTypes() | Where-Object Name -eq 'ISearchManager'
		$catalogNames = @('Slot03_GetName_NotUsed', 'Slot04_GetParameter_NotUsed', 'Slot05_SetParameter_NotUsed', 'GetCatalogStatus', 'Reset', 'Slot08_Reindex_NotUsed', 'Slot09_ReindexMatchingUrls_NotUsed', 'Slot10_ReindexSearchRoot_NotUsed', 'Slot11_PutConnectTimeout_NotUsed', 'Slot12_GetConnectTimeout_NotUsed', 'Slot13_PutDataTimeout_NotUsed', 'Slot14_GetDataTimeout_NotUsed', 'NumberOfItems', 'NumberOfItemsToIndex')
		Assert-Equal @([SelfX.SelfXSearch]::CheckInterfaceSlots($catalogType, 3, [string[]]$catalogNames)).Count 0 'slot check: the expected list passes'
		$swapped = $catalogNames.Clone(); $swapped[3] = 'Reset'; $swapped[4] = 'GetCatalogStatus'
		Assert-Equal (@([SelfX.SelfXSearch]::CheckInterfaceSlots($catalogType, 3, [string[]]$swapped)).Count -ge 2) $true 'slot check: GetCatalogStatus and Reset swapped is detected'
		Assert-Equal (@([SelfX.SelfXSearch]::CheckInterfaceSlots($catalogType, 3, [string[]]($catalogNames[0..12]))).Count -ge 1) $true 'slot check: a missing method is detected'
		Assert-Equal (@([SelfX.SelfXSearch]::CheckInterfaceSlots($catalogType, 3, [string[]](@('Extra') + $catalogNames))).Count -ge 1) $true 'slot check: an inserted method is detected'
		Assert-Equal (@([SelfX.SelfXSearch]::CheckInterfaceSlots($null, 3, [string[]]$catalogNames)).Count -ge 1) $true 'slot check: no interface gives a problem, no exception'
		Assert-Equal (@([SelfX.SelfXSearch]::CheckInterfaceSlots($managerType, 3, [string[]]$catalogNames)).Count -ge 1) $true 'slot check: the list of another interface is detected'
		$reset = @($catalogType.GetMethods() | Where-Object Name -eq 'Reset')
		Assert-Equal ($reset.Count -eq 1 -and $reset[0].GetParameters().Count -eq 0) $true 'the Reset slot has no parameters (HRESULT Reset(void))'
		$status = @($catalogType.GetMethods() | Where-Object Name -eq 'NumberOfItemsToIndex')
		Assert-Equal $status[0].GetParameters().Count 3 'NumberOfItemsToIndex has the three out parameters of searchapi.h'
		# The call returns a result and never throws (without a Windows Search catalog the HRESULT is not 0 and every value is -1).
		$state = [SelfX.SelfXSearch]::GetCatalogState()
		Assert-Equal ($null -ne $state) $true 'GetCatalogState returns a result'
		if ($state.Hresult -eq 0) {
			Assert-Equal ($state.Status -ge 0 -and $state.Status -le 6) $true 'GetCatalogState: the status is 0 to 6'
			Assert-Equal ($state.ItemCount -ge 0) $true 'GetCatalogState: the number of items is not negative'
		}
		else {
			Assert-Equal "$($state.Status),$($state.PausedReason),$($state.ItemCount),$($state.IncrementalCount),$($state.NotificationQueue),$($state.HighPriorityQueue)" '-1,-1,-1,-1,-1,-1' 'GetCatalogState: after a failure every value is -1'
		}
		Close-Handle
	}
	elseif ($env:SELFX_REQUIRE_BIN -eq '1') { $script:errors.Add("The built library '$built' is missing.") }

	# --- the scripts ---
	$script = (Get-Content -LiteralPath (Join-Path $sources 'SelfXSearch.ps1') -Raw) -replace '(?s)<#.*?#>', ''
	Assert-Equal ($script -match 'Import-SelfXSearch -InstallFolder') $true 'Initialize-SelfXSearch loads the library through Import-SelfXSearch'
	Assert-Equal ($script -match 'Add-Type|csc\.exe|dotnet\s+build|Assembly\]::Load\(|LoadFile|DllImport') $false 'nothing is compiled on the device and no assembly is loaded from bytes'
	Assert-Equal ($script -match 'Start-Process|Invoke-Expression|Set-ItemProperty|New-ItemProperty|reg\.exe|sc\.exe') $false 'the script starts no process and changes no registry value'
	Assert-Equal ($script -match '\$args|\$env:') $false 'the script uses no argument and no environment variable of the caller'
	# The library source: no call of a writing method of the catalog.
	$cs = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Service\SelfXSearch.cs'))
	$code = [regex]::Replace([regex]::Replace($cs, '(?s)/\*.*?\*/', ''), '(?m)//.*$', '')
	Assert-Equal ([regex]::IsMatch($code, '\.\s*(Reindex|ReindexMatchingUrls|ReindexSearchRoot|SetParameter|put_\w+|Slot\d\d_\w+)\s*\(')) $false 'SelfXSearch.cs calls no other writing method of the catalog and no placeholder'
	Assert-Equal ([regex]::Matches($code, '\.\s*Reset\s*\(\s*\)').Count) 1 'SelfXSearch.cs calls Reset exactly once'
	$resetWorker = [regex]::Match($code, '(?s)private static int ResetOnWorker\(\).*?\n        }')
	Assert-Equal ($resetWorker.Success -and $resetWorker.Value -match '\.\s*Reset\s*\(\s*\)') $true 'the call of Reset is in ResetOnWorker (worker thread of ResetCatalog)'
	Assert-Equal ([regex]::IsMatch($code, 'const int ResetTimeoutMs = 60000;')) $true 'SelfXSearch.cs waits at most 60 s for the reset'
	Assert-Equal ([regex]::IsMatch($code, '\.Join\(ResetTimeoutMs\)')) $true 'SelfXSearch.cs joins the reset thread with the timeout'
	Assert-Equal ([regex]::IsMatch($code, 'Interlocked\.CompareExchange\(ref resetRunning, 1, 0\)')) $true 'no second reset thread while one still runs'
	Assert-Equal ([regex]::IsMatch($code, 'Volatile\.Read\(ref readRunning\) != 0\) \{ return ETimeout; \}')) $true 'no reset while a timed-out read still runs'
	Assert-Equal ([regex]::IsMatch($code, '(?s)public static int ResetCatalog\(\)\s*\{\s*if \(!SlotsAreInOrder\(\)\) \{ return EFail; \}')) $true 'ResetCatalog checks the slot order before anything else'
	Assert-Equal ([regex]::IsMatch($code, 'public static int ResetCatalog\(\s*\)')) $true 'ResetCatalog takes no parameter'
	Assert-Equal ([regex]::IsMatch($code, '\b(Process|File|Registry|Directory|ServiceController)\b\s*\.')) $false 'SelfXSearch.cs starts no process and touches no file, folder, registry value or service'
	Assert-Equal ([regex]::Matches($code, '\[ComImport').Count) 2 'SelfXSearch.cs declares exactly the two COM interfaces'
	Assert-Equal ([regex]::Matches($code, '\bGetCatalog\s*\(').Count) 2 'SelfXSearch.cs asks for a catalog in one place only (declaration and one call)'
	Assert-Equal $code.Contains('"SystemIndex"') $true 'the catalog name is the constant SystemIndex'
	# A hung Search service must not hold up the health collection: the read runs on a background thread with a timeout.
	Assert-Equal ([regex]::IsMatch($code, 'const int ReadTimeoutMs = 15000;')) $true 'SelfXSearch.cs waits at most 15 s for the Search service'
	Assert-Equal ([regex]::IsMatch($code, '\.Join\(ReadTimeoutMs\)')) $true 'SelfXSearch.cs joins the read thread with the timeout'
	Assert-Equal ([regex]::IsMatch($code, 'IsBackground = true;')) $true 'the read thread is a background thread'
	Assert-Equal ([regex]::IsMatch($code, 'Interlocked\.CompareExchange\(ref readRunning, 1, 0\)')) $true 'no second read thread while one still runs'
	Assert-Equal ([regex]::IsMatch($code, '\.(Abort|Interrupt)\s*\(')) $false 'SelfXSearch.cs does not abort a thread'
}
finally {
	Close-Handle
	if (Test-Path -LiteralPath $root) {
		foreach ($link in @(Get-ChildItem -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint })) {
			try { if ($link.PSIsContainer) { [IO.Directory]::Delete($link.FullName) } else { [IO.File]::Delete($link.FullName) } } catch { }
		}
		Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
	}
}

if ($script:errors.Count -gt 0) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
exit 0