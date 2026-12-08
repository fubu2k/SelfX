<#
.SYNOPSIS
    Test of Set-TrayIconPromoted (SelfX_Tray.ps1): the Windows 11 notification area entry of the icon is set to IsPromoted = 1;
    and of the identity of the icon (B32): host window of SelfX.exe, fixed GUID, file description "SelfX Service".

.DESCRIPTION
    Uses a temporary key under HKCU:\Software (never the real HKCU:\Control Panel\NotifyIconSettings), so the test changes
    nothing on the device. Context: user.
    B32 (no shell needed): Set-TrayIconPromoted finds the entry by IconGuid; Get-TrayHostHandle accepts only a positive number;
    SelfX_Tray.ps1 removes SELFX_TRAY_HOST and starts itself again through SelfX.exe /tray; SelfXLauncher.cs and SelfXNative.cs use the
    same two messages; SelfX.exe has the file description "SelfX Service"; Self_X.ps1 starts the icon through SelfX.exe /tray;
    Uninstall.ps1 ends SelfX.exe. The window part runs in Test-NativeLoad.ps1 with the built programs.

.NOTES
    Name    : Test-TrayPin.ps1
    Package : SelfX Service (build and test only; not shipped)
    Version : 1.3.2

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    1.1.0    2026-12-03  fubu2k               B32: entry by IconGuid, Get-TrayHostHandle, identity of the icon (static checks), count of the
                                              entries set now and the one new adding of the icon after that.
    1.2.0    2026-12-03  fubu2k               B32 review: ConvertTo-TrayEntryPath (known folder table), Update-TrayPin (pinned through the known folder
                                              form, "no entry" once), Select instead of DoubleClick, handlers with Try/Catch, host checks the child twice.
    1.2.1    2026-12-03  fubu2k               B32 review: every NIM_MODIFY of SelfXTrayIcon sends the tooltip along (name for screen readers).
    1.3.0    2026-12-03  fubu2k               B58: a move of the icon by the user (IsPromoted of its own entry) adds it again once; B59: after the fallback
                                              to the icon of PowerShell Tray_Pin_Icon tries again for 20 ticks.
    1.3.1    2026-12-04  fubu2k               R4-R2: Select opens the page of Get-SelfXStatusOpenPage (Open-SelfX $Global:Tray_OpenPage).
    1.3.2    2026-12-08  fubu2k               New GUID of the icon (new path of SelfX.exe)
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
	if (-not $definition) { $script:errors | ForEach-Object { Write-Output "FAIL: $_" }; exit 1 }
	return $definition.Extent.Text
}
# Dot-sourced here (script scope), not inside a function, so the function stays visible.
$trayPath = Join-Path $PSScriptRoot 'Sources\SelfX_Tray.ps1'
. ([scriptblock]::Create((Get-FunctionText $trayPath 'Set-TrayIconPromoted')))
. ([scriptblock]::Create((Get-FunctionText $trayPath 'Get-TrayHostHandle')))
. ([scriptblock]::Create((Get-FunctionText $trayPath 'ConvertTo-TrayEntryPath')))
. ([scriptblock]::Create((Get-FunctionText $trayPath 'Update-TrayPin')))
$script:logLines = New-Object System.Collections.Generic.List[string]
function Write-SelfXLog { param([string]$Message, [string]$Level = 'Info') $script:logLines.Add("$Level|$Message") }

