<#
.SYNOPSIS
    Remove the SelfX service, installed payload, shortcuts, and uninstall registration.

.DESCRIPTION
    Runs elevated, normally as SYSTEM via Intune/SCCM. Stops and deletes SelfXService,
    waits up to thirty seconds for removal, deletes configured shortcuts from the public
    desktop and machine Start Menu, and removes the HKLM Apps & Features entry. Deletes
    the entire InstallFolder (default ProgramFiles\SelfX), including local customizations. Both layouts are removed: the
    current one (InstallFolder\App and InstallFolder\Config) and the older one (all files directly in InstallFolder).
    ProgramData\SelfX logs are retained unless -RemoveLogs deletes that directory too. Folders in
    ProgramData\SelfX are deleted without following junctions or symbolic links (a link is removed,
    never the folder it points to), because users can create links in their own Logs\Users folder.
    Device logs reports (ProgramData\SelfX\Reports), the status cache (ProgramData\SelfX\Cache) and the inventory file
    (ProgramData\SelfX\Inventory) are always deleted (with Logs\Users on -RemoveLogs) by the helper of SelfXService.exe, which opens every entry
    without following links and deletes through that handle; without the helper nothing is deleted by path. The HKLM Run entry of the status icon is removed. Open SelfX windows
    and status icons of all signed-in users (powershell.exe or pwsh.exe running Self_X.ps1 or
    SelfX_Tray.ps1 from InstallFolder or InstallFolder\App) are closed first, because they keep the install
    folder in use. Per-user settings and caches (HKCU\Software\SelfX,
    LOCALAPPDATA\SelfX) are not removed. The Windows event log SelfX (with its entries) and the source SelfXService are removed;
    a registration of the source in the Application log (older versions) is removed too, its old entries stay there.
    Install files locked by other programs are retried for up to 90 seconds;
    an empty install folder that is still in use is left behind and
    does not count as failure. A service that is only marked for deletion (still opened by
    another program such as the Services console) does not count as failure either.
    Writes ProgramData\SelfX\Logs\Uninstall.log when the Logs folder exists.
    Service availability is interrupted; Windows is not restarted. Exits 1 for missing
    administrator rights or remaining files/service, and 0 otherwise. Several deletion
    errors are suppressed, so exit 0 does not verify every shortcut or registry removal.

.NOTES
    Name    : Uninstall.ps1
    Package : SelfX Service
    Context : Installer (SYSTEM via Intune/SCCM)
    Version : 3.1.3

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               Both layouts: Tool_Config.xml, the delete helper and the open windows are found in App and Config
                                              and, for an installation of an older version, directly in InstallFolder; Tool_Config.xml is read
                                              without DTD
    3.1.0    2026-11-27  fubu2k               Removes the trust anchor HKLM\SOFTWARE\SelfX\Trust (written by Install.ps1); HKLM\SOFTWARE\SelfX\Support
                                              is kept
    3.1.0    2026-11-27  fubu2k               Removes the work folders InstallFolder.ConfigStage, .ConfigOld and .ConfigStage.Failed that an interrupted
                                              Install.ps1 -ConfigOnly can leave next to the install folder (delete helper, no link is followed)
    3.1.0    2026-11-28  fubu2k               Removes the Windows event log SelfX and the source SelfXService (also a registration of an older version in
                                              the Application log; its old entries stay there)
    3.1.0    2026-11-28  fubu2k               Also deletes ProgramData\SelfX\Inventory (inventory file of the service) with the delete helper
    3.1.0    2026-11-28  fubu2k               sc.exe with the full path of System32 (no search through PATH as SYSTEM)
    3.1.0    2026-11-29  fubu2k               Also ends a running request of the AI help (App\Assist\SelfX.Assist.exe, found by its path)
    3.1.0    2026-11-29  fubu2k               On-premises AI interface removed: no request of the AI help to end
    3.1.0    2026-11-29  fubu2k               Removes HKLM\SOFTWARE\SelfX\SearchIndex (LastResetUtc of the repair of the row Windows search)
    3.1.0    2026-11-29  fubu2k               Removes the shortcuts of SelfX under the configured name, SelfX Service and the old default name, but only a plain
                                              file that points to SelfX.exe of the install folder (before: only the configured name, without a check of the target)
    3.1.0    2026-11-30  fubu2k               An empty name in the list of shortcut names does not stop the uninstall (empty string allowed)
    3.1.1    2026-12-03  fubu2k               Also ends SelfX.exe of the install folder: with the status icon it keeps running as the host of the icon (B32)
    3.1.1    2026-12-03  fubu2k               B32 review: the processes are chosen by Select-SelfXUninstallProcess; SelfX.exe also by its program file
                                              (App\SelfX.exe or SelfX.exe of the old layout, whole path, without case)
    3.1.1    2026-12-03  fubu2k               R1-R: removes HKLM\SOFTWARE\SelfX\Diagnostics (key of the debug mode, created by Install.ps1)
    3.1.2    2026-12-03  fubu2k               R3: also removes the work folders of an interrupted update (InstallFolder.UpdateStage, .UpdateOld, .UpdateDone,
                                              .UpdateFailed) with the delete helper (no link is followed)
    3.1.3    2026-12-03  fubu2k               R3-R: the removal of the work folders is the function Remove-SelfXInstallWorkFolder (tested)
