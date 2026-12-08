<#
.SYNOPSIS
    Start OneDrive when it is not running.

.DESCRIPTION
    Runs as the signed-in user from the SelfX GUI. Finds OneDrive.exe in LOCALAPPDATA\Microsoft\
    OneDrive (per-user install) or under Program Files (machine-wide install) and starts it when
    no OneDrive process of the user's session is running. Starting OneDrive resumes syncing and
    network traffic. Does not reset its state or delete files.
    Logs to ProgramData\SelfXService\Logs\Users\<SID> (SelfXLog.ps1).
    Exit 0 = OneDrive runs; exit 3 = OneDrive is not installed (no OneDrive.exe in the profile or below Program Files): nothing was
    started (the window shows "Not needed any more").

.NOTES
    Name    : SelfX_OneDrive_Run.ps1
    Package : SelfX Service
    Context : User
    Version : 3.1.2

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    1.0.0    2022-10-04  Damien Van Robaeys   Initial version (SelfX Standard / SelfX Admin)
    3.1.1    2026-12-02  fubu2k               Not installed (no OneDrive.exe): exit 3 instead of the error exit 1
    3.1.2    2026-12-08  fubu2k               Comments only: folders ProgramFiles\SelfXService and ProgramData\SelfXService
#>

# Logging to ProgramData\SelfXService\Logs (SelfXLog.ps1 in the install folder); the action also works without it.
$SelfXLogScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXLog.ps1'
if (Test-Path -LiteralPath $SelfXLogScript) { . $SelfXLogScript; Initialize-SelfXLog -Component ([IO.Path]::GetFileNameWithoutExtension($PSCommandPath)) }
else { function Write-SelfXLog { param($Message, $Level) } }
trap { Write-SelfXLog "Failed: $($_.Exception.Message)" Error; break }

# The helper finds OneDrive.exe (no network query) and has the process functions of the own session (SelfXOffice.ps1).
$officeHelper = Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXOffice.ps1'
if (-not (Test-Path -LiteralPath $officeHelper -PathType Leaf)) { throw 'SelfXOffice.ps1 is missing in the installation folder.' }
. $officeHelper

$session = (Get-Process -Id $PID).SessionId
if (Get-Process -Name OneDrive -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $session }) {
	Write-SelfXLog 'OneDrive is already running.'
	exit 0
}
$oneDrive = Get-SelfXOneDrivePath
if (-not $oneDrive) {
	Write-SelfXLog 'OneDrive is not installed (no OneDrive.exe in the profile or below Program Files); nothing to start.'
	exit 3
}
Start-Process -FilePath $oneDrive
Write-SelfXLog "OneDrive started ($oneDrive)."
exit 0