$root = 'HKCU:\Software\SelfXTrayPinTest_' + [guid]::NewGuid().ToString('N')
try {
	$exe = 'C:\Program Files\PowerShell\7\pwsh.exe'
	New-Item -Path "$root\1" -Force | Out-Null
	New-ItemProperty -Path "$root\1" -Name ExecutablePath -Value $exe -PropertyType String | Out-Null
	New-Item -Path "$root\2" -Force | Out-Null
	New-ItemProperty -Path "$root\2" -Name ExecutablePath -Value 'C:\Other\other.exe' -PropertyType String | Out-Null
	New-Item -Path "$root\3" -Force | Out-Null
	New-ItemProperty -Path "$root\3" -Name ExecutablePath -Value $exe.ToUpperInvariant() -PropertyType String | Out-Null
	New-ItemProperty -Path "$root\3" -Name IsPromoted -Value 1 -PropertyType DWord | Out-Null
	New-Item -Path "$root\4" -Force | Out-Null

	Assert-Equal (Set-TrayIconPromoted -ExecutablePath $exe -SettingsKey $root) 2 'two entries of the program are found (case-insensitive)'
	Assert-Equal $Global:Tray_Promoted_Changed 1 'B32: one entry was set now (the other was promoted before)'
	Assert-Equal ([int](Get-ItemProperty -Path "$root\1").IsPromoted) 1 'the entry of the program is promoted'
	Assert-Equal ((Get-ItemProperty -Path "$root\1").PSObject.Properties['IsPromoted'].TypeNameOfValue) 'System.Int32' 'IsPromoted is a DWORD'
	Assert-Equal ($null -eq (Get-ItemProperty -Path "$root\2").PSObject.Properties['IsPromoted']) $true 'an entry of another program is not changed'
	Assert-Equal ($null -eq (Get-ItemProperty -Path "$root\4").PSObject.Properties['IsPromoted']) $true 'an entry without a path is not changed'
	Assert-Equal (Set-TrayIconPromoted -ExecutablePath $exe -SettingsKey $root) 2 'a second call is harmless'
	Assert-Equal $Global:Tray_Promoted_Changed 0 'B32: a second call sets nothing (no new adding of the icon)'
	Assert-Equal (Set-TrayIconPromoted -ExecutablePath 'C:\Missing\none.exe' -SettingsKey $root) 0 'no matching entry returns 0'
	Assert-Equal (Set-TrayIconPromoted -ExecutablePath '' -SettingsKey $root) 0 'an empty path returns 0'
	Assert-Equal (Set-TrayIconPromoted -ExecutablePath $exe -SettingsKey ($root + '_missing')) 0 'a missing settings key returns 0'

	# B32: the entry of the icon on the window of SelfX.exe is found by its GUID (Windows writes "{GUID}" in upper case).
	$guid = '7b7b30be-56b0-40e1-a37d-449e68944dc9'
	New-Item -Path "$root\5" -Force | Out-Null
	New-ItemProperty -Path "$root\5" -Name ExecutablePath -Value '{6D809377-6AF0-444B-8957-A3773F02200E}\SelfX\App\SelfX.exe' -PropertyType String | Out-Null
	New-ItemProperty -Path "$root\5" -Name IconGuid -Value ('{' + $guid.ToUpperInvariant() + '}') -PropertyType String | Out-Null
	New-Item -Path "$root\6" -Force | Out-Null
	New-ItemProperty -Path "$root\6" -Name ExecutablePath -Value '{6D809377-6AF0-444B-8957-A3773F02200E}\Other\other.exe' -PropertyType String | Out-Null
	New-ItemProperty -Path "$root\6" -Name IconGuid -Value ('{' + [guid]::NewGuid().ToString() + '}') -PropertyType String | Out-Null
	New-Item -Path "$root\7" -Force | Out-Null
	New-ItemProperty -Path "$root\7" -Name IconGuid -Value 'not a guid' -PropertyType String | Out-Null
	Assert-Equal (Set-TrayIconPromoted -IconGuid $guid -SettingsKey $root) 1 'B32: exactly the entry with the GUID of the icon is found'
	Assert-Equal ([int](Get-ItemProperty -Path "$root\5").IsPromoted) 1 'B32: the entry with the GUID is promoted'
	Assert-Equal $Global:Tray_Promoted_Changed 1 'B32: the entry with the GUID was set now'
	Assert-Equal ($null -eq (Get-ItemProperty -Path "$root\6").PSObject.Properties['IsPromoted']) $true 'B32: an entry with another GUID is not changed'
	Assert-Equal ($null -eq (Get-ItemProperty -Path "$root\7").PSObject.Properties['IsPromoted']) $true 'B32: an entry with an invalid GUID is not changed'
	Assert-Equal (Set-TrayIconPromoted -IconGuid 'no guid' -SettingsKey $root) 0 'B32: an invalid GUID finds nothing'
	Assert-Equal (Set-TrayIconPromoted -IconGuid ([guid]::NewGuid().ToString()) -SettingsKey $root) 0 'B32: an unknown GUID finds nothing'
}
finally {
	Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
}

