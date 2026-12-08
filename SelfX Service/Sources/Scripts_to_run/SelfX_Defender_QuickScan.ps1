<#
.SYNOPSIS
    Run a Microsoft Defender quick scan and report whether it found threats.

.DESCRIPTION
    Runs non-interactively as LOCAL SYSTEM through the local SelfX service and named pipe "SelfX.Service" when the
    user confirms the action. Starts a quick scan (CIM MSFT_MpScan.Start, ScanType 1 = quick scan, as Start-MpScan
    -ScanType QuickScan) and waits until it has finished. Afterwards the detections of Defender since the start of
    the scan are read (MSFT_MpThreatDetection, MSFT_MpThreat). The scan covers the whole device, so a threat can lie in
    the files of another user. The output of the script gives only the number of the threats and points to Windows
    Security; the script log gives the number. Neither names a threat or a file path, and no
    error text of Windows or Defender is written to the output or the log (only the type of the exception), because
    both reach the report of the user who started the scan. SelfX does not remove, quarantine or release anything
    itself; what Defender does with a threat follows the policy of the device. Does not change Defender settings, does not update the signatures, does
    not restart Windows and does not sign out the user.
    The scan can take several minutes and slows the device down meanwhile; the service allows 40 minutes
    (TimeoutSeconds in the catalogue). Defender must be the active antivirus (another antivirus product, a stopped
    service or switched-off protection gives exit 1).
    Logs to ProgramData\SelfXService\Logs (SelfXLog.ps1).
    Exit 0 = scan finished, no threats found; exit 1 = scan could not be run or failed;
    exit 2 = scan finished and Defender detected threats (details in Windows Security).

.NOTES
    Name    : SelfX_Defender_QuickScan.ps1
    Package : SelfX Service
    Context : System
    Version : 2.8.17

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    1.0.0    2022-10-04  Damien Van Robaeys   Initial version (SelfX Standard / SelfX Admin, full scan)
    2.8.16   2026-12-04  fubu2k               No threat names in the output and the log (they can come from files of other users): the number
                                              only. Errors: the type of the exception instead of its text
    2.8.17   2026-12-08  fubu2k               Comments only: folders ProgramFiles\SelfXService and ProgramData\SelfXService
#>

# Logging to ProgramData\SelfXService\Logs (SelfXLog.ps1 in the install folder); the action also works without it.
$SelfXLogScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXLog.ps1'
if (Test-Path -LiteralPath $SelfXLogScript) { . $SelfXLogScript; Initialize-SelfXLog -Component ([IO.Path]::GetFileNameWithoutExtension($PSCommandPath)) }
else { function Write-SelfXLog { param($Message, $Level) } }

$ErrorActionPreference = 'Stop'
try {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXDefender.ps1')
    $status = Get-SelfXDefenderStatus
    if (-not $status -or -not $status.AMServiceEnabled -or -not $status.AntivirusEnabled) {
        # A fixed text of this script (no text of Windows): it may be shown as it is.
        $text = 'Microsoft Defender Antivirus is not active on this device (another antivirus product may be in use).'
        Write-SelfXLog "Defender quick scan failed: $text" Error
        Write-Output "Defender quick scan failed: $text"
        exit 1
    }
    Write-SelfXLog "Defender running mode: $($status.AMRunningMode); signature version $($status.AntivirusSignatureVersion)."

    # Detections are counted from one minute before the start (clock differences between Defender and this script).
    $since = (Get-Date).AddMinutes(-1)
    Write-SelfXLog 'Quick scan started.'
    Start-SelfXDefenderQuickScan
    Write-SelfXLog 'Quick scan finished.'

    $threats = @(Get-SelfXDefenderDetection -Since $since)
    if ($threats.Count) {
        # The scan covers the whole device: a threat can lie in the files of another user. Output and log carry no name (they reach the
        # report of the user who started the scan); Windows Security shows the details to the user and the administrator.
        Write-SelfXLog "Defender detected $($threats.Count) threat(s) during the quick scan." Warning
        Write-Output "Defender detected $($threats.Count) threat(s) during the quick scan. Details are in Windows Security."
        exit 2
    }
    Write-SelfXLog 'No threats found.'
    Write-Output 'Quick scan finished, no threats found.'
    exit 0
} catch {
    # Only the type: the text of an exception from CIM or Defender can hold a path or a name of another user.
    $text = "Defender quick scan failed ($($_.Exception.GetType().Name))."
    Write-SelfXLog $text Error
    Write-Output $text
    exit 1
}
