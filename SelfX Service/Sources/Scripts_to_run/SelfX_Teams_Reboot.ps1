<#
.SYNOPSIS
    Close Microsoft Teams and start it again.

.DESCRIPTION
    Runs as the signed-in user from the SelfX GUI. Closes the Teams processes of the user's
    session: the new Teams (ms-teams.exe, Microsoft Store app MSTeams_8wekyb3d8bbwe) and the
    classic Teams (Teams.exe). Calls and unsaved Teams work end. Waits until Teams has closed
    (at most 15 seconds) and starts it again: the new Teams through its app ID (shell:AppsFolder),
    the classic Teams through its executable, but only when that is Microsoft\Teams\current\Teams.exe
    below Program Files or, while the action does not run elevated, of the own profile (SelfXOffice.ps1,
    Get-SelfXClassicTeamsPath); a process named Teams elsewhere is closed and not started again.
    Starts the new Teams also when Teams was not running. Does not clear Teams caches or restart Windows.
    Logs to ProgramData\SelfXService\Logs\Users\<SID> (SelfXLog.ps1).
    Exit 0 = Teams started again; exit 1 = error.

.NOTES
    Name    : SelfX_Teams_Reboot.ps1
    Package : SelfX Service
    Context : User
    Version : 2.6.2

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    1.0.0    2022-10-04  Damien Van Robaeys   Initial version (SelfX Standard / SelfX Admin)
    2.6.1    2026-12-08  fubu2k               Comments only: folders ProgramFiles\SelfXService and ProgramData\SelfXService
    2.6.2    2026-12-13  fubu2k               F23: the classic Teams is started again only from a fixed program place (Get-SelfXClassicTeamsPath, SelfXOffice.ps1), never from any process named Teams
#>

# Logging to ProgramData\SelfXService\Logs (SelfXLog.ps1 in the install folder); the action also works without it.
$SelfXLogScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXLog.ps1'
if (Test-Path -LiteralPath $SelfXLogScript) { . $SelfXLogScript; Initialize-SelfXLog -Component ([IO.Path]::GetFileNameWithoutExtension($PSCommandPath)) }
else { function Write-SelfXLog { param($Message, $Level) } }
trap { Write-SelfXLog "Failed: $($_.Exception.Message)" Error; break }

# The helper checks the program path of the classic Teams before it is started again (SelfXOffice.ps1, Get-SelfXClassicTeamsPath).
$officeHelper = Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXOffice.ps1'
if (-not (Test-Path -LiteralPath $officeHelper -PathType Leaf)) { throw 'SelfXOffice.ps1 is missing in the installation folder.' }
. $officeHelper

$session = (Get-Process -Id $PID).SessionId
function Get-SelfXTeamsProcesses { @(Get-Process -Name 'ms-teams', 'msteams', 'Teams' -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $session }) }

$teams = Get-SelfXTeamsProcesses
$newTeams = [bool]($teams | Where-Object { $_.ProcessName -in @('ms-teams', 'msteams') })
# F23: any account can start a program named Teams in this session; it is started again only from a fixed place of the classic Teams.
$classicProcessPath = $teams | Where-Object { $_.ProcessName -eq 'Teams' -and $_.Path } | Select-Object -First 1 -ExpandProperty Path
$classicPath = Get-SelfXClassicTeamsPath -ProcessPath $classicProcessPath
if ($classicProcessPath -and -not $classicPath) { Write-SelfXLog 'A process named Teams does not run from a program place of the classic Teams (or this action runs elevated); it is closed but not started again.' Warning }
Write-SelfXLog "Closing $($teams.Count) Teams process(es) (new Teams: $newTeams; classic: $([bool]$classicPath))."
$teams | Stop-Process -Force -ErrorAction SilentlyContinue
for ($i = 0; $i -lt 15 -and (Get-SelfXTeamsProcesses).Count; $i++) { Start-Sleep -Seconds 1 }

if ($classicPath -and -not $newTeams) {
	Start-Process -FilePath $classicPath
	Write-SelfXLog "Classic Teams started again ($classicPath)."
} else {
	# The new Teams is a packaged app: it is started through its app ID, not through its executable.
	Start-Process -FilePath (Join-Path $env:SystemRoot 'explorer.exe') -ArgumentList 'shell:AppsFolder\MSTeams_8wekyb3d8bbwe!MSTeams'
	Write-SelfXLog 'New Teams started again.'
}
exit 0