# --- B32: handle of the host window from SELFX_TRAY_HOST: only a positive whole number, never anything else ---
foreach ($case in @(@('123456', 123456), @('9223372036854775807', [long]::MaxValue), @('', 0), @('0', 0), @('-5', 0), @(' 12', 0), @('12 ', 0),
		@('0x1F', 0), @('1e5', 0), @('12;34', 0), @('9223372036854775808', 0), @('99999999999999999999', 0), @('012', 0))) {
	Assert-Equal (Get-TrayHostHandle $case[0]) $case[1] "B32: SELFX_TRAY_HOST '$($case[0])' gives $($case[1])"
}

# --- B32: identity of the icon (static checks of the sources) ---
$service = Join-Path $PSScriptRoot 'Service'
$trayText = [IO.File]::ReadAllText($trayPath)
$launcherText = [IO.File]::ReadAllText((Join-Path $service 'SelfXLauncher.cs'))
$nativeText = [IO.File]::ReadAllText((Join-Path $service 'SelfXNative.cs'))
[xml]$launcherProject = [IO.File]::ReadAllText((Join-Path $service 'Projects\SelfXLauncher\SelfXLauncher.csproj'))
$guidMatches = @([regex]::Matches($trayText, "(?m)^\`$Global:Tray_Icon_Guid = '([0-9a-f-]{36})'"))
Assert-Equal $guidMatches.Count 1 'B32: SelfX_Tray.ps1 sets the GUID of the icon once'
if ($guidMatches.Count -eq 1) {
	$parsed = [guid]::Empty
	Assert-Equal ([guid]::TryParseExact($guidMatches[0].Groups[1].Value, 'D', [ref]$parsed) -and $parsed -ne [guid]::Empty) $true 'B32: the GUID of the icon is a valid GUID'
	Assert-Equal $guidMatches[0].Groups[1].Value '7b7b30be-56b0-40e1-a37d-449e68944dc9' 'B32: the GUID of the icon never changes (Windows keeps the choice of the user by path and GUID)'
}
Assert-Equal ([regex]::IsMatch($trayText, '(?m)^\$env:SELFX_TRAY_HOST = \$null')) $true 'B32: SelfX_Tray.ps1 removes SELFX_TRAY_HOST from its environment'
Assert-Equal ([regex]::IsMatch($trayText, "\[SelfX\.SelfXTrayIcon\]::Create\(\`$Global:Tray_Host_Handle, \(Join-Path \`$Global:Tray_Folder 'SelfX\.exe'\), \`$Global:Tray_Icon_Guid\)")) $true 'B32: the icon is created on the host window, checked against SelfX.exe next to the script'
Assert-Equal ([regex]::IsMatch($trayText, "Start-Process -FilePath \`$Launcher -ArgumentList '/tray'")) $true 'B32: the icon starts itself again through SelfX.exe /tray'
Assert-Equal ([regex]::Matches($trayText, 'Start-TrayAgain \}').Count) 2 'B32: update and new language both start the icon through Start-TrayAgain'
Assert-Equal ($trayText.Contains('New-Object System.Windows.Forms.NotifyIcon')) $true 'B32: the former icon of PowerShell stays as fallback'
Assert-Equal ([regex]::Matches($trayText, '\$Global:Tray\.ShowBalloonTip\(').Count) 1 'B32: notifications go through Show-TrayBalloon (one call of ShowBalloonTip for the fallback)'
foreach ($name in 'RegisterMessage', 'CallbackMessage') {
	$inLauncher = [regex]::Match($launcherText, "const uint $name = (0x[0-9A-Fa-f]+);")
	$inNative = [regex]::Match($nativeText, "public const int $name = (0x[0-9A-Fa-f]+);")
	Assert-Equal ($inLauncher.Success -and $inNative.Success) $true "B32: $name is defined in SelfXLauncher.cs and SelfXNative.cs"
	Assert-Equal $inLauncher.Groups[1].Value $inNative.Groups[1].Value "B32: $name has the same value in SelfX.exe and SelfXNative.dll"
}
Assert-Equal ($launcherText.Contains('AllowSetForegroundWindow(childProcessId)')) $true 'B32: the host passes the foreground right only to its own PowerShell process'
Assert-Equal ($launcherText -match 'AllowSetForegroundWindow\(\s*(0xFFFFFFFF|uint\.MaxValue|unchecked)') $false 'B32: the host never uses ASFW_ANY'
Assert-Equal ($launcherText.Contains('start.Environment.Remove(TrayHost.EnvironmentName);')) $true 'B32: SelfX.exe never passes SELFX_TRAY_HOST of its caller on'
Assert-Equal ([string]$launcherProject.Project.PropertyGroup.AssemblyTitle) 'SelfX Service' 'B32: SelfX.exe has the file description "SelfX Service" (name of the icon in Settings)'
# B31/B32: a new entry that was just set to "shown" makes Windows move the icon and name it after the tooltip of that moment; the icon
# is added again once, two ticks later, through Reset-TrayIcon (hide, then Show-TrayIcon with an empty first tooltip).
Assert-Equal ($trayText.Contains('If($Global:Tray_Promoted_Changed -gt 0) { $Global:Tray_Reset_Tick = $Global:Tray_Ticks + 2 }')) $true 'B32: the icon is added again only when the entry was set just now'
Assert-Equal ([regex]::IsMatch($trayText, '(?s)Function Reset-TrayIcon\s*\{.*?Hide\(\).*?\$Global:Tray\.Visible = \$false.*?Show-TrayIcon')) $true 'B32: Reset-TrayIcon hides the icon and shows it through Show-TrayIcon'
$guiText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Sources\Self_X.ps1'))
Assert-Equal ($guiText.Contains("Start-Process -FilePath `$Tray_Launcher -ArgumentList '/tray'")) $true 'B32: SelfX > Settings starts the icon through SelfX.exe /tray'

