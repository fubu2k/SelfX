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
    Version : 1.1.0

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    1.1.0    2026-12-03  fubu2k               B32: entry by IconGuid, Get-TrayHostHandle, identity of the icon (static checks), count of the
                                              entries set now and the one new adding of the icon after that.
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
function Write-SelfXLog { param([string]$Message, [string]$Level = 'Info') }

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
	$guid = 'ffccf327-d3be-4f96-9dfe-ac1c914393b6'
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
	Assert-Equal $guidMatches[0].Groups[1].Value 'ffccf327-d3be-4f96-9dfe-ac1c914393b6' 'B32: the GUID of the icon never changes (Windows keeps the choice of the user by path and GUID)'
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
Assert-Equal ([int]($launcherText -match 'owner == childProcessId')) 1 'B32: the host accepts only a window of its own PowerShell process'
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

if ($script:errors.Count -gt 0) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
exit 0
