<#
.SYNOPSIS
    Test of the notice after an update (SelfX_Tray.ps1, B55): the status icon tells the user once that SelfX Service was updated.

.DESCRIPTION
    Install.ps1 ends the open SelfX window during an update and starts only the status icon again. The new icon compares the version of the
    code (ToolVersion of SelfX.Code.json) with the version it saw last (HKCU\Software\SelfX, LastSeenVersion) and shows one short
    notification when they differ. The window is never opened by the icon. A first start (nothing stored) and an unreadable version show
    nothing; switched off notifications show nothing, but the version is still remembered.
    The functions are read from SelfX_Tray.ps1 with the parser; the registry, the notification and the log are replaced by stubs, so the test
    changes nothing on the device. Context: user (development PC).

.NOTES
    Name    : Test-TrayUpdateNotice.ps1
    Package : SelfX Service (build and test only; not shipped)
    Version : 1.0.2

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    1.0.0    2026-12-03  fubu2k               First version (B55, step C11)
    1.0.1    2026-12-03  fubu2k               B55 review: new installation after an uninstall, same rules for both version readers
    1.0.2    2026-12-03  fubu2k               R3: an older version gives no notice (Reason Older), versions compared as numbers
#>
$ErrorActionPreference = 'Stop'
$script:errors = New-Object System.Collections.Generic.List[string]
$script:checks = 0
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ($Actual -ne $Expected) { $script:errors.Add("$Message (expected '$Expected', got '$Actual')") }
}
function Get-FunctionText($Path, $Name) {
	$parseErrors = $null
	$ast = [Management.Automation.Language.Parser]::ParseFile($Path, [ref]$null, [ref]$parseErrors)
	Assert-Equal @($parseErrors).Count 0 'SelfX_Tray.ps1 parses'
	$definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $Name }.GetNewClosure(), $true)
	Assert-Equal ($null -ne $definition) $true "SelfX_Tray.ps1 defines $Name"
	if (-not $definition) { $script:errors | ForEach-Object { Write-Output "FAIL: $_" }; Write-Output 'Stopped: a function is missing.'; exit 1 }
	return $definition.Extent.Text
}

$trayPath = Join-Path $PSScriptRoot 'Sources\SelfX_Tray.ps1'
$trayText = Get-Content -LiteralPath $trayPath -Raw
# Dot-sourced here (script scope), not inside a function, so the functions stay visible.
. ([scriptblock]::Create((Get-FunctionText $trayPath 'Get-TrayToolVersion')))
. ([scriptblock]::Create((Get-FunctionText $trayPath 'Get-TrayUpdateNotice')))
. ([scriptblock]::Create((Get-FunctionText $trayPath 'Invoke-TrayUpdateNotice')))

# --- Stubs: no registry, no notification, no user log ---
$script:settings = @{}
$script:balloons = New-Object System.Collections.Generic.List[object]
$script:logged = New-Object System.Collections.Generic.List[string]
$script:notificationsOn = $true
$script:version = '3.1.1'
$Global:Tray_Tool_Name = 'SelfX Service'
$Global:Tray_Folder = Join-Path ([IO.Path]::GetTempPath()) ('selfx-test-notice-' + [guid]::NewGuid().ToString('N'))
function Get-TrayUserSetting { param([string]$Name, $Default = $null) if ($script:settings.ContainsKey($Name)) { return $script:settings[$Name] } return $Default }
function Set-TrayUserSetting { param([string]$Name, $Value) $script:settings[$Name] = $Value }
function Test-TrayNotificationsOn { return $script:notificationsOn }
function Show-TrayBalloon { param([int]$Timeout, [string]$Title, [string]$Text, [switch]$Warning) $script:balloons.Add([pscustomobject]@{ Title = $Title; Text = $Text; Warning = [bool]$Warning }) }
function Get-SelfXString { param([string]$Key, [Parameter(ValueFromRemainingArguments)]$Arguments) return "[$Key]" }
function Write-SelfXLog {
	param([Parameter(Position = 0)][AllowEmptyString()][string]$Message = '', [Parameter(Position = 1)][ValidateSet('Info', 'Warning', 'Error')][string]$Level = 'Info')
	$script:logged.Add("$Level|$Message")
}
function Reset-Run { $script:settings = @{}; $script:balloons.Clear(); $script:logged.Clear(); $script:notificationsOn = $true }
# The version of the installed code: replaced by a stub in the sequence tests, read from a real file in the reader tests.
function Get-TrayToolVersionStub { return $script:version }