# --- B32 review: entries that Windows stores with a known folder GUID in front (measured: "{6D809377-...}\PowerShell\7\pwsh.exe") ---
$pf = [Environment]::GetFolderPath('ProgramFiles'); $pf86 = [Environment]::GetFolderPath('ProgramFilesX86')
$win = [Environment]::GetFolderPath('Windows'); $sys = [Environment]::GetFolderPath('System')
foreach ($case in @(
		@('{6D809377-6AF0-444B-8957-A3773F02200E}\SelfX\App\SelfX.exe', (Join-Path $pf 'SelfX\App\SelfX.exe'), 'FOLDERID_ProgramFilesX64'),
		@('{6d809377-6af0-444b-8957-a3773f02200e}\PowerShell\7\pwsh.exe', (Join-Path $pf 'PowerShell\7\pwsh.exe'), 'lower case GUID'),
		@('{905E63B6-C1BF-494E-B29C-65B732D3D21A}\SelfX\App\SelfX.exe', (Join-Path $pf 'SelfX\App\SelfX.exe'), 'FOLDERID_ProgramFiles'),
		@('{7C5A40EF-A0FB-4BFC-874A-C0F2E0B9FA8E}\Tool\tool.exe', (Join-Path $pf86 'Tool\tool.exe'), 'FOLDERID_ProgramFilesX86'),
		@('{F38BF404-1D43-42F2-9305-67DE0B28FC23}\explorer.exe', (Join-Path $win 'explorer.exe'), 'FOLDERID_Windows'),
		@('{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\SecurityHealthSystray.exe', (Join-Path $sys 'SecurityHealthSystray.exe'), 'FOLDERID_System'),
		@('{11111111-2222-3333-4444-555555555555}\x\y.exe', '{11111111-2222-3333-4444-555555555555}\x\y.exe', 'unknown GUID: unchanged'),
		@('{6D809377-6AF0-444B-8957-A3773F02200E\SelfX.exe', '{6D809377-6AF0-444B-8957-A3773F02200E\SelfX.exe', 'broken braces: unchanged'),
		@('6D809377-6AF0-444B-8957-A3773F02200E}\SelfX.exe', '6D809377-6AF0-444B-8957-A3773F02200E}\SelfX.exe', 'missing first brace: unchanged'),
		@('{6D809377-6AF0-444B-8957-A3773F02200E}', '{6D809377-6AF0-444B-8957-A3773F02200E}', 'GUID without a rest: unchanged'),
		@('C:\Program Files\SelfXService\App\SelfX.exe', 'C:\Program Files\SelfXService\App\SelfX.exe', 'plain path: unchanged'),
		@('', '', 'empty value: unchanged'))) {
	Assert-Equal (ConvertTo-TrayEntryPath $case[0]) $case[1] "B32 review: ConvertTo-TrayEntryPath, $($case[2])"
}
$root2 = 'HKCU:\Software\SelfXTrayPinTest_' + [guid]::NewGuid().ToString('N')
try {
	$exe2 = Join-Path $pf 'SelfX\App\SelfX.exe'
	New-Item -Path "$root2\1" -Force | Out-Null
	New-ItemProperty -Path "$root2\1" -Name ExecutablePath -Value '{6D809377-6AF0-444B-8957-A3773F02200E}\SelfX\App\SelfX.exe' -PropertyType String | Out-Null
	New-ItemProperty -Path "$root2\1" -Name UID -Value 1 -PropertyType DWord | Out-Null
	Assert-Equal (Set-TrayIconPromoted -ExecutablePath $exe2.ToUpperInvariant() -SettingsKey $root2) 1 'B32 review: an entry in known folder form is found by -ExecutablePath (case-insensitive)'
	Assert-Equal ([int](Get-ItemProperty -Path "$root2\1").IsPromoted) 1 'B32 review: the entry in known folder form is promoted'
	# Update-TrayPin: tries on ticks 2 to 20; nothing found writes exactly one information line after the last try.
	$Global:Tray_Pin = $true; $Global:Tray_Pinned = $false; $Global:Tray_Shell = $null; $Global:Tray_Reset_Tick = 0
	$Global:Tray_Process_Path = 'C:\Missing\none.exe'; $Global:Tray_Folder = 'C:\Missing'
	$script:logLines.Clear()
	for ($tick = 1; $tick -le 30; $tick++) { $Global:Tray_Ticks = $tick; Update-TrayPin -SettingsKey $root2 }
	Assert-Equal @($script:logLines | Where-Object { $_ -like 'Info|*no entry*' }).Count 1 'B32 review: "no entry found" is logged exactly once'
	Assert-Equal $Global:Tray_Pinned $false 'B32 review: nothing found leaves the icon not pinned'
	$Global:Tray_Process_Path = $exe2; $Global:Tray_Pinned = $false; $script:logLines.Clear()
	Set-ItemProperty -Path "$root2\1" -Name IsPromoted -Value 0 -Type DWord
	for ($tick = 1; $tick -le 30; $tick++) { $Global:Tray_Ticks = $tick; Update-TrayPin -SettingsKey $root2 }
	Assert-Equal "$Global:Tray_Pinned|$(@($script:logLines | Where-Object { $_ -like '*no entry*' }).Count)|$Global:Tray_Reset_Tick" 'True|0|4' 'B32 review: the fallback icon is pinned through the known folder form (tick 2), no "no entry" line, adding again on tick 4'
}
finally { Remove-Item -LiteralPath $root2 -Recurse -Force -ErrorAction SilentlyContinue }

