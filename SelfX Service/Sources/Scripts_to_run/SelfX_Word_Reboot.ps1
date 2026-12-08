<#
.SYNOPSIS
    Close Microsoft Word and start it again.

.DESCRIPTION
    Runs as the signed-in user from the SelfX GUI. Closes the WINWORD.EXE processes of the user's
    session, retains the executable path, waits until Word has closed (at most 15 seconds) and
    starts Word again. Documents are not explicitly reopened (Word offers its document recovery);
    unsaved changes can be lost. Does not restart Windows.
    The program path is independent of the Office version, the bitness and the installation type and is checked (SelfXOffice.ps1,
    Stop-SelfXOfficeApp): below Program Files, no link; if no valid path is known, nothing is closed.
    Logs to ProgramData\SelfXService\Logs\Users\<SID> (SelfXLog.ps1).
    Exit 0 = Word restarted, or started because it was not running; exit 1 = Word could not be closed; exit 3 = classic Word is not installed (no
    valid program path, not running): nothing was done (the window shows "Not needed any more" with the NotNeeded text of the group).

.NOTES
    Name    : SelfX_Word_Reboot.ps1
    Package : SelfX Service
    Context : User
    Version : 3.1.2

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    1.0.0    2022-10-04  Damien Van Robaeys   Initial version (SelfX Standard / SelfX Admin)
    3.1.1    2026-12-02  fubu2k               B42 review: Word installed but not running: started with the checked path and no argument (exit 0), not reported as a restart that did not happen
    3.1.1    2026-12-02  fubu2k               Not installed (no program found, not running): exit 3 instead of 0 (the window said Word had restarted)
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

if (Test-SelfXOfficeAppMissing -Application Word) {
	Write-SelfXLog 'Classic Word is not installed (no program found, not running); nothing to restart.'
	exit 3
}
$result = Stop-SelfXOfficeApp -Application Word -TimeoutSeconds 15
if (-not $result.WasRunning) {
	$startPath = Get-SelfXOfficeStartPath -Application Word
	Start-Process -FilePath $startPath
	Write-SelfXLog "Word is not running; started it ($startPath)."
	exit 0
}
Write-SelfXLog "Closed $($result.ProcessCount) Word process(es) ($($result.Path))."
Start-Process -FilePath $result.Path
Write-SelfXLog 'Word started again.'
exit 0