# --- 1. The pure decision: old / new / empty ---
function Get-Decision($Old, $New) { $d = Get-TrayUpdateNotice -LastSeen $Old -Current $New; return "$($d.Show)/$($d.Store)" }
Assert-Equal (Get-Decision '3.1.0' '3.1.1') 'True/True' 'new version: notice and remember'
Assert-Equal (Get-Decision '3.1.1' '3.1.1') 'False/False' 'same version: nothing, nothing to write'
Assert-Equal (Get-Decision '' '3.1.1') 'False/True' 'nothing stored (new installation): no notice, remember'
Assert-Equal (Get-Decision $null '3.1.1') 'False/True' 'null stored: no notice, remember'
Assert-Equal (Get-Decision '   ' '3.1.1') 'False/True' 'blank stored: no notice, remember'
Assert-Equal (Get-Decision '3.1.1' '') 'False/False' 'current version unreadable: nothing, nothing written (the stored version stays)'
Assert-Equal (Get-Decision '3.1.1' $null) 'False/False' 'current version null: nothing, nothing written'
Assert-Equal (Get-Decision '3.1.1' '?') 'False/False' 'current version "?": nothing, nothing written'
Assert-Equal (Get-Decision '3.1.1' '3.1.1 | evil') 'False/False' 'current version with other characters: nothing, nothing written'
Assert-Equal (Get-Decision '' '') 'False/False' 'both empty: nothing, nothing written'
Assert-Equal (Get-Decision '3.1.2' '3.1.1') 'False/True' 'R3: an older version (new installation of an older package, or the version of before put back): no notice, remember'
Assert-Equal (Get-Decision '3.10.0' '3.9.9') 'False/True' 'R3: versions are compared as numbers (3.9.9 is older than 3.10.0)'
Assert-Equal (Get-Decision '3.9.9' '3.10.0') 'True/True' 'R3: 3.10.0 is newer than 3.9.9: notice'
Assert-Equal (Get-Decision '3.1.1-rc1' '3.1.0') 'True/True' 'R3: a stored value that is no plain version number is not compared: notice as before'
Assert-Equal (Get-Decision "3.1.0`r`n" '3.1.1') 'True/True' 'a stored value with a line break is trimmed, then compared'
Assert-Equal (Get-Decision ('9' * 200) '3.1.1') 'False/True' 'a stored value that is no version (too long) counts as nothing stored: no notice, remember'
Assert-Equal (Get-Decision '3.1.1-rc1' '3.1.1') 'True/True' 'pre-release label differs: notice'

# --- 2. The reader of the version (SelfX.Code.json next to the icon script) ---
New-Item -ItemType Directory -Path $Global:Tray_Folder | Out-Null
try {
	Assert-Equal (Get-TrayToolVersion $Global:Tray_Folder) '' 'no SelfX.Code.json: empty'
	Set-Content -LiteralPath (Join-Path $Global:Tray_Folder 'SelfX.Code.json') -Value '{"ToolVersion":"3.1.4"}' -Encoding UTF8
	Assert-Equal (Get-TrayToolVersion $Global:Tray_Folder) '3.1.4' 'valid SelfX.Code.json: the version'
	Set-Content -LiteralPath (Join-Path $Global:Tray_Folder 'SelfX.Code.json') -Value '{"ToolVersion":"3.1.4; calc"}' -Encoding UTF8
	Assert-Equal (Get-TrayToolVersion $Global:Tray_Folder) '' 'version with other characters: empty'
	Set-Content -LiteralPath (Join-Path $Global:Tray_Folder 'SelfX.Code.json') -Value 'not json' -Encoding UTF8
	Assert-Equal (Get-TrayToolVersion $Global:Tray_Folder) '' 'broken JSON: empty'
	Set-Content -LiteralPath (Join-Path $Global:Tray_Folder 'SelfX.Code.json') -Value ('{"ToolVersion":"1.0","X":"' + ('a' * 1100000) + '"}') -Encoding UTF8
	Assert-Equal (Get-TrayToolVersion $Global:Tray_Folder) '' 'file larger than 1 MB: empty (not read)'
} finally { Remove-Item -LiteralPath $Global:Tray_Folder -Recurse -Force -ErrorAction SilentlyContinue }