# --- B32 review: keyboard and click (measured: Enter, Space and a single click give NIN_SELECT) ---
$shellText = Get-FunctionText $trayPath 'New-TrayShellIcon'
Assert-Equal ([regex]::IsMatch($shellText, "\`$Shell\.Add_Select\(\{\s*Try\s*\{\s*Open-SelfX \`$Global:Tray_OpenPage")) $true 'B32 review: New-TrayShellIcon binds Select (Enter, Space, click, double click) to Open-SelfX (page Status, or the start page without the device status)'
Assert-Equal ($shellText -match 'Add_DoubleClick') $false 'B32 review: no separate double click event any more (it would open twice)'
# Every handler on the icon of SelfX.exe catches its errors and logs the type (an error must not vanish in the window procedure).
$handlers = @([regex]::Matches($shellText, '\$Shell\.Add_(\w+)\(\{(.*?)\}\)\s*$', [Text.RegularExpressions.RegexOptions]'Multiline'))
Assert-Equal $handlers.Count 4 'B32 review: four handlers on the icon (Select, BalloonClick, ContextMenu, Restored)'
foreach ($h in $handlers) {
	Assert-Equal ([regex]::IsMatch($h.Groups[2].Value, '^\s*Try\s*\{.*\}\s*Catch\s*\{\s*Write-SelfXLog\s*"[^"]*\(\$\(\$_\.Exception\.GetType\(\)\.Name\)\)[^"]*"\s*Warning\s*\}\s*$')) $true "B32 review: handler $($h.Groups[1].Value) has Try/Catch with a warning of the exception type"
}
# B32 review: the host checks the process of the window when it registers and again before it passes a callback on.
Assert-Equal ([regex]::Matches($launcherText, 'owner == childProcessId').Count) 2 'B32 review: the host checks the child process on registration and before every callback'
Assert-Equal ($launcherText -match '(?s)if \(message == CallbackMessage\).*?owner == childProcessId.*?AllowSetForegroundWindow\(childProcessId\).*?else \{ target = IntPtr\.Zero; \}') $true 'B32 review: a target of another process is dropped and gets nothing'

