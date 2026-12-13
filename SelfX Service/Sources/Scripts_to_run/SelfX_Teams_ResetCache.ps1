<#
.SYNOPSIS
    Close Teams, remove the classic and new Teams cache data and start Teams again.

.DESCRIPTION
    Runs as the signed-in user from the SelfX GUI. Closes the Teams processes of the user's
    session (new Teams ms-teams.exe and classic Teams.exe), waits until they have closed (at most
    15 seconds), removes selected cache folders under APPDATA\Microsoft\Teams (classic Teams) and
    the content of LOCALAPPDATA\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams (new
    Teams). Starts Teams again: the new Teams through its app ID, the classic Teams through its
    executable, but only when that is Microsoft\Teams\current\Teams.exe below Program Files or, while the
    action does not run elevated, of the own profile (SelfXOffice.ps1, Get-SelfXClassicTeamsPath); a
    process named Teams elsewhere is closed and not started again. Active calls and unsaved work end;
    caches are rebuilt and signing in again may be required. Items that cannot be removed are logged;
    the action continues.
    Logs to ProgramData\SelfXService\Logs\Users\<SID> (SelfXLog.ps1).
    Exit 0 = done; exit 1 = at least one cache item could not be removed; exit 3 = Teams is not installed (no Teams process of
    this session, no data folder of the new or the classic Teams): nothing was done (the window shows "Not needed any more" with
    the NotNeeded text of the group Teams_ResetCache).

.NOTES
    Name    : SelfX_Teams_ResetCache.ps1
    Package : SelfX Service
    Context : User
    Version : 3.1.3

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    1.0.0    2022-10-04  Damien Van Robaeys   Initial version (SelfX Standard / SelfX Admin)
    3.1.1    2026-12-02  fubu2k               Not installed (no Teams process, no data folder): exit 3 instead of 0 (the window said Teams had started again)
    3.1.2    2026-12-08  fubu2k               Comments only: folders ProgramFiles\SelfXService and ProgramData\SelfXService
    3.1.3    2026-12-13  fubu2k               F23: the classic Teams is started again only from a fixed program place (Get-SelfXClassicTeamsPath), never from any process named Teams
#>

# Logging to ProgramData\SelfXService\Logs (SelfXLog.ps1 in the install folder); the action also works without it.
$SelfXLogScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXLog.ps1'
if (Test-Path -LiteralPath $SelfXLogScript) { . $SelfXLogScript; Initialize-SelfXLog -Component ([IO.Path]::GetFileNameWithoutExtension($PSCommandPath)) }
else { function Write-SelfXLog { param($Message, $Level) } }
trap { Write-SelfXLog "Failed: $($_.Exception.Message)" Error; break }

# The helper tells whether the app is installed (no network query) and has the process functions of the own session (SelfXOffice.ps1).
$officeHelper = Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXOffice.ps1'
if (-not (Test-Path -LiteralPath $officeHelper -PathType Leaf)) { throw 'SelfXOffice.ps1 is missing in the installation folder.' }
. $officeHelper
if (-not (Test-SelfXTeamsInstalled)) {
	Write-SelfXLog 'Teams is not installed (no Teams process, no data folder of the new or the classic Teams); nothing to reset.'
	exit 3
}

$teamsClassicPath = Join-Path $env:APPDATA 'Microsoft\Teams'
$newTeamsCachePath = Join-Path $env:LOCALAPPDATA 'Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams'
$session = (Get-Process -Id $PID).SessionId
function Get-SelfXTeamsProcesses { @(Get-Process -Name 'ms-teams', 'msteams', 'Teams' -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $session }) }

# Stop Teams before cleanup to reduce locked cache files and immediate cache rewrites.
$teams = Get-SelfXTeamsProcesses
$newTeams = [bool]($teams | Where-Object { $_.ProcessName -in @('ms-teams', 'msteams') })
# F23: any account can start a program named Teams in this session; it is started again only from a fixed place of the classic Teams.
$classicProcessPath = $teams | Where-Object { $_.ProcessName -eq 'Teams' -and $_.Path } | Select-Object -First 1 -ExpandProperty Path
$classicExe = Get-SelfXClassicTeamsPath -ProcessPath $classicProcessPath
if ($classicProcessPath -and -not $classicExe) { Write-SelfXLog 'A process named Teams does not run from a program place of the classic Teams (or this action runs elevated); it is closed but not started again.' Warning }
Write-SelfXLog "Closing $($teams.Count) Teams process(es)."
$teams | Stop-Process -Force -ErrorAction SilentlyContinue
for ($i = 0; $i -lt 15 -and (Get-SelfXTeamsProcesses).Count; $i++) { Start-Sleep -Seconds 1 }

$failed = 0
$items = @()
if (Test-Path -LiteralPath $teamsClassicPath) {
	$items += @(Get-ChildItem -LiteralPath $teamsClassicPath -Directory -Force |
		Where-Object { $_.Name -in @('application cache', 'blob storage', 'databases', 'GPUcache', 'IndexedDB', 'Local Storage', 'tmp') })
}
# New Teams stores its disposable cache separately from the classic desktop client.
if (Test-Path -LiteralPath $newTeamsCachePath) { $items += @(Get-ChildItem -LiteralPath $newTeamsCachePath -Force) }
foreach ($item in $items) {
	try { Remove-Item -LiteralPath $item.FullName -Recurse -Force -ErrorAction Stop }
	catch { $failed++; Write-SelfXLog "Could not remove $($item.FullName): $($_.Exception.Message)" Warning }
}
Write-SelfXLog "Cache: $($items.Count - $failed) of $($items.Count) item(s) removed."

if ($classicExe -and -not $newTeams) {
	Start-Process -FilePath $classicExe
	Write-SelfXLog "Classic Teams started again ($classicExe)."
} elseif ($newTeams -or (Test-Path -LiteralPath (Join-Path $env:LOCALAPPDATA 'Packages\MSTeams_8wekyb3d8bbwe'))) {
	# The new Teams is a packaged app: it is started through its app ID, not through its executable.
	Start-Process -FilePath (Join-Path $env:SystemRoot 'explorer.exe') -ArgumentList 'shell:AppsFolder\MSTeams_8wekyb3d8bbwe!MSTeams'
	Write-SelfXLog 'New Teams started again.'
}
if ($failed) { exit 1 }
exit 0