# --- 3. The whole step (Invoke-TrayUpdateNotice) with the stubs ---
# The function reads the version through Get-TrayToolVersion: replace it by the stub for this part.
function Get-TrayToolVersion { param([string]$Folder) return $script:version }

Reset-Run; $script:settings['LastSeenVersion'] = '3.1.0'; $script:version = '3.1.1'
Assert-Equal (Invoke-TrayUpdateNotice) 'Shown' 'update with notifications on: shown'
Assert-Equal $script:balloons.Count 1 'update: exactly one notification'
Assert-Equal $script:balloons[0].Text '[Tray_Updated_Text]' 'update: the text comes from the language key Tray_Updated_Text'
Assert-Equal $script:balloons[0].Title 'SelfX Service' 'update: the title is the tool name'
Assert-Equal $script:balloons[0].Warning $false 'update: an information, no warning'
Assert-Equal $script:settings['LastSeenVersion'] '3.1.1' 'update: the new version is remembered'
Assert-Equal (Invoke-TrayUpdateNotice) 'Unchanged' 'second start with the same version: nothing'
Assert-Equal $script:balloons.Count 1 'second start: still one notification (once per update)'

# Uninstall.ps1 keeps HKCU: a user who used SelfX before still has the old value after an uninstall and a new installation of another version.
Reset-Run; $script:settings['LastSeenVersion'] = '3.1.0'; $script:version = '3.1.2'
Assert-Equal (Invoke-TrayUpdateNotice) 'Shown' 'new installation after an uninstall keeps HKCU: the notice is shown (decided)'
Assert-Equal $script:balloons.Count 1 'new installation after an uninstall: one notification'
Assert-Equal $script:settings['LastSeenVersion'] '3.1.2' 'new installation after an uninstall: the new version is remembered'

# R3: the version of before came back (failed update put back, or an older package installed): no notice, the version is remembered.
Reset-Run; $script:settings['LastSeenVersion'] = '3.1.2'; $script:version = '3.1.1'
Assert-Equal (Invoke-TrayUpdateNotice) 'Older' 'R3: older version: no notice'
Assert-Equal $script:balloons.Count 0 'R3: older version: no notification'
Assert-Equal $script:settings['LastSeenVersion'] '3.1.1' 'R3: older version: the running version is remembered'
Assert-Equal (Invoke-TrayUpdateNotice) 'Unchanged' 'R3: the next start with the same version: nothing'

Reset-Run; $script:version = '3.1.1'
Assert-Equal (Invoke-TrayUpdateNotice) 'First' 'new installation (nothing stored): no notice'
Assert-Equal $script:balloons.Count 0 'new installation: no notification'
Assert-Equal $script:settings['LastSeenVersion'] '3.1.1' 'new installation: the version is remembered'
$script:version = '3.1.2'
Assert-Equal (Invoke-TrayUpdateNotice) 'Shown' 'the next update after a new installation: shown'
Assert-Equal $script:balloons.Count 1 'the next update: one notification'

Reset-Run; $script:settings['LastSeenVersion'] = '3.1.0'; $script:version = '3.1.1'; $script:notificationsOn = $false
Assert-Equal (Invoke-TrayUpdateNotice) 'Silent' 'update with notifications off: nothing shown'
Assert-Equal $script:balloons.Count 0 'notifications off: no notification'
Assert-Equal $script:settings['LastSeenVersion'] '3.1.1' 'notifications off: the version is remembered (no late notice when they are switched on)'
Assert-Equal ($script:logged -match 'switched off').Count 1 'notifications off: one log line'
$script:notificationsOn = $true
Assert-Equal (Invoke-TrayUpdateNotice) 'Unchanged' 'notifications on again: still nothing for the same version'
Assert-Equal $script:balloons.Count 0 'notifications on again: no late notification'

Reset-Run; $script:settings['LastSeenVersion'] = '3.1.0'; $script:version = ''
Assert-Equal (Invoke-TrayUpdateNotice) 'Unknown' 'version unreadable: nothing'
Assert-Equal $script:balloons.Count 0 'version unreadable: no notification'
Assert-Equal $script:settings['LastSeenVersion'] '3.1.0' 'version unreadable: the stored version stays'

Reset-Run; $script:settings['LastSeenVersion'] = '3.1.0'; $script:version = '3.1.1'
Assert-Equal (Invoke-TrayUpdateNotice) 'Shown' 'the notice does not depend on a window'
Assert-Equal ($script:logged -match 'SelfX was updated').Count 1 'update: one log line without a version text of the user'