# B32 review (measured on Windows 11 26H2, build 26300): NIM_MODIFY without NIF_TIP (the new icon image of every status read, the
# notification) leaves the name of the icon for screen readers empty. Every change sends the tooltip along, as Windows Forms does.
$modifyText = [regex]::Match($nativeText, '(?s)private bool Modify\(uint flags\)\s*\{.*?\n        \}').Value
Assert-Equal ($modifyText -match 'NewData\(flags \| NifTip \| NifShowTip\)') $true 'B32 review: Modify always sends the tooltip (NIF_TIP, NIF_SHOWTIP)'
$balloonText = [regex]::Match($nativeText, '(?s)public bool ShowBalloon\(.*?\n        \}').Value
Assert-Equal (($balloonText -match 'NewData\(NifInfo \| NifTip \| NifShowTip\)') -and ($balloonText -match 'data\.Tip = tip;')) $true 'B32 review: the notification sends the tooltip along'
Assert-Equal ([regex]::Matches($nativeText, 'ShellNotifyIcon\(NimModify').Count) 2 'B32 review: NIM_MODIFY only in Modify and ShowBalloon'

# --- B58, B59: functions of the timer that need the settings of the notification area (temporary key, stubs for the icon) ---
# Loaded without stopping the test when a function is missing, so every missing part is reported.
function Import-TrayFunction($Name) {
	$parseErrors = $null
	$ast = [Management.Automation.Language.Parser]::ParseFile($trayPath, [ref]$null, [ref]$parseErrors)
	$definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $Name }.GetNewClosure(), $true)
	Assert-Equal ($null -ne $definition) $true "SelfX_Tray.ps1 defines $Name"
	if ($definition) { return $definition.Extent.Text }
	return ''
}
foreach ($name in 'Test-TrayHost', 'Get-TrayIconPromoted', 'Update-TrayPromotedWatch') {
	$text = Import-TrayFunction $name
	if ($text) { . ([scriptblock]::Create($text)) }
}
$script:resets = New-Object System.Collections.Generic.List[string]
function Show-TrayIcon { }
function Reset-TrayIcon { param([string]$Reason = 'promoted') $script:resets.Add($Reason) }
function New-TrayShellStub([bool]$Alive) {
	$stub = [pscustomobject]@{ HostAlive = $Alive; Identity = 'Guid' }
	$stub | Add-Member -MemberType ScriptMethod -Name Dispose -Value { }
	return $stub
}