#>

[CmdletBinding()]
param(
	[string]$InstallFolder = (Join-Path $env:ProgramFiles 'SelfX'),
	[switch]$RemoveLogs
)

$ServiceName = 'SelfXService'
$UninstallKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\SelfX'
$DataFolder = Join-Path $env:ProgramData 'SelfX'

# Deletes a folder tree as SYSTEM without following junctions or symbolic links. Users own their subfolders of
# Logs\Users and can create links there; a recursive delete could otherwise reach files outside the tree.
# A link is removed itself (never its target); real files and folders are deleted bottom-up.
function Remove-SelfXOwnShortcut {
	# Removes the shortcut "<Name>.lnk" of a folder when, and only when, it is a plain shortcut file that points to a launcher program
	# of SelfX (the install folder). Returns 'Removed', 'Absent' or 'Kept: <reason>'; never throws. SYSTEM runs this in folders that only
	# administrators and SYSTEM can write (public desktop, machine Start Menu). The shortcut is read with WScript.Shell, which does not
	# follow it; a link in the place of the file or of the folder is neither followed nor removed, and so is a file that is no shortcut of SelfX.
	# Same text in Uninstall.ps1 (Test-ProductName.ps1 checks that both copies agree).
	param([Parameter(Mandatory = $true)][string]$Folder, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Name, [Parameter(Mandatory = $true)][string[]]$LauncherPath)
	$Clean = "$Name".Trim()
	If($Clean -eq '' -or $Clean.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0 -or $Clean -cne [IO.Path]::GetFileName($Clean) -or $Clean.EndsWith('.')) { return 'Kept: the name is not a plain file name' }
	$FolderItem = Get-Item -LiteralPath $Folder -Force -ErrorAction SilentlyContinue
	If($null -eq $FolderItem) { return 'Absent' }
	If(-not $FolderItem.PSIsContainer -or ($FolderItem.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return 'Kept: the folder is a link' }
	$Item = Get-Item -LiteralPath (Join-Path $FolderItem.FullName "$Clean.lnk") -Force -ErrorAction SilentlyContinue
	If($null -eq $Item) { return 'Absent' }
	If($Item.PSIsContainer -or ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return 'Kept: it is a folder or a link' }
	$Shell = $null
	Try
	{
		$Shell = New-Object -ComObject WScript.Shell
		$Target = "$($Shell.CreateShortcut($Item.FullName).TargetPath)"
		If($Target -eq '') { return 'Kept: it has no target' }
		$TargetFull = [IO.Path]::GetFullPath($Target)
		$Own = $false
		ForEach($Launcher in $LauncherPath) { If($TargetFull -eq [IO.Path]::GetFullPath($Launcher)) { $Own = $true } }
		If(-not $Own) { return 'Kept: it does not point to SelfX.exe of the install folder' }
		[IO.File]::Delete($Item.FullName)
		return 'Removed'
	}
	Catch { return "Kept: it could not be checked or removed ($($_.Exception.GetType().Name))" }
	Finally { If($null -ne $Shell) { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($Shell) } }
}
function Remove-SelfXAllShortcut {
	# Removes the shortcuts of SelfX with the given names (the configured name, the default name, the old default name) in the given folders.
	# Every shortcut passes the check of Remove-SelfXOwnShortcut (a plain shortcut file that points to SelfX.exe of the install folder).
	# Returns one line for each shortcut that was removed or kept; places without a shortcut give no line.
	param([Parameter(Mandatory = $true)][AllowEmptyString()][string[]]$Name, [Parameter(Mandatory = $true)][string[]]$Folder, [Parameter(Mandatory = $true)][string[]]$LauncherPath)
	$Seen = @{}
	ForEach($One in $Name)
	{
		If($null -eq $One -or $Seen.ContainsKey("$One".Trim().ToLowerInvariant())) { continue }
		$Seen["$One".Trim().ToLowerInvariant()] = $true
		ForEach($Place in $Folder)
		{
			$State = Remove-SelfXOwnShortcut -Folder $Place -Name $One -LauncherPath $LauncherPath
			If($State -ne 'Absent') { "Shortcut '$("$One".Trim())' in '$Place': $State." }
		}
	}
}
# Deletes a folder tree as SYSTEM without following junctions or symbolic links. Users own their subfolders of
# Logs\Users and can create links there; a recursive delete could otherwise reach files outside the tree.
# A link is removed itself (never its target); real files and folders are deleted bottom-up.
function Remove-SelfXTree
{
	param([Parameter(Mandatory = $true)][string]$Path)
	$item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
	If(-not $item) { return }
	If($item.Attributes -band [IO.FileAttributes]::ReparsePoint)
	{
		Try { If($item.PSIsContainer) { [IO.Directory]::Delete($Path) } Else { [IO.File]::Delete($Path) } } Catch {}
		return
	}
	If($item.PSIsContainer)
	{
		Try { $children = @([IO.Directory]::EnumerateFileSystemEntries($Path)) } Catch { $children = @() }
		ForEach($child in $children) { Remove-SelfXTree -Path $child }
	}
	Remove-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
}

# Deletes folders as SYSTEM with the helper of SelfXService.exe (/removetree:, class SafeTree): every entry is opened once
# without following links and deleted through that handle, so a user cannot redirect the delete with a junction between check
# and delete. Returns $true only for exit code 0 with the marker line; there is no fallback to a delete by path.
function Remove-SelfXTreeSafe
{
	param([Parameter(Mandatory = $true)][string]$Exe, [Parameter(Mandatory = $true)][string]$Path)
	If(-not (Test-Path -LiteralPath $Exe -PathType Leaf)) { Write-Output "Not deleted (delete helper missing): $Path"; return $false }
	$output = @(& $Exe "/removetree:$Path" 2>&1 | ForEach-Object { "$_" })
	If(($LASTEXITCODE -eq 0) -and (@($output | Where-Object { $_ -eq 'SELFX-SAFEDELETE-OK' }).Count -eq 1)) { return $true }
	Write-Output "Not deleted completely: $Path ($($output -join ' | '))"
	return $false
}

# Removes the work folders that Install.ps1 can leave next to the install folder (-ConfigOnly: .ConfigStage, .ConfigOld, .ConfigStage.Failed;
# update with a way back: .UpdateStage, .UpdateOld, .UpdateDone, .UpdateFailed) with the delete helper: a folder, a file, a junction or a
# link at their place is removed, a link is never followed. Returns the paths that were found.
function Remove-SelfXInstallWorkFolder
{
	param([Parameter(Mandatory = $true)][string]$InstallFolder, [Parameter(Mandatory = $true)][string]$SafeDeleteExe)
	ForEach($Suffix in @('.ConfigStage', '.ConfigOld', '.ConfigStage.Failed', '.UpdateStage', '.UpdateOld', '.UpdateDone', '.UpdateFailed'))
	{
		$WorkFolder = $InstallFolder.TrimEnd('\') + $Suffix
		If(Test-Path -LiteralPath $WorkFolder) { $null = Remove-SelfXTreeSafe -Exe $SafeDeleteExe -Path $WorkFolder; $WorkFolder }
	}
}

# Name of the log in which an event source is registered, '' when it is not registered (same as in Install.ps1).
function Get-SelfXEventSourceLog
{
	param([Parameter(Mandatory = $true)][string]$Source)
	If(-not [Diagnostics.EventLog]::SourceExists($Source)) { return '' }
	return "$([Diagnostics.EventLog]::LogNameFromSourceName($Source, '.'))"
}

function Test-SelfXEventLogExists
{
	param([Parameter(Mandatory = $true)][string]$LogName)
	return [Diagnostics.EventLog]::Exists($LogName)
}

# Removes the Windows event log SelfX with its entries and the source SelfXService; a source that an older version registered in
# another log (Application) is removed there too (only the registration: the old entries of that log stay). Returns a line for the log.
function Remove-SelfXEventLog
{
	param([string]$LogName = 'SelfX', [string]$Source = 'SelfXService')
	$done = New-Object System.Collections.Generic.List[string]
	Try
	{
		$SourceLog = Get-SelfXEventSourceLog -Source $Source
		If($SourceLog -and ($SourceLog -ne $LogName)) { Remove-EventLog -Source $Source -ErrorAction Stop; $done.Add("source $Source removed from '$SourceLog'") }
		If(Test-SelfXEventLogExists -LogName $LogName) { Remove-EventLog -LogName $LogName -ErrorAction Stop; $done.Add("log $LogName removed") }
	}
	Catch { return "The event log $LogName could not be removed completely: $($_.Exception.Message)" }
	If(-not $done.Count) { return "No event log $LogName to remove." }
	return "Windows event log: $($done -join '; ')."
}

$IsAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
If(-not $IsAdmin) { Write-Output 'Uninstall.ps1 must run with administrator rights.'; exit 1 }

# This script may run from the install folder, which is deleted below
Set-Location -LiteralPath $env:SystemRoot
[Environment]::CurrentDirectory = $env:SystemRoot

# Log next to Install.log (the folder exists after an installation and is readable only by administrators)
$Transcript = $false
If(Test-Path -LiteralPath (Join-Path $DataFolder 'Logs'))
{
	Try { Start-Transcript -Path (Join-Path $DataFolder 'Logs\Uninstall.log') -Append | Out-Null; $Transcript = $true } Catch {}
}

# Current layout (Config\Tool_Config.xml, App\SelfXService.exe) first, then the layout of older versions (directly in InstallFolder).
$ShortcutName = 'SelfX Service'
# The old default name (until 3.1.0): a shortcut of an update that was not cleaned is removed too (only with the check of the target).
$LegacyShortcutName = 'SelfX (Self fix)'
$ToolConfigFile = @((Join-Path $InstallFolder 'Config\Tool_Config.xml'), (Join-Path $InstallFolder 'Tool_Config.xml')) | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
If($ToolConfigFile)
{
	Try
	{
		$ToolConfig = New-Object System.Xml.XmlDocument
		$ToolConfig.XmlResolver = $null
		$XmlSettings = New-Object System.Xml.XmlReaderSettings
		$XmlSettings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
		$XmlSettings.XmlResolver = $null
		$XmlReader = [System.Xml.XmlReader]::Create($ToolConfigFile, $XmlSettings)
		Try { $ToolConfig.Load($XmlReader) } Finally { $XmlReader.Dispose() }
		$Name = $ToolConfig.GUI_Config.Shortcut_Name
		If(-not [string]::IsNullOrWhiteSpace($Name)) { $ShortcutName = $Name.Trim() }
	}
	Catch { Write-Output "Tool_Config.xml could not be read; the default shortcut name is used." }
}

$Service = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
If($Service)
{
	If($Service.Status -ne 'Stopped') { Stop-Service -Name $ServiceName -Force -ErrorAction SilentlyContinue }
	& (Join-Path ([Environment]::SystemDirectory) 'sc.exe') delete $ServiceName | Out-Null
	For($i = 0; ($i -lt 30) -and (Get-Service -Name $ServiceName -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Seconds 1 }
}
# The event log of the service (after the service has stopped, so it writes nothing any more). A failure does not fail the uninstallation.
Write-Output (Remove-SelfXEventLog)

# Check both shared shortcut locations even if installation created only one shortcut.
ForEach($Line in (Remove-SelfXAllShortcut -Name @($ShortcutName, 'SelfX Service', $LegacyShortcutName) -LauncherPath @((Join-Path $InstallFolder 'App\SelfX.exe'), (Join-Path $InstallFolder 'SelfX.exe')) -Folder @((Join-Path $env:PUBLIC 'Desktop'), (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs')))) { Write-Output $Line }

Remove-Item -Path $UninstallKey -Recurse -Force -ErrorAction SilentlyContinue
Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' -Name 'SelfXTray' -ErrorAction SilentlyContinue
# The trust anchor of Install.ps1 (mode and allowed signers, 64-bit view). HKLM\SOFTWARE\SelfX\Support (ticket routing, set by
# Intune) is not touched. After the removal a later installation starts without an anchor (mode Hash needs no -AllowHashMode).
Try
{
	$TrustBase = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry64)
	Try { $TrustBase.DeleteSubKeyTree('SOFTWARE\SelfX\Trust', $false) } Finally { $TrustBase.Dispose() }
}
Catch { Write-Output "The trust anchor HKLM\SOFTWARE\SelfX\Trust could not be removed: $($_.Exception.GetType().Name)" }
# Time of the last rebuild of the Windows search (LastResetUtc, written by SelfX_Search_ResetIndex.ps1 as SYSTEM; 64-bit view).
Try
{
	$SearchBase = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry64)
	Try { $SearchBase.DeleteSubKeyTree('SOFTWARE\SelfX\SearchIndex', $false) } Finally { $SearchBase.Dispose() }
}
Catch { Write-Output "HKLM\SOFTWARE\SelfX\SearchIndex could not be removed: $($_.Exception.GetType().Name)" }
# The key of the debug mode (DebugUntilUtc, created by Install.ps1; 64-bit view).
Try
{
	$DiagnosticsBase = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry64)
	Try { $DiagnosticsBase.DeleteSubKeyTree('SOFTWARE\SelfX\Diagnostics', $false) } Finally { $DiagnosticsBase.Dispose() }
}
Catch { Write-Output "HKLM\SOFTWARE\SelfX\Diagnostics could not be removed: $($_.Exception.GetType().Name)" }

# Close open SelfX windows and status icons of all signed-in users: they use the install folder (working
# directory, scripts) and would otherwise make the uninstallation fail. SelfX.exe /tray runs as long as the status icon runs
# (host of the icon, B32) and keeps App\SelfX.exe open.
# Pure: the processes of a Win32_Process list (Name, ProcessId, CommandLine, ExecutablePath) to end. PowerShell or SelfX.exe whose command
# line names a window, status icon or SelfX.exe of the install folder, and SelfX.exe whose program file is App\SelfX.exe or (old layout)
# SelfX.exe of the install folder, compared as a whole path without case (a relative command line has no folder). Never OwnId.
function Select-SelfXUninstallProcess {
	param([Parameter(Mandatory = $true)][string]$InstallFolder, [int]$OwnId = -1, [object[]]$Processes = @())
	$Folder = $InstallFolder.TrimEnd('\')
	$SelfXPattern = [regex]::Escape($InstallFolder.TrimEnd('\')) + '\\(App\\)?((Self_X|SelfX_Tray)\.ps1|SelfX\.exe)'
	$Launchers = @((Join-Path $Folder 'App\SelfX.exe'), (Join-Path $Folder 'SelfX.exe'))
	ForEach($Process in @($Processes))
	{
		If(($null -eq $Process) -or ($Process.ProcessId -eq $OwnId)) { continue }
		$Name = "$($Process.Name)"
		If(@('powershell.exe', 'pwsh.exe', 'SelfX.exe') -notcontains $Name) { continue }
		If("$($Process.CommandLine)" -match $SelfXPattern) { $Process; continue }
		If($Name -ine 'SelfX.exe') { continue }
		$Program = "$($Process.ExecutablePath)"
		If(-not $Program) { continue }
		ForEach($Launcher in $Launchers) { If([string]::Equals($Program, $Launcher, [StringComparison]::OrdinalIgnoreCase)) { $Process; break } }
	}
}
$SelfXProcesses = @(Select-SelfXUninstallProcess -InstallFolder $InstallFolder -OwnId $PID -Processes @(Get-CimInstance -ClassName Win32_Process -Filter "Name = 'powershell.exe' OR Name = 'pwsh.exe' OR Name = 'SelfX.exe'" -ErrorAction SilentlyContinue))
ForEach($Process in $SelfXProcesses)
{
	Stop-Process -Id $Process.ProcessId -Force -ErrorAction SilentlyContinue
	Write-Output "Closed SelfX process $($Process.ProcessId)."
}
If($SelfXProcesses.Count -gt 0) { Start-Sleep -Seconds 2 }

# Data of the users: Reports, Cache, Inventory and (with -RemoveLogs) Logs\Users are deleted by the handle-based helper while it still exists in
# the install folder. Users can create links in their own folders there; the helper never follows them (M1).
$SafeDeleteExe = Join-Path $InstallFolder 'App\SelfXService.exe'
If(-not (Test-Path -LiteralPath $SafeDeleteExe -PathType Leaf)) { $SafeDeleteExe = Join-Path $InstallFolder 'SelfXService.exe' }
$DataFoldersSafe = $true
$DataFolders = @((Join-Path $DataFolder 'Reports'), (Join-Path $DataFolder 'Cache'), (Join-Path $DataFolder 'Inventory'))
If($RemoveLogs) { $DataFolders += (Join-Path $DataFolder 'Logs\Users') }
ForEach($Folder in $DataFolders)
{
	If(-not (Remove-SelfXTreeSafe -Exe $SafeDeleteExe -Path $Folder)) { $DataFoldersSafe = $false }
}
# Work folders of an interrupted configuration update (Install.ps1 -ConfigOnly) and of an interrupted update (R3) lie next to the install folder.
$null = @(Remove-SelfXInstallWorkFolder -InstallFolder $InstallFolder -SafeDeleteExe $SafeDeleteExe)

# Other programs (e.g. an Explorer window) can still lock the folder or single files, so removal is retried
# for up to 90 seconds.
For($Attempt = 1; ($Attempt -le 45) -and (Test-Path -LiteralPath $InstallFolder); $Attempt++)
{
	Remove-Item -LiteralPath $InstallFolder -Recurse -Force -ErrorAction SilentlyContinue
	If(Test-Path -LiteralPath $InstallFolder) { Start-Sleep -Seconds 2 }
}
$RemainingFiles = @(Get-ChildItem -LiteralPath $InstallFolder -Recurse -Force -File -ErrorAction SilentlyContinue)
If((Test-Path -LiteralPath $InstallFolder) -and ($RemainingFiles.Count -eq 0))
{
	# Only empty folders are left (still in use by another program): nothing of SelfX remains.
	Write-Output "The empty folder '$InstallFolder' is still in use and remains until the next sign-out or restart."
}

# A service that another program still has open (e.g. the Services console) is only marked for deletion. It
# can no longer start (its file is gone) and disappears when that program closes it, so this is no failure.
$ServiceLeft = $false
If(Get-Service -Name $ServiceName -ErrorAction SilentlyContinue)
{
	& (Join-Path ([Environment]::SystemDirectory) 'sc.exe') delete $ServiceName | Out-Null
	If($LASTEXITCODE -eq 1072) { Write-Output "Service '$ServiceName' is marked for deletion and disappears when the last program closes it." }
	ElseIf(@(0, 1060) -notcontains $LASTEXITCODE) { $ServiceLeft = $true; Write-Output "Service '$ServiceName' could not be deleted (sc.exe exit code $LASTEXITCODE)." }
}

$ExitCode = 0
If(($RemainingFiles.Count -gt 0) -or $ServiceLeft)
{
	If($RemainingFiles.Count -gt 0) { Write-Output "Files in use: $(($RemainingFiles | Select-Object -ExpandProperty FullName) -join ', ')" }
	Write-Output 'SelfX could not be removed completely.'
	$ExitCode = 1
}
Else { Write-Output 'SelfX removed.' }
If($Transcript) { Stop-Transcript | Out-Null }
# What is left in ProgramData\SelfX belongs to SYSTEM and administrators only (the user folders were deleted above); the
# link-safe delete by path is enough for it. If the helper could not delete the user data, nothing is deleted by path.
If($RemoveLogs)
{
	If($DataFoldersSafe) { Remove-SelfXTree -Path $DataFolder }
	Else { Write-Output "ProgramData\SelfX was not deleted because the user data could not be removed safely." }
}
exit $ExitCode
