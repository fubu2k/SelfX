<#
.SYNOPSIS
    Close classic Microsoft Outlook and start it again.

.DESCRIPTION
    Runs as the signed-in user from the SelfX GUI. Closes the OUTLOOK.EXE processes of the user's
    session, retains the executable path, waits until Outlook has closed (at most 30 seconds) and
    starts Outlook again. Mails that are being written and not saved as a draft are lost; Outlook can
    check its data file after a forced close, so the first start may take longer. Nothing is deleted
    or reset (profile, data files and add-ins stay unchanged). The new Outlook (olk.exe) is not
    affected. Does not restart Windows.
    The program path is independent of the Office version, the bitness and the installation type and is checked (SelfXOffice.ps1,
    Stop-SelfXOfficeApp): below Program Files, no link; if no valid path is known, nothing is closed.
    Logs to ProgramData\SelfXService\Logs\Users\<SID> (SelfXLog.ps1).
    Exit 0 = Outlook restarted, or started because it was not running (also when only the new Outlook ran); exit 1 = Outlook could not be closed; exit 3 = classic Outlook is not installed (no
    valid program path, not running): nothing was done (the window shows "Not needed any more" with the NotNeeded text of the group).

.NOTES
    Name    : SelfX_Outlook_Reboot.ps1
    Package : SelfX Service
    Context : User
    Version : 3.1.2

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.1    2026-12-02  fubu2k               B42 review: classic Outlook installed but not running (also when only the new Outlook runs): started with the checked path and no argument (exit 0)
    3.1.1    2026-12-02  fubu2k               Not installed (no program found, not running): exit 3 instead of 0 (the window said Outlook had restarted)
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

if (Test-SelfXOfficeAppMissing -Application Outlook) {
	Write-SelfXLog 'Classic Outlook is not installed (no program found, not running); nothing to restart.'
	exit 3
}
$result = Stop-SelfXOfficeApp -Application Outlook -TimeoutSeconds 30
if (-not $result.WasRunning) {
	# Classic Outlook is installed but does not run. It is started, also when only the new Outlook (olk.exe) runs: the user said Yes
	# to starting Outlook, and "not installed" or a success without a start would both be wrong. The new Outlook is not touched.
	$onlyNewOutlook = @(Get-SelfXOwnSessionProcess -Name 'olk').Count -gt 0
	$startPath = Get-SelfXOfficeStartPath -Application Outlook
	Start-Process -FilePath $startPath
	if ($onlyNewOutlook) { Write-SelfXLog "Classic Outlook is not running (only the new Outlook is); started classic Outlook ($startPath). The new Outlook was not touched." }
	else { Write-SelfXLog "Outlook is not running; started it ($startPath)." }
	exit 0
}
Write-SelfXLog "Closed $($result.ProcessCount) Outlook process(es) ($($result.Path))."
Start-Process -FilePath $result.Path
Write-SelfXLog 'Outlook started again.'
exit 0