# B59: SelfX.exe ends after the first 20 seconds; the icon of PowerShell gets a new window of 20 tries for Tray_Pin_Icon, from the
# tick of the fallback, and the same adding again as at the start (Reset-TrayIcon two ticks after the entry was set).
$root3 = 'HKCU:\Software\SelfXTrayPinTest_' + [guid]::NewGuid().ToString('N')
try {
	$pwshPath = 'C:\Program Files\PowerShell\7\pwsh.exe'
	New-Item -Path "$root3\1" -Force | Out-Null
	New-ItemProperty -Path "$root3\1" -Name ExecutablePath -Value '{6D809377-6AF0-444B-8957-A3773F02200E}\PowerShell\7\pwsh.exe' -PropertyType String | Out-Null
	$Global:Tray_Pin = $true; $Global:Tray_Pinned = $true; $Global:Tray_Reset_Tick = 0; $Global:Tray_Process_Path = $pwshPath
	$Global:Tray_Folder = 'C:\Missing'; $Global:Tray_Shell = New-TrayShellStub $true
	$script:logLines.Clear()
	# Host alive: nothing after tick 20.
	for ($tick = 21; $tick -le 30; $tick++) { $Global:Tray_Ticks = $tick; if (($tick % 10) -eq 0 -and (Get-Command Test-TrayHost -ErrorAction SilentlyContinue)) { Test-TrayHost }; Update-TrayPin -SettingsKey $root3 }
	Assert-Equal ($null -eq (Get-ItemProperty -Path "$root3\1").PSObject.Properties['IsPromoted']) $true 'B59: while the host lives, nothing is pinned after tick 20'
	# Tick 40: the host ended (Test-TrayHost every 10 ticks), then 30 more ticks.
	$Global:Tray_Shell.HostAlive = $false
	for ($tick = 31; $tick -le 70; $tick++) {
		$Global:Tray_Ticks = $tick
		if (($tick % 10) -eq 0 -and (Get-Command Test-TrayHost -ErrorAction SilentlyContinue)) { Test-TrayHost }
		Update-TrayPin -SettingsKey $root3
	}
	$promoted = (Get-ItemProperty -Path "$root3\1").PSObject.Properties['IsPromoted']
	Assert-Equal $(if ($promoted) { [int]$promoted.Value } else { -1 }) 1 'B59: after the fallback the entry of pwsh.exe is set to shown next to the clock'
	Assert-Equal $Global:Tray_Pinned $true 'B59: the fallback icon counts as pinned'
	Assert-Equal @($script:logLines | Where-Object { $_ -like 'Info|*IsPromoted*' }).Count 1 'B59: one line "shown permanently ... (IsPromoted)" after the fallback'
	Assert-Equal $Global:Tray_Reset_Tick 44 'B59: the icon is added again two ticks after the entry was set (tick 42 + 2), as at the start'
	# No entry for the fallback: one information line, 20 ticks after the fallback, never earlier, never twice.
	Remove-Item -LiteralPath "$root3\1" -Recurse -Force
	$Global:Tray_Pinned = $true; $Global:Tray_Reset_Tick = 0; $Global:Tray_Shell = New-TrayShellStub $false
	$script:logLines.Clear()
	$noEntryTick = 0
	for ($tick = 101; $tick -le 160; $tick++) {
		$Global:Tray_Ticks = $tick
		if (($tick % 10) -eq 0 -and (Get-Command Test-TrayHost -ErrorAction SilentlyContinue)) { Test-TrayHost }
		Update-TrayPin -SettingsKey $root3
		if (-not $noEntryTick -and @($script:logLines | Where-Object { $_ -like '*no entry*' }).Count) { $noEntryTick = $tick }
	}
	Assert-Equal @($script:logLines | Where-Object { $_ -like 'Info|*no entry*' }).Count 1 'B59: without an entry after the fallback "no entry found" is logged exactly once'
	Assert-Equal $noEntryTick 130 'B59: the line comes after the last of the 20 tries from the fallback (tick 110 + 20)'
}
finally { Remove-Item -LiteralPath $root3 -Recurse -Force -ErrorAction SilentlyContinue }

