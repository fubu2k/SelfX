<#
.SYNOPSIS
    Close Chrome and remove selected browsing data from its Default profile.

.DESCRIPTION
    Force-stops the chrome processes of the signed-in user's own session (other sessions are not touched) and waits two seconds before deleting selected cache,
    cookies, history and web-data files under LOCALAPPDATA\Google\Chrome\User Data\Default.
    Runs as the signed-in user from the SelfX GUI; other Chrome profiles are not cleared.
    Open Chrome windows close without saving session state; cookies and local browsing data
    are permanently removed, which can sign the user out of websites. Items that cannot be
    removed (for example still locked) are logged; the action continues with the next item.
    Logs to ProgramData\SelfXService\Logs\Users\<SID> (SelfXLog.ps1).
    Exit 0 = done; exit 1 = at least one item could not be removed; exit 3 = Chrome is not installed (no process of this session, no
    program, no data folder of the user): nothing was done (the window shows "Not needed any more").

.NOTES
    Name    : SelfX_Browser_ClearChromeCache.ps1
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
if (-not (Test-SelfXChromeInstalled)) {
	Write-SelfXLog 'Chrome is not installed (no process, no program, no data folder of the user); nothing to delete.'
	exit 3
}

# Close Chrome first so open database and cache handles can be released.
$session = (Get-Process -Id $PID).SessionId
$processes = @(Get-Process -Name chrome -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $session })
$processes | Stop-Process -Force -ErrorAction SilentlyContinue
Write-SelfXLog "Closed $($processes.Count) Chrome process(es)."
Start-Sleep -Seconds 2

$chromeAppData = Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data\Default'
$failed = 0
if (Test-Path -LiteralPath $chromeAppData) {
	$possibleCachePaths = @('Cache', 'Cache2\entries', 'Code Cache', 'GPUCache', 'Cookies', 'Network\Cookies', 'History', 'Top Sites',
		'Visited Links', 'Web Data', 'Media Cache', 'Cookies-Journal', 'ChromeDWriteFontCache')
	foreach ($cachePath in $possibleCachePaths) {
		$path = Join-Path $chromeAppData $cachePath
		if (-not (Test-Path -LiteralPath $path)) { continue }
		try {
			Remove-Item -LiteralPath $path -Force -Recurse -ErrorAction Stop
			Write-SelfXLog "Removed $cachePath."
		} catch {
			$failed++
			Write-SelfXLog "Could not remove $cachePath : $($_.Exception.Message)" Warning
		}
	}
} else {
	Write-SelfXLog "No Chrome Default profile found ($chromeAppData)."
}
Write-SelfXLog "Finished, $failed item(s) not removed."
if ($failed) { exit 1 }
exit 0
