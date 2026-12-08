<#
.SYNOPSIS
    Close running Excel processes and reopen the discovered Excel executable.

.DESCRIPTION
    Runs as the signed-in user from the SelfX GUI. Finds the EXCEL.EXE processes of the user's
    session, retains the first executable path and terminates them. Unsaved workbook changes
    can be lost. Waits up to 15 seconds until Excel has stopped before launching the retained
    executable; workbooks are not explicitly reopened.
    Exits 0 after it started Excel, also when no Excel process existed (Excel is then started with the checked path). A missing path, failed termination or a surviving
    Excel process raise an error (exit 1) instead of starting another instance.
    Exit 3 = classic Excel is not installed (no valid program path, not running): nothing was done (the window shows
    "Not needed any more" with the NotNeeded text of the group Excel_Reboot).
    The program path is independent of the Office version, the bitness and the installation type and is checked (SelfXOffice.ps1,
    Stop-SelfXOfficeApp): below Program Files, no link; if no valid path is known, nothing is closed.
    Logs to ProgramData\SelfXService\Logs\Users\<SID> (SelfXLog.ps1).

.NOTES
    Name    : SelfX_Excel_Reboot.ps1
    Package : SelfX Service
    Context : User
    Version : 3.1.2

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    1.0.0    2026-10-28  Wolfgang Baeck       Initial version (based on SelfX_Word_Reboot.ps1)
    3.1.1    2026-12-02  fubu2k               B42 review: Excel installed but not running: started with the checked path and no argument (exit 0), not reported as a restart that did not happen
    3.1.1    2026-12-02  fubu2k               Not installed (no program found, not running): exit 3 instead of 0 (the window said Excel had restarted)
    3.1.2    2026-12-08  fubu2k               Comments only: folders ProgramFiles\SelfXService and ProgramData\SelfXService
#>

# Logging to ProgramData\SelfXService\Logs (SelfXLog.ps1 in the install folder); the action also works without it.
$SelfXLogScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXLog.ps1'
if (Test-Path -LiteralPath $SelfXLogScript) { . $SelfXLogScript; Initialize-SelfXLog -Component ([IO.Path]::GetFileNameWithoutExtension($PSCommandPath)) }
else { function Write-SelfXLog { param($Message, $Level) } }
trap { Write-SelfXLog "Failed: $($_.Exception.Message)" Error; break }

# The helper finds the program independent of the Office version and bitness and checks the path (SelfXOffice.ps1).
$officeHelper = Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXOffice.ps1'
if (-not (Test-Path -LiteralPath $officeHelper -PathType Leaf)) { throw 'SelfXOffice.ps1 is missing in the installation folder.' }
. $officeHelper

if (Test-SelfXOfficeAppMissing -Application Excel) {
	Write-SelfXLog 'Classic Excel is not installed (no program found, not running); nothing to restart.'
	exit 3
}
$result = Stop-SelfXOfficeApp -Application Excel -TimeoutSeconds 15
if (-not $result.WasRunning) {
	$startPath = Get-SelfXOfficeStartPath -Application Excel
	Start-Process -FilePath $startPath
	Write-SelfXLog "Excel is not running; started it ($startPath)."
	exit 0
}
Write-SelfXLog "Closed $($result.ProcessCount) Excel process(es) ($($result.Path))."
Start-Process -FilePath $result.Path
Write-SelfXLog 'Excel started again.'
exit 0