# --- 4. Static checks of the wiring in SelfX_Tray.ps1 ---
$noticeText = Get-FunctionText $trayPath 'Invoke-TrayUpdateNotice'
Assert-Equal ($noticeText -match 'Open-SelfX') $false 'the notice never opens the window'
Assert-Equal ($noticeText -match 'Start-Process') $false 'the notice starts no process'
Assert-Equal ($noticeText -match 'Invoke-Expression') $false 'no Invoke-Expression'
Assert-Equal ($trayText -match "Invoke-TrayUpdateNotice") $true 'the timer or the start calls Invoke-TrayUpdateNotice'
Assert-Equal ([regex]::Matches($trayText, 'Invoke-TrayUpdateNotice').Count -ge 2) $true 'Invoke-TrayUpdateNotice is defined and called'
# The notice waits until the icon is in place (Update-TrayPin works on the ticks 2 to 20, Reset-TrayIcon follows two ticks later).
$tickMatch = [regex]::Match($trayText, '\$Global:Tray_UpdateNotice_Tick\s*=\s*(\d+)')
Assert-Equal $tickMatch.Success $true 'the tick of the notice is a named value'
if ($tickMatch.Success) { Assert-Equal ([int]$tickMatch.Groups[1].Value -gt 22) $true 'the notice comes after the last possible new adding of the icon (tick 22)' }

# --- 4b. Both readers of the version (window and icon) keep the same rules: pattern, size limit, and the note that says so ---
$windowPath = Join-Path $PSScriptRoot 'Sources\Self_X.ps1'
$windowReader = Get-FunctionText $windowPath 'Get-SelfXToolVersion'
$trayReader = Get-FunctionText $trayPath 'Get-TrayToolVersion'
$versionPattern = [regex]::Escape('^[0-9A-Za-z.\-]{1,30}\z')
Assert-Equal ($windowReader -match $versionPattern) $true 'Get-SelfXToolVersion (window) has the version pattern'
Assert-Equal ($trayReader -match $versionPattern) $true 'Get-TrayToolVersion (icon) has the same version pattern'
Assert-Equal ((Get-FunctionText $trayPath 'Get-TrayUpdateNotice') -match $versionPattern) $true 'Get-TrayUpdateNotice checks both values with the same version pattern'
Assert-Equal ($windowReader -match '1048576') $true 'Get-SelfXToolVersion (window) has the limit of 1 MB'
Assert-Equal ($trayReader -match '1048576') $true 'Get-TrayToolVersion (icon) has the same limit of 1 MB'
Assert-Equal ($trayText -match 'same rules as Get-SelfXToolVersion') $true 'SelfX_Tray.ps1 says that the reader follows Get-SelfXToolVersion'
Assert-Equal ((Get-Content -LiteralPath $windowPath -Raw) -match 'same rules as Get-TrayToolVersion') $true 'Self_X.ps1 says that the reader follows Get-TrayToolVersion'

# --- 5. The text exists in all 24 language files, Du form in German ---
$languageFolder = Join-Path $PSScriptRoot 'Sources\Languages'
$files = @(Get-ChildItem -LiteralPath $languageFolder -Filter '*.xml')
Assert-Equal $files.Count 24 'there are 24 language files'
foreach ($file in $files) {
	$xml = New-Object Xml.XmlDocument
	$xml.XmlResolver = $null
	$xml.Load($file.FullName)
	$node = $xml.SelectSingleNode('//Tray_Updated_Text')
	$text = if ($node) { "$($node.InnerText)".Trim() } else { '' }
	Assert-Equal ($text.Length -gt 0) $true "$($file.Name) has Tray_Updated_Text"
	Assert-Equal ($text.Length -le 120) $true "$($file.Name): Tray_Updated_Text is short (at most 120 characters, a notification has little room)"
	Assert-Equal (($text -match '[<>]') -or ($text -match '\{\d')) $false "$($file.Name): Tray_Updated_Text has no markup and no placeholder"
	if ($file.Name -eq 'de.xml') { Assert-Equal $text 'SelfX Service wurde aktualisiert. Öffne es bei Bedarf erneut.' 'de.xml: text as decided (Du form)' }
}

if ($script:errors.Count -gt 0) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
exit 0
