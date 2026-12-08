<#
.SYNOPSIS
    Empty the recycle bin and remove files from the user temporary folder.

.DESCRIPTION
    Runs as the signed-in user from the SelfX GUI. Empties the recycle bin of the user without
    confirmation, then removes the items under the current TEMP directory. Deleted files cannot
    be restored from the recycle bin; temporary files still needed by running applications may
    be lost. Files in use or inaccessible to the user remain (normal for TEMP) and are only
    counted in the log. Does not close applications or restart Windows.
    Freed space: the size of every file that was deleted below TEMP (all levels); what remains
    (files in use, folders that could not be removed) is subtracted. The recycle bin is not
    counted (Windows reports no size for it). The window reads the size from the single output
    line SELFX_FREED_BYTES=<number> and names it in the result.
    Logs to ProgramData\SelfXService\Logs\Users\<SID> (SelfXLog.ps1).
    Exit 0 = done (also when files in use remain).

.NOTES
    Name    : SelfX_Device_DeviceSlow.ps1
    Package : SelfX Service
    Context : User
    Version : 3.1.2

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    1.0.0    2022-10-04  Damien Van Robaeys   Initial version (SelfX Standard / SelfX Admin)
    3.1.1    2026-12-02  fubu2k               Freed space counts all deleted files below TEMP (not only the first level) minus what
                                              remains; result line SELFX_FREED_BYTES for the window; locked items no longer stop the
                                              removal of the rest of a folder
    3.1.1    2026-12-03  fubu2k               B45 review: progress output off, one output line
    3.1.2    2026-12-08  fubu2k               Comments only: folders ProgramFiles\SelfXService and ProgramData\SelfXService
#>

# Logging to ProgramData\SelfXService\Logs (SelfXLog.ps1 in the install folder); the action also works without it.
$SelfXLogScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXLog.ps1'
if (Test-Path -LiteralPath $SelfXLogScript) { . $SelfXLogScript; Initialize-SelfXLog -Component ([IO.Path]::GetFileNameWithoutExtension($PSCommandPath)) }
else { function Write-SelfXLog { param($Message, $Level) } }
trap { Write-SelfXLog "Failed: $($_.Exception.Message)" Error; break }
# The window reads stdout only after the end of the process: no progress or other output may fill the pipe.
$ProgressPreference = 'SilentlyContinue'

# Recycle-bin removal is permanent and intentionally skips interactive confirmation. Windows PowerShell
# reports an error for an empty recycle bin, which is not a failure of this action.
try {
	Clear-RecycleBin -Force -Confirm:$false -ErrorAction Stop
	Write-SelfXLog 'Recycle bin emptied.'
} catch {
	Write-SelfXLog "Recycle bin: $($_.Exception.Message) (empty or not accessible)."
}

# Size of all files below a folder or of one file; links are not followed (PowerShell 7 lists but does not enter them) and not counted.
function Get-SelfXTreeBytes {
	param([string]$Path)
	$item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
	if ($null -eq $item) { return [long]0 }
	if (-not $item.PSIsContainer) { return [long]$item.Length }
	if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { return [long]0 }
	$sum = [long]0
	foreach ($file in @(Get-ChildItem -LiteralPath $Path -Recurse -Force -File -ErrorAction SilentlyContinue)) {
		if (-not ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)) { $sum += [long]$file.Length }
	}
	return $sum
}

# Locked or inaccessible temporary files remain; this is expected while applications are running. Every item is measured before and after
# its removal: the freed space is the difference, so a folder that could only be partly emptied counts only what really went.
# Errors are collected silently (one locked file must not stop the removal of the rest of the folder) and the item is checked afterwards.
$removed = 0; $kept = 0; [long]$bytes = 0
foreach ($item in @(Get-ChildItem -LiteralPath $env:TEMP -Force -ErrorAction SilentlyContinue)) {
	$before = Get-SelfXTreeBytes $item.FullName
	Remove-Item -LiteralPath $item.FullName -Recurse -Force -ErrorAction SilentlyContinue
	if (Test-Path -LiteralPath $item.FullName) {
		$kept++
		$bytes += [math]::Max([long]0, $before - (Get-SelfXTreeBytes $item.FullName))
	} else {
		$removed++
		$bytes += $before
	}
}
Write-SelfXLog ("TEMP: {0} item(s) removed, {1:N1} MB freed (all files, including subfolders), {2} item(s) in use or not accessible." -f $removed, ($bytes / 1MB), $kept)
# The only output of the script: the window shows the size in the result (digits only, parsed strictly there).
Write-Output "SELFX_FREED_BYTES=$bytes"
exit 0