# B58: the user moves the icon between the overflow and the place next to the clock (IsPromoted of its own entry changes): the icon is
# added again exactly once per change, so a screen reader reads only the current text. No change, no entry: nothing. Nothing is written.
$root4 = 'HKCU:\Software\SelfXTrayPinTest_' + [guid]::NewGuid().ToString('N')
try {
	$guid = '7b7b30be-56b0-40e1-a37d-449e68944dc9'
	$Global:Tray_Icon_Guid = $guid
	New-Item -Path "$root4\1" -Force | Out-Null
	New-ItemProperty -Path "$root4\1" -Name ExecutablePath -Value '{6D809377-6AF0-444B-8957-A3773F02200E}\SelfX\App\SelfX.exe' -PropertyType String | Out-Null
	New-ItemProperty -Path "$root4\1" -Name IconGuid -Value ('{' + $guid.ToUpperInvariant() + '}') -PropertyType String | Out-Null
	New-ItemProperty -Path "$root4\1" -Name IsPromoted -Value 1 -PropertyType DWord | Out-Null
	New-Item -Path "$root4\2" -Force | Out-Null
	New-ItemProperty -Path "$root4\2" -Name ExecutablePath -Value 'C:\Other\other.exe' -PropertyType String | Out-Null
	New-ItemProperty -Path "$root4\2" -Name IsPromoted -Value 0 -PropertyType DWord | Out-Null
	if (Get-Command Get-TrayIconPromoted -ErrorAction SilentlyContinue) {
		Assert-Equal (Get-TrayIconPromoted -IconGuid $guid -SettingsKey $root4) 1 'B58: IsPromoted of the own entry is read by its GUID'
		Assert-Equal (Get-TrayIconPromoted -ExecutablePath 'C:\Other\other.exe' -SettingsKey $root4) 0 'B58: IsPromoted is read by the path in the fallback'
		Assert-Equal (Get-TrayIconPromoted -IconGuid ([guid]::NewGuid().ToString()) -SettingsKey $root4) -1 'B58: no own entry gives -1'
		Assert-Equal (Get-TrayIconPromoted -IconGuid 'no guid' -SettingsKey $root4) -1 'B58: an invalid GUID gives -1'
		Assert-Equal (Get-TrayIconPromoted -IconGuid $guid -SettingsKey ($root4 + '_missing')) -1 'B58: a missing settings key gives -1'
	}
	$Global:Tray_Shell = New-TrayShellStub $true
	$Global:Tray_Promoted_Last = -1
	$script:resets.Clear(); $script:logLines.Clear()
	$sequence = @(1, 1, 0, 0, 0, 1, 1, $null, 1)
	$resetsAfter = @()
	foreach ($value in $sequence) {
		if ($null -eq $value) { Remove-ItemProperty -LiteralPath "$root4\1" -Name IsPromoted }
		else { Set-ItemProperty -LiteralPath "$root4\1" -Name IsPromoted -Value $value -Type DWord }
		if (Get-Command Update-TrayPromotedWatch -ErrorAction SilentlyContinue) { Update-TrayPromotedWatch -SettingsKey $root4 }
		$resetsAfter += $script:resets.Count
	}
	# First read only takes the state; 1 -> 0 and 0 -> 1 add the icon again; no IsPromoted (Windows: in the overflow) counts as 0.
	Assert-Equal ($resetsAfter -join ',') '0,0,1,1,1,2,2,3,4' 'B58: one Reset-TrayIcon per change of IsPromoted, none without a change'
	Assert-Equal @($script:logLines | Where-Object { $_ -like 'Info|Status icon moved by the user*' }).Count 4 'B58: one log line per change'
	Assert-Equal ([int](Get-ItemProperty -Path "$root4\2").IsPromoted) 0 'B58: the watch writes nothing (other entry unchanged)'
	Assert-Equal ([int](Get-ItemProperty -Path "$root4\1").IsPromoted) 1 'B58: the watch writes nothing (own entry keeps the choice of the user)'
	# The change made by Tray_Pin_Icon itself is not a move by the user: Update-TrayPin takes the new state, Reset-TrayIcon runs once (tick + 2).
	$Global:Tray_Pin = $true; $Global:Tray_Pinned = $false; $Global:Tray_Reset_Tick = 0; $Global:Tray_Pin_Start = 0
	Set-ItemProperty -LiteralPath "$root4\1" -Name IsPromoted -Value 0 -Type DWord
	if (Get-Command Update-TrayPromotedWatch -ErrorAction SilentlyContinue) { Update-TrayPromotedWatch -SettingsKey $root4 }
	$script:resets.Clear()
	$Global:Tray_Ticks = 2; Update-TrayPin -SettingsKey $root4
	if (Get-Command Update-TrayPromotedWatch -ErrorAction SilentlyContinue) { Update-TrayPromotedWatch -SettingsKey $root4 }
	Assert-Equal "$($script:resets.Count)|$Global:Tray_Reset_Tick" '0|4' 'B58: the pin of SelfX itself is no move by the user (only the reset of Update-TrayPin)'
	# The fallback starts a new watch (another entry): the first read only takes the state.
	$Global:Tray_Shell = New-TrayShellStub $false; $Global:Tray_Pinned = $true; $Global:Tray_Ticks = 50
	if (Get-Command Test-TrayHost -ErrorAction SilentlyContinue) { Test-TrayHost }
	Assert-Equal $Global:Tray_Promoted_Last -1 'B58/B59: the fallback forgets the state of the entry of SelfX.exe'
}
finally { Remove-Item -LiteralPath $root4 -Recurse -Force -ErrorAction SilentlyContinue }

if ($script:errors.Count -gt 0) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
exit 0
