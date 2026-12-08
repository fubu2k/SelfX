<#
.SYNOPSIS
    Close Firefox and remove selected cache and site data from its profiles.

.DESCRIPTION
    Force-stops the firefox processes of the signed-in user's own session (other sessions are not touched) and waits two seconds, then visits every profile
    directory under LOCALAPPDATA\Mozilla\Firefox\Profiles and APPDATA\Mozilla\Firefox\Profiles.
    Removes selected cache folders, cookies.sqlite and web-storage databases as the signed-in
    user from the SelfX GUI. Firefox windows close and unsaved browser work may be lost;
    deleted cookies and site data can require signing in again. Items that cannot be removed
    are logged; the action continues with the next item.
    Logs to ProgramData\SelfXService\Logs\Users\<SID> (SelfXLog.ps1).
    Exit 0 = done; exit 1 = at least one item could not be removed; exit 3 = Firefox is not installed (no process of this session, no
    program, no data folder of the user): nothing was done (the window shows "Not needed any more").

.NOTES
    Name    : SelfX_Browser_ClearFirefoxCache.ps1
    Package : SelfX Service
    Context : User
    Version : 3.1.2

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    1.0.0    2022-10-04  Damien Van Robaeys   Initial version (SelfX Standard / SelfX Admin)
    3.1.1    2026-12-02  fubu2k               Not installed (no process, program or data folder): exit 3 instead of 0 (the window said the browser data was deleted)
    3.1.2    2026-12-08  fubu2k               Comments only: folders ProgramFiles\SelfXService and ProgramData\SelfXService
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
if (-not (Test-SelfXFirefoxInstalled)) {
	Write-SelfXLog 'Firefox is not installed (no process, no program, no data folder of the user); nothing to delete.'
	exit 3
}

# Release Firefox file handles before removing profile databases and caches.
$session = (Get-Process -Id $PID).SessionId
$processes = @(Get-Process -Name firefox -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $session })
$processes | Stop-Process -Force -ErrorAction SilentlyContinue
Write-SelfXLog "Closed $($processes.Count) Firefox process(es)."
Start-Sleep -Seconds 2

$possibleCachePaths = @('cache', 'cache2\entries', 'startupCache', 'thumbnails', 'cookies.sqlite', 'webappsstore.sqlite', 'chromeappstore.sqlite')
# Firefox separates local caches and roaming profile data, so inspect both roots.
$profileRoots = @(
	(Join-Path $env:LOCALAPPDATA 'Mozilla\Firefox\Profiles'),
	(Join-Path $env:APPDATA 'Mozilla\Firefox\Profiles')
)
$failed = 0
$profiles = 0
foreach ($profileRoot in $profileRoots) {
	if (-not (Test-Path -LiteralPath $profileRoot)) { continue }
	foreach ($firefoxProfile in (Get-ChildItem -LiteralPath $profileRoot -Directory -ErrorAction SilentlyContinue)) {
		$profiles++
		foreach ($cachePath in $possibleCachePaths) {
			$path = Join-Path $firefoxProfile.FullName $cachePath
			if (-not (Test-Path -LiteralPath $path)) { continue }
			try {
				Remove-Item -LiteralPath $path -Force -Recurse -ErrorAction Stop
				Write-SelfXLog "Removed $($firefoxProfile.Name)\$cachePath."
			} catch {
				$failed++
				Write-SelfXLog "Could not remove $($firefoxProfile.Name)\$cachePath : $($_.Exception.Message)" Warning
			}
		}
	}
}
Write-SelfXLog "Finished: $profiles profile folder(s), $failed item(s) not removed."
if ($failed) { exit 1 }
exit 0
