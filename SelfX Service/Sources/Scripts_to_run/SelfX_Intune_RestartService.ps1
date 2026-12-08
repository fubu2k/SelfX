<#
.SYNOPSIS
    Force-restart the Intune Management Extension service.

.DESCRIPTION
    Runs non-interactively as LOCAL SYSTEM through the local SelfX service and named pipe
    "SelfX.Service". Force-restarts IntuneManagementExtension; dependent services can be
    affected by the forced stop. After the start the extension checks in with Intune again
    (Win32 apps, scripts, remediations). Running app installations and scripts handled by the
    extension may be interrupted. Does not restart Windows or the SelfX service.
    Logs to ProgramData\SelfXService\Logs (SelfXLog.ps1).
    Exit 0 = the service runs again; exit 1 = restart failure; exit 3 = the service does not exist (the Intune Management Extension is
    not installed yet): nothing was done (the window shows "Not needed any more" with the NotNeeded text of the group Intune_Restart).

.NOTES
    Name    : SelfX_Intune_RestartService.ps1
    Package : SelfX Service
    Context : System
    Version : 3.1.2

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    1.0.0    2022-10-04  Damien Van Robaeys   Initial version (SelfX Standard / SelfX Admin)
    3.1.1    2026-12-02  fubu2k               Service missing: exit 3 (not needed) instead of the error exit 1 (the window advised a device restart)
    3.1.2    2026-12-08  fubu2k               Comments only: folders ProgramFiles\SelfXService and ProgramData\SelfXService
#>

# Logging to ProgramData\SelfXService\Logs (SelfXLog.ps1 in the install folder); the action also works without it.
$SelfXLogScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXLog.ps1'
if (Test-Path -LiteralPath $SelfXLogScript) { . $SelfXLogScript; Initialize-SelfXLog -Component ([IO.Path]::GetFileNameWithoutExtension($PSCommandPath)) }
else { function Write-SelfXLog { param($Message, $Level) } }
trap { Write-SelfXLog "Failed: $($_.Exception.Message)" Error; break }

if (-not (Get-Service -Name IntuneManagementExtension -ErrorAction SilentlyContinue)) {
	Write-SelfXLog 'The Intune Management Extension service is not installed on this device; nothing to restart.'
	exit 3
}
Write-SelfXLog "IntuneManagementExtension before the restart: $((Get-Service -Name IntuneManagementExtension -ErrorAction Stop).Status)"
# Force permits stopping dependent services; failures must reach the service caller.
Restart-Service -Name IntuneManagementExtension -Force -ErrorAction Stop
$status = (Get-Service -Name IntuneManagementExtension -ErrorAction Stop).Status
Write-SelfXLog "IntuneManagementExtension after the restart: $status"
Write-Output "IntuneManagementExtension: $status"
if ("$status" -ne 'Running') { exit 1 }
exit 0
