<#
.SYNOPSIS
    Reset OneDrive and start its synchronization client again in the background.

.DESCRIPTION
    Runs as the signed-in user from the SelfX GUI. Finds OneDrive.exe: the path of the running
    process of the user's session, otherwise LOCALAPPDATA\Microsoft\OneDrive (per-user install)
    or the machine-wide install under Program Files. Closes the OneDrive processes of the user's
    session and runs "OneDrive.exe /reset", which closes OneDrive and rebuilds its local
    synchronization state. Waits thirty seconds and starts OneDrive with /background.
    The reset can cause a full resynchronization; it does not delete cloud files. Files that
    were not yet uploaded stay in the OneDrive folder.
    Logs to ProgramData\SelfXService\Logs\Users\<SID> (SelfXLog.ps1).
    Exit 0 = reset done and OneDrive started; exit 3 = OneDrive is not installed (no OneDrive.exe in the profile or below Program
    Files, not running): nothing was done (the window shows "Not needed any more").

.NOTES
    Name    : SelfX_OneDrive_Reset.ps1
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
$running = @(Get-Process -Name OneDrive -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $session })
$oneDrive = Get-SelfXOneDrivePath -ProcessPath @($running | ForEach-Object { $_.Path })
if (-not $oneDrive) {
	Write-SelfXLog 'OneDrive is not installed (no OneDrive.exe in the profile or below Program Files); nothing was reset.'
	exit 3
}
Write-SelfXLog "OneDrive: $oneDrive; $($running.Count) running process(es)."
if ($running.Count) { $running | Stop-Process -Force -ErrorAction SilentlyContinue }
$reset = Start-Process -FilePath $oneDrive -ArgumentList '/reset' -PassThru
# Wait only for the reset process (Start-Process -Wait would also wait for a OneDrive it starts again).
if ($reset.WaitForExit(120000)) { Write-SelfXLog 'OneDrive /reset finished.' } else { Write-SelfXLog 'OneDrive /reset still runs after 2 minutes.' Warning }
# Give the reset time to rebuild local state before starting background synchronization.
Start-Sleep -Seconds 30
if (-not (Get-Process -Name OneDrive -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $session })) {
	Start-Process -FilePath $oneDrive -ArgumentList '/background'
	Write-SelfXLog 'OneDrive started again (/background).'
} else {
	Write-SelfXLog 'OneDrive was already started again by the reset.'
}
exit 0
