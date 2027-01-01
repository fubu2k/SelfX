<#
.SYNOPSIS
    Run the SelfX Service action, repair and check scripts in a sandbox and verify their result and log.
.DESCRIPTION
    Every script of Sources\Scripts_to_run is executed (or, for the scripts with dangerous effects, its
    functions are called) with mocked commands: no process is closed, nothing is started, no service,
    network adapter, volume, registry value or Windows Update is touched and Windows is never restarted.
    APPDATA, LOCALAPPDATA, TEMP and ProgramData point to a temporary sandbox, so the cache scripts delete
    only sandbox files and all logs (SelfXLog.ps1) are written to the sandbox, where they are checked.
    The read-only scripts Check-Compliance.ps1, Detection.ps1 and HealthStatus.ps1 -Collect run for real
    in a child process (with the sandbox ProgramData), to verify their output and log.
    Also checks the headers, the logging and the catalog / Health_Config references of all scripts.
    Run in Windows PowerShell 5.1: powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test-Scripts.ps1
.NOTES
    Version: 3.1.16
    History:
    3.1.8  2026-12-08  fubu2k          Free up space: time limit of the delete helper; a helper that is ended does not stop the other folders.
    3.1.3  2026-12-03  fubu2k          B23: stubbed run of Check-Compliance.ps1 (Windows PowerShell 5.1): the line SELFX-CAUSES, its order and its place before the result line.
    3.1.2  2026-12-02  fubu2k          B1: with SelfX installed the detection check is reported as skipped instead of ending the run; the
                                       other checks run. Parameter -SelfXInstallFolder simulates the installed state (not used by CI).
    3.1.0  2026-11-27  fubu2k          Free up space: part of the user (recycle bin, TEMP, Teams cache only while Teams is closed) and SYSTEM
                                       part (fixed DISM arguments, Delivery Optimization cache, fixed folders of the delete helper,
                                       Intune check, thresholds); header versions 2.x.y or 3.x.y; UserScript of Health_Config.xml.
    3.1.0  2026-11-28  fubu2k          Detection.ps1: "not detected" is exit code 0 without output.
    3.1.0  2026-11-28  fubu2k          GPUpdate on Windows Server: only "/target:user /force" (mode from the mocked product type of Windows).
    3.1.0  2026-11-28  fubu2k          App retry of one app (SELFX_APP_ID): only the entries of this app while it failed or its download
                                       stalled; nothing for an app that changed or disappeared; no IME restart then; OtherSessions Block.
    3.1.0  2026-11-28  fubu2k          No Add-Type with source text in installed files (static check; three files of the window still allowed).
    3.1.0  2026-11-29  fubu2k          Plain-language texts against the scripts: a group that says "nothing is lost" has no script that deletes or closes user work;
                                       the optional texts (finding, not needed, terminal server) exist exactly where the script has that case.
    3.1.0  2026-11-28  fubu2k          No exception any more: the window, the status icon and the pipe client use SelfXNative.dll.
    3.1.0  2026-11-29  fubu2k          SelfX_Updates_Install.ps1 removed (the row Updates opens the Settings app): its tests are gone.
    3.1.0  2026-11-29  fubu2k          Rebuild of the Windows search (SelfX_Search_ResetIndex.ps1): every requirement alone and several at once
                                       (exit 10-16, 21, nothing changed), timestamp before the reset, HRESULT error and timeout (exit 20),
                                       wrong hash with the real loader (21), stop or start of WSearch too slow (22, no hard end), wrappers
                                       with mocked service and registry, static checks (no deletion, no process start, no sc.exe, net.exe).
    3.1.1  2026-12-01  fubu2k          No empty catch block in Self_X.ps1, SelfX_Tray.ps1 and the helper files of the window (fixed log line instead)
    3.1.1  2026-12-01  fubu2k          Citrix Workspace restart: not installed ends with exit code 3 (not needed)
    3.1.1  2026-12-02  fubu2k          B42: the user actions for Teams, Word, Excel, Outlook, Chrome, Firefox, the Office license and OneDrive end with exit
                                       code 3 when the app is missing (app present, missing, not running; nothing closed, started or written); Outlook add-in
                                       writes no registry value without Outlook; the IME restart ends with exit code 3 without the service.
    3.1.1  2026-12-02  fubu2k          B42 review: Word, Excel, Outlook and the Outlook add-in start the app with the checked path when it is not running (one
                                       Start-Process, no argument; only the new Outlook running: classic Outlook is started); the add-in counts its registry values;
                                       a dead call of the add-in test removed.
    3.1.1  2026-12-02  fubu2k          B47: network restart of physical adapters that are up or disconnected, the wait for the adapters that
                                       were up, information lines, access denied per adapter, no IP or MAC in the log.
    3.1.1  2026-12-02  fubu2k          Fix_IME: the text group of the repair of the Intune service row has a NotNeeded text, because the script has exit 3.
    3.1.1  2026-12-03  fubu2k          B45: Device slow reports the freed bytes of the whole TEMP tree (folder tree, file in use, empty folder, empty TEMP)
                                       in exactly one output line.
    3.1.4  2026-12-03  fubu2k          B62: the app retry without the Intune service ends with exit 3 (no registry read or change, no restart; the
                                       IME cache is hidden from the script); group Fix_Applications needs a NotNeeded text
    3.1.5  2026-12-04  fubu2k          R2-F: app retry and Defender quick scan name nothing of other users: a mocked IME cache with a device app, an app of
                                       the caller and an app of another user (output and script log without name and user object ID, number 3), an
                                       unknown cache key (no path, exit 1), two detections (number, no name), an exception with a
                                       path (type only)
    3.1.6  2026-12-06  fubu2k          F3: Detection.ps1 logs its result only while the install folder exists (without it, as on the CI runner, no
                                       log line is expected)
    3.1.7    2026-12-08  fubu2k               Folders ProgramFiles\SelfXService and ProgramData\SelfXService
    3.1.9    2026-12-09  fubu2k               Device slow: a file held open with delete sharing is not counted as freed
    3.1.10   2026-12-09  fubu2k               Settings actions of the catalogue (pages of the Settings app) have no script, like Link actions
    3.1.11   2026-12-10  fubu2k               F12: the group Device_KeyboardLayout has its NotNeeded text (exit 3 of SelfX_Keyboard_ResetLayout.ps1); its own test is Test-KeyboardLayout.ps1
    3.1.12   2026-12-13  fubu2k               F26: the search rebuild reads SearchIndexer.exe only through Get-SelfXSearchIndexerProcess of HealthStatus.ps1 (static check)
    3.1.13   2026-12-13  fubu2k               F23: both Teams actions close a program named Teams outside the program places of the classic Teams, never open or start it
    3.1.14   2026-12-28  fubu2k               The group Account_SignInRepair has its NotNeeded text (exit 3 of SelfX_Account_RepairSignIn.ps1); its own test is Test-SignInRepair.ps1
    3.1.15   2026-12-28  fubu2k               Get-SelfXSecureBootCertificateState (state of the Secure Boot certificates of 2023)
    3.1.16   2027-01-01  fubu2k               Comments name AGENTS.md, which replaces CLAUDE.md
#>
param([string]$SelfXInstallFolder = (Join-Path $env:ProgramFiles 'SelfXService'))
$ErrorActionPreference = 'Stop'
Import-Module Microsoft.PowerShell.Utility
Import-Module Microsoft.PowerShell.Management
Import-Module Microsoft.PowerShell.Security
$sources = Join-Path $PSScriptRoot 'Sources'
$scripts = Join-Path $sources 'Scripts_to_run'

$script:assertions = 0
function Assert-Equal($Actual, $Expected, $Message) {
	$script:assertions++
	if ($Actual -ne $Expected) { throw "$Message : expected '$Expected', got '$Actual'." }
}

# Nothing is compiled on a device (AGENTS.md 3.4): no installed script uses Add-Type with source text, in any context. The native
# calls of the window, the status icon and the pipe client come from the built SelfXNative.dll.
$installed = @(Get-ChildItem -LiteralPath $sources -Recurse -File -Filter '*.ps1') + @(Get-Item -LiteralPath (Join-Path $PSScriptRoot 'Install.ps1'), (Join-Path $PSScriptRoot 'Uninstall.ps1'), (Join-Path $PSScriptRoot 'Detection.ps1'))
foreach ($file in $installed) {
	$compiles = [regex]::IsMatch([IO.File]::ReadAllText($file.FullName), '(?im)^[^#\r\n]*\bAdd-Type\b[^\r\n]*-(TypeDefinition|MemberDefinition)\b')
	Assert-Equal $compiles $false "No Add-Type with source text in the installed file $($file.Name)"
}
Assert-Equal ([regex]::IsMatch([IO.File]::ReadAllText((Join-Path $scripts 'Collect-DeviceLogs.ps1')), 'OOBEComplete\(')) $false 'Collect-DeviceLogs.ps1 (SYSTEM) no longer declares the OOBEComplete API'
foreach ($name in 'Self_X.ps1', 'SelfX_Tray.ps1', 'SelfXServiceClient.ps1') {
	$text = [IO.File]::ReadAllText((Join-Path $sources $name))
	Assert-Equal ([regex]::IsMatch($text, '(?im)^[^#\r\n]*\b(DllImport|ComImport)\b')) $false "$name declares no native call (SelfXNative.dll)"
}

#----------------------------------------------------------------------------------------------------
# Mocks: everything that could change this device. Functions take precedence over cmdlets; module
# autoloading is disabled, so no real module can replace a mock.
#----------------------------------------------------------------------------------------------------
# Global: inside the mocks "$script:" would be the scope of the tested script.
$global:SelfXTestCalls = New-Object System.Collections.Generic.List[string]
$script:calls = $global:SelfXTestCalls
$global:FakeProcesses = New-Object System.Collections.Generic.List[object]
# No empty catch block in the window and its helper files: a failure leaves one fixed log line instead.
foreach ($emptyCatchFile in 'Self_X.ps1', 'SelfX_Tray.ps1', 'HealthStatus.ps1', 'CopilotFacts.ps1', 'CopilotClipboard.ps1', 'SelfXOffice.ps1', 'SupportReport.ps1') {
	$emptyCatchText = [IO.File]::ReadAllText((Join-Path $sources $emptyCatchFile))
	Assert-Equal ([regex]::IsMatch($emptyCatchText, 'catch\s*(\[[^\]]+\])?\s*\{\s*(#[^\r\n]*)?\s*\}')) $false "$emptyCatchFile has no empty catch block"
	Assert-Equal ([regex]::IsMatch($emptyCatchText, 'catch \{ if \([^\r\n]*Write-SelfXLog[^\r\n]*Exception\.Message')) $false "${emptyCatchFile}: a catch block logs the exception type, never its text"
}
function global:New-FakeProcess([string]$Name, [string]$Path) {
	$process = [pscustomobject]@{ ProcessName = $Name; Name = $Name; Path = $Path; SessionId = 1; Id = (Get-Random -Minimum 10000 -Maximum 99999) }
	$global:FakeProcesses.Add($process)
}
function global:Get-Process {
	param([Parameter(Position = 0)][string[]]$Name, [int]$Id)
	if ($PSBoundParameters.ContainsKey('Id')) { return [pscustomobject]@{ Id = $Id; SessionId = 1 } }
	@($global:FakeProcesses | Where-Object { $p = $_; -not $Name -or ($Name | Where-Object { $p.ProcessName -like $_ }) })
}
function global:Stop-Process {
	param([Parameter(ValueFromPipeline = $true)]$InputObject, [switch]$Force)
	process { foreach ($item in @($InputObject)) { if ($item) { $global:SelfXTestCalls.Add("Stop-Process $($item.ProcessName)"); if (-not $global:StopIgnored) { [void]$global:FakeProcesses.Remove($item) } } } }
}
function global:Start-Process {
	param([Parameter(Position = 0)][string]$FilePath, [Parameter(Position = 1)]$ArgumentList, [switch]$PassThru, [switch]$Wait, $WindowStyle, $RedirectStandardInput)
	$global:SelfXTestCalls.Add("Start-Process $FilePath $(@($ArgumentList) -join ' ')".Trim())
	if ($RedirectStandardInput) { $global:SelfXTestCalls.Add("  stdin-empty=$((Get-Item -LiteralPath $RedirectStandardInput).Length -eq 0)") }
	if ($PassThru) { $fake = [pscustomobject]@{ ExitCode = $(if ($null -ne $global:ProcExit) { $global:ProcExit } else { 0 }) }; $fake | Add-Member ScriptMethod WaitForExit { param($ms) -not $global:ProcHang }; $fake | Add-Member ScriptMethod Kill { $global:SelfXTestCalls.Add('Kill') }; return $fake }
}
function global:Start-Sleep { param([int]$Seconds, [int]$Milliseconds) }
function global:Restart-Service { param($Name, [switch]$Force, $ErrorAction) $global:SelfXTestCalls.Add("Restart-Service $Name") }
function global:Get-Service { param($Name, $ErrorAction) if ($global:FakeServiceMissing) { return $null }; [pscustomobject]@{ Name = $Name; Status = 'Running' } }
# The network cmdlets (compatibility layer in PowerShell 7) are not used any more: calling them fails the test. SelfXNetwork.ps1 reads CIM.
function global:Restart-NetAdapter { throw 'Restart-NetAdapter is not allowed (use SelfXNetwork.ps1)' }
function global:Get-NetAdapter { throw 'Get-NetAdapter is not allowed (use SelfXNetwork.ps1)' }
function global:Get-NetRoute { throw 'Get-NetRoute is not allowed (use SelfXNetwork.ps1)' }
# Repair-Volume and Clear-DnsClientCache (compatibility layer in PowerShell 7) are not used any more: calling them fails the test. The scripts use CIM.
function global:Repair-Volume { throw 'Repair-Volume is not allowed (use CIM MSFT_Volume.Repair)' }
function global:Clear-RecycleBin { param([switch]$Force, $Confirm, $ErrorAction) $global:SelfXTestCalls.Add('Clear-RecycleBin'); throw 'The system cannot find the path specified.' }
function global:Clear-DnsClientCache { throw 'Clear-DnsClientCache is not allowed (use CIM MSFT_DNSClientCache.Clear)' }
# The Defender module is not used any more (compatibility layer in PowerShell 7): calling it fails the test. SelfXDefender.ps1 reads CIM.
function global:Get-MpComputerStatus { throw 'Get-MpComputerStatus is not allowed (use SelfXDefender.ps1)' }
function global:Update-MpSignature { throw 'Update-MpSignature is not allowed (use SelfXDefender.ps1)' }
# Only the two network classes are simulated (raw CIM objects of root\StandardCimv2); every other class or method fails the test.
function global:Get-CimInstance {
	param($Namespace, $ClassName, $Filter, $ErrorAction)
	if ($Namespace -eq 'root\StandardCimv2' -and $ClassName -eq 'MSFT_NetAdapter') { if ($global:FakeCimFails) { throw 'Mock CIM denied' }; $global:FakeAdapterReads++; return $global:FakeAdapters }
	if ($Namespace -eq 'root\Microsoft\Windows\Defender' -and $ClassName -eq 'MSFT_MpComputerStatus') { return [pscustomobject]@{ AntivirusSignatureVersion = $global:SignatureVersion; AntivirusSignatureLastUpdated = [datetime]'2026-11-06 10:00'; AMServiceEnabled = $(if ($null -ne $global:DefenderActive) { $global:DefenderActive } else { $true }); AntivirusEnabled = $(if ($null -ne $global:DefenderActive) { $global:DefenderActive } else { $true }); AMRunningMode = 'Normal' } }
	if ($Namespace -eq 'root\Microsoft\Windows\Defender' -and $ClassName -eq 'MSFT_MpThreatDetection') { return @($global:FakeDetections) }
	if ($Namespace -eq 'root\Microsoft\Windows\Defender' -and $ClassName -eq 'MSFT_MpThreat') { return @([pscustomobject]@{ ThreatID = 2147519003; ThreatName = 'Virus:DOS/EICAR_Test_File' }, [pscustomobject]@{ ThreatID = 2147519004; ThreatName = 'Trojan:Win32/SecretOtherUser.A' }) }
	if ($Namespace -ne 'root\StandardCimv2' -and $ClassName -eq 'Win32_ComputerSystem') { return [pscustomobject]@{ PartOfDomain = $(if ($null -ne $global:PartOfDomain) { $global:PartOfDomain } else { $true }) } }
	if ($Namespace -eq 'root\CIMV2\Security\MicrosoftVolumeEncryption' -and $ClassName -eq 'Win32_EncryptableVolume') { if ($global:FakeCimFails) { throw 'Mock CIM denied' }; return $global:FakeVolumes }
	if ($Namespace -eq 'root\CIMV2\Security\MicrosoftTpm' -and $ClassName -eq 'Win32_Tpm') { if ($global:FakeCimFails) { throw 'Mock CIM denied' }; return $global:FakeTpm }
	if ($Namespace -eq 'root\Microsoft\Windows\Storage' -and $ClassName -eq 'MSFT_Volume') { return @([pscustomobject]@{ DriveLetter = [char]'Z' }, [pscustomobject]@{ DriveLetter = [char]("$env:SystemDrive".TrimEnd(':', '\')[0]) }) }
	if ($Namespace -eq 'root\StandardCimv2' -and $ClassName -eq 'MSFT_NetRoute') { if ($global:FakeCimFails) { throw 'Mock CIM denied' }; return $global:FakeRoutes }
	throw "Get-CimInstance is not allowed in tests ($ClassName)"
}
function global:Invoke-CimMethod {
	param($InputObject, $Namespace, $ClassName, $MethodName, $Arguments, $ErrorAction)
	if ($Namespace -eq 'root\StandardCimv2' -and $ClassName -eq 'MSFT_DNSClientCache' -and $MethodName -eq 'Clear') {
		$global:SelfXTestCalls.Add('Dns-Clear')
		if ($global:DnsFails) { throw 'Access denied' }
		return $null
	}
	if ($MethodName -eq 'Repair' -and $InputObject.DriveLetter) {
		$global:SelfXTestCalls.Add("Repair $($InputObject.DriveLetter) offline=$($Arguments.OfflineScanAndFix)")
		return [pscustomobject]@{ ReturnValue = $(if ($null -ne $global:RepairReturn) { $global:RepairReturn } else { 0 }); Output = 0 }
	}
	if ($Namespace -eq 'root\Microsoft\Windows\Defender' -and $ClassName -eq 'MSFT_MpSignature' -and $MethodName -eq 'Update') {
		$global:SelfXTestCalls.Add('Defender-Update')
		if ($global:UpdateFails) { throw 'No connection' }
		$global:SignatureVersion = '1.441.99.0'
		return [pscustomobject]@{ ReturnValue = $(if ($null -ne $global:UpdateReturn) { $global:UpdateReturn } else { 0 }) }
	}
	if ($Namespace -eq 'root\Microsoft\Windows\Defender' -and $ClassName -eq 'MSFT_MpScan' -and $MethodName -eq 'Start') {
		$global:SelfXTestCalls.Add("Defender-Scan type=$($Arguments.ScanType)")
		if ($global:ScanFails) { throw $(if ($global:ScanFailText) { $global:ScanFailText } else { 'Scan failed' }) }
		return [pscustomobject]@{ ReturnValue = $(if ($null -ne $global:ScanReturn) { $global:ScanReturn } else { 0 }) }
	}
	if ($MethodName -ne 'Restart' -or -not $InputObject.InterfaceIndex) { throw 'Invoke-CimMethod is not allowed in tests' }
	$global:SelfXTestCalls.Add("Restart-NetAdapter $($InputObject.Name)")
	# Adapter restart: a refused call throws as CIM does without the right (access denied); an adapter that stays down keeps status 2.
	if (@($global:FakeRestartDenied) -contains $InputObject.Name) { throw [UnauthorizedAccessException]::new('Access denied') }
	if (@($global:FakeStayDown) -contains $InputObject.Name) { $InputObject.InterfaceOperationalStatus = 2 }
	if (@($global:FakeComeUp) -contains $InputObject.Name) { $InputObject.InterfaceOperationalStatus = 1; $InputObject.OperationalStatusDownMediaDisconnected = $false }
}
function global:Register-ScheduledTask { throw 'Forbidden in tests' }
function global:New-ScheduledTask { throw 'Forbidden in tests' }
function global:New-ScheduledTaskAction { throw 'Forbidden in tests' }
function global:Start-ScheduledTask { throw 'Forbidden in tests' }
# Registry: HKCU / HKLM writes are only recorded; file system calls go to the real cmdlets (sandbox).
function global:Set-ItemProperty {
	param([string]$LiteralPath, [string]$Path, $Name, $Value, $Type, [switch]$Force)
	$target = "$LiteralPath$Path"
	if ($target -like 'HK*') { $global:SelfXTestCalls.Add("Set-ItemProperty $target $Name=$Value"); return }
	Microsoft.PowerShell.Management\Set-ItemProperty @PSBoundParameters
}
function global:New-Item {
	param([string]$Path, [string]$ItemType, [switch]$Force, $Value)
	if ($Path -like 'HK*') { $global:SelfXTestCalls.Add("New-Item $Path"); return }
	Microsoft.PowerShell.Management\New-Item @PSBoundParameters
}
$PSModuleAutoLoadingPreference = 'None'
foreach ($name in 'Get-Process', 'Stop-Process', 'Start-Process', 'Restart-Service', 'Get-Service', 'Restart-NetAdapter', 'Get-NetAdapter', 'Get-NetRoute',
	'Repair-Volume', 'Clear-RecycleBin', 'Clear-DnsClientCache', 'Update-MpSignature', 'Get-MpComputerStatus', 'Get-CimInstance', 'Invoke-CimMethod',
	'Register-ScheduledTask', 'New-ScheduledTask', 'Start-ScheduledTask', 'Set-ItemProperty', 'New-Item', 'Start-Sleep') {
	Assert-Equal (Get-Command $name).CommandType Function "Mock resolution: $name"
}

# Sandbox for the profile folders, TEMP and ProgramData (logs).
$sandbox = Join-Path ([IO.Path]::GetTempPath()) ('SelfXScriptTests-' + [guid]::NewGuid().ToString('N'))
$saved = @{ LOCALAPPDATA = $env:LOCALAPPDATA; APPDATA = $env:APPDATA; TEMP = $env:TEMP; TMP = $env:TMP; ProgramData = $env:ProgramData }
function New-SandboxFile([string]$Path) { [void][IO.Directory]::CreateDirectory((Split-Path -Parent $Path)); [IO.File]::WriteAllText($Path, 'x') }
function Get-SandboxLog([string]$Component) {
	$files = @(Get-ChildItem -LiteralPath $sandbox -Recurse -File -Filter "$($Component)_*.log" -ErrorAction SilentlyContinue)
	return (($files | ForEach-Object { [IO.File]::ReadAllText($_.FullName) }) -join "`n")
}
function Invoke-TestScript([string]$Name, [hashtable]$Arguments = @{}) {
	$script:calls.Clear()
	$global:LASTEXITCODE = $null
	$result = [pscustomobject]@{ ExitCode = $null; Output = @(); Error = '' }
	try { $result.Output = @(& (Join-Path $scripts $Name) @Arguments 2>&1); $result.ExitCode = $global:LASTEXITCODE }
	catch { $result.Error = "$($_.Exception.Message) @ $($_.ScriptStackTrace -replace '\r?\n', ' <- ')"; $result.ExitCode = 1 }
	return $result
}
# Runs the script with the Program Files folders pointing to an empty folder (the developer PC may have Chrome, Firefox or OneDrive installed).
function Invoke-TestScriptNoProgramFiles([string]$Name) {
	$savedPf = @{ PF = $env:ProgramFiles; PF6432 = $env:ProgramW6432; PF86 = ${env:ProgramFiles(x86)} }
	$env:ProgramFiles = Join-Path $sandbox 'NoPf'; $env:ProgramW6432 = $env:ProgramFiles; ${env:ProgramFiles(x86)} = $env:ProgramFiles
	try { return (Invoke-TestScript $Name) }
	finally { $env:ProgramFiles = $savedPf.PF; $env:ProgramW6432 = $savedPf.PF6432; ${env:ProgramFiles(x86)} = $savedPf.PF86 }
}

try {
	[void][IO.Directory]::CreateDirectory($sandbox)
	$env:LOCALAPPDATA = Join-Path $sandbox 'Local'
	$env:APPDATA = Join-Path $sandbox 'Roaming'
	$env:TEMP = Join-Path $sandbox 'Temp'
	$env:TMP = $env:TEMP
	$env:ProgramData = Join-Path $sandbox 'ProgramData'
	foreach ($folder in $env:LOCALAPPDATA, $env:APPDATA, $env:TEMP, $env:ProgramData) { [void][IO.Directory]::CreateDirectory($folder) }

	#------------------------------------------------------------------------------------------------
	# Static checks: header, logging, references
	#------------------------------------------------------------------------------------------------
	$catalog = [xml][IO.File]::ReadAllText("$sources\Issues_List.xml")
	$health = [xml][IO.File]::ReadAllText("$sources\Health_Config.xml")
	$referenced = @($catalog.SelectNodes('//Action/Script') | ForEach-Object { $_.InnerText.Trim() }) + @($health.SelectNodes('//Remediation') | ForEach-Object { $_.GetAttribute('Script') }) +
		@($health.SelectNodes('//Remediation[@UserScript]') | ForEach-Object { $_.GetAttribute('UserScript') })
	$script:unused = @()
	foreach ($name in ($referenced | Sort-Object -Unique)) { Assert-Equal (Test-Path -LiteralPath (Join-Path $scripts $name)) $true "Referenced script exists: $name" }
	foreach ($file in Get-ChildItem -LiteralPath $scripts -Filter '*.ps1') {
		if ($file.Name -eq 'Collect-DeviceLogs.ps1') { continue }   # external collector, logged by SelfX_Device_CollectLogs.ps1
		$text = [IO.File]::ReadAllText($file.FullName)
		# Code checks only after the header (its history describes the former behaviour).
		$code = $text.Substring($text.IndexOf('#>') + 2)
		$errors = $null
		[void][Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$errors)
		Assert-Equal @($errors).Count 0 "$($file.Name) parses"
		Assert-Equal ($text -match 'Version\s*:\s*[23]\.\d+\.\d+') $true "$($file.Name) header version 2.x.y or 3.x.y"
		Assert-Equal ($code.Contains('Initialize-SelfXLog')) $true "$($file.Name) initializes the logging"
		Assert-Equal ($code -match '(?i)-like\s+"\*(word|teams)\*"') $false "$($file.Name) uses no *word* / *teams* wildcards"
		Assert-Equal ($code.Contains('echo Y|')) $false "$($file.Name) does not answer prompts in English only"
		Assert-Equal ($code -match '(?i)C:\\Users\\') $false "$($file.Name) uses no fixed C:\Users path"
		Assert-Equal ($code -match "(?i)Start-Process\s+-FilePath\s+'[A-Za-z]+\.exe'") $false "$($file.Name) starts no program by a bare name"
		if ($referenced -notcontains $file.Name) { $script:unused += $file.Name }
	}
	# Processes of a user action are stopped only in the caller's own session (19a). Mock tests cannot show this:
	# the mocked Get-Process always reports session 1, so the rule is checked in the source.
	foreach ($file in Get-ChildItem -LiteralPath $scripts -Filter '*.ps1') {
		$text = [IO.File]::ReadAllText($file.FullName)
		if ($text -notmatch 'Context\s*:\s*User' -or $text -notmatch 'Stop-Process') { continue }
		Assert-Equal ($text -match '\.SessionId\s*-eq\s*\$session') $true "$($file.Name) stops only processes of its own session"
	}
	# XML files are read through an XmlReader that prohibits DTDs (no entity expansion, no external resolution).
	foreach ($file in Get-ChildItem -LiteralPath $sources -Filter '*.ps1' -Recurse) {
		$text = [IO.File]::ReadAllText($file.FullName)
		$loads = @([regex]::Matches($text, '(?i)\.Load\((?!\$(XmlReader|reader)\))'))
		Assert-Equal $loads.Count 0 "$($file.Name) loads XML only through the DTD-prohibiting reader"
		If ($text -match '(?i)\$(XmlReader|reader)\)') { Assert-Equal ($text -match '(?i)DtdProcessing\s*=\s*\[(System\.)?Xml\.DtdProcessing\]::Prohibit') $true "$($file.Name) prohibits DTDs" }
	}
	foreach ($action in $catalog.SelectNodes('//Action')) {
		if ($action.Context.Trim() -in 'Link', 'Settings') { continue }   # Link and Settings actions open an address or a page and have no script
		$text = [IO.File]::ReadAllText((Join-Path $scripts $action.Script.Trim()))
		Assert-Equal ($text -match "Context\s*:\s*$($action.Context.Trim())") $true "$($action.Script) header context matches the catalog ($($action.GetAttribute('Id')))"
	}
	# A repair with Settings opens a page of the Settings app and has no script (Test-Catalog.ps1 checks it).
	foreach ($remediation in $health.SelectNodes('//Remediation[not(@Settings)]')) {
		Assert-Equal ([IO.File]::ReadAllText((Join-Path $scripts $remediation.GetAttribute('Script'))) -match 'Context\s*:\s*System') $true "$($remediation.GetAttribute('Script')) runs as System"
		if ($remediation.HasAttribute('UserScript')) {
			Assert-Equal ([IO.File]::ReadAllText((Join-Path $scripts $remediation.GetAttribute('UserScript'))) -match 'Context\s*:\s*User') $true "$($remediation.GetAttribute('UserScript')) runs as the user"
		}
	}

	# Plain-language texts against the scripts (26b). The texts are written for laypeople; this keeps them true:
	# - a group that says "nothing can be lost" (Loses Nothing="true") must not belong to a script that deletes files or closes a
	#   program with user work (Office, Teams, browsers, Outlook). SelfX_Device_GpUpdate.ps1 only removes its own empty input file.
	# - the optional texts exist exactly where the script has that case: a scan with findings (exit 2), a device that needs no change
	#   (exit 3 of the group policy update, exit 14 of the search repair) and the user-only arguments on a terminal server.
	$plainDocs = @{}
	foreach ($culture in 'en', 'de') { $plainDocs[$culture] = [xml][IO.File]::ReadAllText("$sources\Languages\$culture.xml") }
	$workPattern = '(?i)Remove-Item|Clear-RecycleBin|Stop-SelfXOfficeApp|ms-teams|\bchrome\b|msedge|firefox|WINWORD|EXCEL\.EXE|OUTLOOK|Remove-SelfX'
	$ownTempOnly = @('SelfX_Device_GpUpdate.ps1')
	function Get-ScriptCode([string]$Name) {
		$text = [IO.File]::ReadAllText((Join-Path $scripts $Name))
		return $text.Substring($text.IndexOf('#>') + 2)
	}
	$groupScripts = @{}
	foreach ($action in $catalog.SelectNodes('//Action')) {
		if ($action.Context.Trim() -in 'Link', 'Settings') { continue }
		$groupId = $action.Plain.Trim()
		if (-not $groupScripts.ContainsKey($groupId)) { $groupScripts[$groupId] = New-Object System.Collections.Generic.List[string] }
		if (-not $groupScripts[$groupId].Contains($action.Script.Trim())) { $groupScripts[$groupId].Add($action.Script.Trim()) }
	}
	foreach ($remediation in $health.SelectNodes('//Remediation[not(@Settings)]')) {
		$groupId = "Fix_$($remediation.GetAttribute('Id'))"
		$groupScripts[$groupId] = New-Object System.Collections.Generic.List[string]
		$groupScripts[$groupId].Add($remediation.GetAttribute('Script'))
		if ($remediation.HasAttribute('UserScript')) { $groupScripts[$groupId].Add($remediation.GetAttribute('UserScript')) }
	}
	foreach ($groupId in $groupScripts.Keys) {
		$isFix = $groupId.StartsWith('Fix_')
		foreach ($culture in 'en', 'de') {
			$group = $plainDocs[$culture].SelectSingleNode("/SelfX_Language/Catalog/Plain/Group[@Id='$groupId']")
			Assert-Equal ($null -ne $group) $true "$culture.xml has the plain-language text group $groupId"
			if ($null -eq $group) { continue }
			$nothing = $group.SelectSingleNode('Loses').GetAttribute('Nothing') -eq 'true'
			foreach ($scriptName in $groupScripts[$groupId]) {
				if ($ownTempOnly -contains $scriptName) { continue }
				$pattern = if ($isFix) { $workPattern + '|shutdown\.exe' } else { $workPattern }
				if ($nothing) { Assert-Equal ((Get-ScriptCode $scriptName) -match $pattern) $false "$culture.xml group ${groupId}: says nothing is lost, but $scriptName deletes files or closes a program" }
			}
		}
	}
	$optionalCases = @(
		@{ Group = 'Defender_QuickScan'; Script = 'SelfX_Defender_QuickScan.ps1'; Needs = @('Finding'); Code = @('exit 2') },
		@{ Group = 'Device_GpUpdate'; Script = 'SelfX_Device_GpUpdate.ps1'; Needs = @('NotNeeded', 'What_TerminalServer'); Code = @('exit 3', '/target:user') },
		@{ Group = 'Fix_SearchIndex'; Script = 'SelfX_Search_ResetIndex.ps1'; Needs = @('NotNeeded'); Code = @("'ok' { return 14 }") },
		@{ Group = 'Citrix_Restart'; Script = 'SelfX_Citrix_RestartWorkspace.ps1'; Needs = @('NotNeeded'); Code = @('exit 3') },
		@{ Group = 'Teams_ResetCache'; Script = 'SelfX_Teams_ResetCache.ps1'; Needs = @('NotNeeded'); Code = @('exit 3') },
		@{ Group = 'Word_Reboot'; Script = 'SelfX_Word_Reboot.ps1'; Needs = @('NotNeeded'); Code = @('exit 3') },
		@{ Group = 'Excel_Reboot'; Script = 'SelfX_Excel_Reboot.ps1'; Needs = @('NotNeeded'); Code = @('exit 3') },
		@{ Group = 'Excel_NewInstance'; Script = 'SelfX_Excel_NewInstance.ps1'; Needs = @('NotNeeded'); Code = @('exit 3') },
		@{ Group = 'Outlook_Reboot'; Script = 'SelfX_Outlook_Reboot.ps1'; Needs = @('NotNeeded'); Code = @('exit 3') },
		@{ Group = 'Outlook_TeamsAddIn'; Script = 'SelfX_Outlook_TeamsAddIn.ps1'; Needs = @('NotNeeded'); Code = @('exit 3') },
		@{ Group = 'Outlook_AutoComplete'; Script = 'SelfX_Outlook_CleanAutoComplete.ps1'; Needs = @('NotNeeded'); Code = @('exit 3') },
		@{ Group = 'Chrome_Cache'; Script = 'SelfX_Browser_ClearChromeCache.ps1'; Needs = @('NotNeeded'); Code = @('exit 3') },
		@{ Group = 'Firefox_Cache'; Script = 'SelfX_Browser_ClearFirefoxCache.ps1'; Needs = @('NotNeeded'); Code = @('exit 3') },
		@{ Group = 'Office_ResetLicence'; Script = 'SelfX_Office_ResetLicence.ps1'; Needs = @('NotNeeded'); Code = @('exit 3') },
		@{ Group = 'OneDrive_Restart'; Script = 'SelfX_OneDrive_Reboot.ps1'; Needs = @('NotNeeded'); Code = @('exit 3') },
		@{ Group = 'OneDrive_Start'; Script = 'SelfX_OneDrive_Run.ps1'; Needs = @('NotNeeded'); Code = @('exit 3') },
		@{ Group = 'OneDrive_Reset'; Script = 'SelfX_OneDrive_Reset.ps1'; Needs = @('NotNeeded'); Code = @('exit 3') },
		@{ Group = 'Intune_Restart'; Script = 'SelfX_Intune_RestartService.ps1'; Needs = @('NotNeeded'); Code = @('exit 3') },
		@{ Group = 'Fix_IME'; Script = 'SelfX_Intune_RestartService.ps1'; Needs = @('NotNeeded'); Code = @('exit 3') },
		@{ Group = 'Fix_Applications'; Script = 'SelfX_Apps_RetryInstall.ps1'; Needs = @('NotNeeded'); Code = @('exit 3') },
		@{ Group = 'Device_KeyboardLayout'; Script = 'SelfX_Keyboard_ResetLayout.ps1'; Needs = @('NotNeeded'); Code = @('return 3') },
		@{ Group = 'Account_SignInRepair'; Script = 'SelfX_Account_RepairSignIn.ps1'; Needs = @('NotNeeded'); Code = @('return 3') }
	)
	foreach ($culture in 'en', 'de') {
		foreach ($group in $plainDocs[$culture].SelectNodes('/SelfX_Language/Catalog/Plain/Group')) {
			$case = $optionalCases | Where-Object { $_.Group -ceq $group.GetAttribute('Id') }
			foreach ($field in 'Finding', 'NotNeeded', 'What_TerminalServer') {
				$has = $null -ne $group.SelectSingleNode($field)
				$needed = ($null -ne $case) -and ($case.Needs -contains $field)
				Assert-Equal $has $needed "$culture.xml group $($group.GetAttribute('Id')): $field exists exactly where the script has that case"
			}
		}
	}
	foreach ($case in $optionalCases) {
		$code = (Get-ScriptCode $case.Script).ToLowerInvariant()
		foreach ($needle in $case.Code) { Assert-Equal $code.Contains($needle) $true "$($case.Script) has the case that the texts of $($case.Group) describe ($needle)" }
	}

	#------------------------------------------------------------------------------------------------
	# User actions
	#------------------------------------------------------------------------------------------------
	# B42: app missing (no program, no data folder, not running) = exit 3, nothing closed, nothing removed.
	$run = Invoke-TestScriptNoProgramFiles 'SelfX_Browser_ClearChromeCache.ps1'
	Assert-Equal "$($run.ExitCode)|$($script:calls.Count)" '3|0' "Chrome cache: Chrome not installed = exit 3 and nothing done ($($run.Error))"
	Assert-Equal ((Get-SandboxLog 'SelfX_Browser_ClearChromeCache') -match 'not installed') $true 'Chrome cache: not installed is logged'
	$chrome = Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data\Default'
	foreach ($item in 'Cache\data_0', 'Code Cache\js\a', 'Cookies', 'Network\Cookies', 'History', 'Bookmarks') { New-SandboxFile (Join-Path $chrome $item) }
	New-FakeProcess 'chrome' 'C:\Program Files\Google\Chrome\Application\chrome.exe'
	$run = Invoke-TestScript 'SelfX_Browser_ClearChromeCache.ps1'
	Assert-Equal $run.ExitCode 0 "Chrome cache: exit code ($($run.Error) $($run.Output -join ' '))"
	Assert-Equal "$(Test-Path (Join-Path $chrome 'Cache'))/$(Test-Path (Join-Path $chrome 'Cookies'))/$(Test-Path (Join-Path $chrome 'Bookmarks'))" 'False/False/True' 'Chrome cache: caches removed, bookmarks kept'
	Assert-Equal ($script:calls -contains 'Stop-Process chrome') $true 'Chrome cache: Chrome closed'
	Assert-Equal ((Get-SandboxLog 'SelfX_Browser_ClearChromeCache') -match 'Removed Cache') $true 'Chrome cache: logged'

	$edge = Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\User Data\Default'
	foreach ($item in 'Cache\data_0', 'Code Cache\js\a', 'GPUCache\x', 'Cookies', 'Network\Cookies', 'History', 'Login Data', 'Bookmarks') { New-SandboxFile (Join-Path $edge $item) }
	New-FakeProcess 'msedge' 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
	$run = Invoke-TestScript 'SelfX_Browser_ClearEdgeCache.ps1'
	Assert-Equal $run.ExitCode 0 "Edge cache: exit code ($($run.Error) $($run.Output -join ' '))"
	Assert-Equal "$(Test-Path (Join-Path $edge 'Cache'))/$(Test-Path (Join-Path $edge 'Code Cache'))/$(Test-Path (Join-Path $edge 'GPUCache'))" 'False/False/False' 'Edge cache: cache folders removed'
	Assert-Equal "$(Test-Path (Join-Path $edge 'Cookies'))/$(Test-Path (Join-Path $edge 'Network\Cookies'))/$(Test-Path (Join-Path $edge 'History'))/$(Test-Path (Join-Path $edge 'Login Data'))/$(Test-Path (Join-Path $edge 'Bookmarks'))" 'True/True/True/True/True' 'Edge cache: cookies, history, passwords and bookmarks kept'
	Assert-Equal ($script:calls -contains 'Stop-Process msedge') $true 'Edge cache: Edge closed'
	Assert-Equal ((Get-SandboxLog 'SelfX_Browser_ClearEdgeCache') -match 'Removed Cache') $true 'Edge cache: logged'
	$run = Invoke-TestScript 'SelfX_Browser_ClearEdgeCache.ps1'
	Assert-Equal $run.ExitCode 0 'Edge cache: second run without cache folders is fine'

	$run = Invoke-TestScriptNoProgramFiles 'SelfX_Browser_ClearFirefoxCache.ps1'
	Assert-Equal "$($run.ExitCode)|$($script:calls.Count)" '3|0' "Firefox cache: Firefox not installed = exit 3 and nothing done ($($run.Error))"
	Assert-Equal ((Get-SandboxLog 'SelfX_Browser_ClearFirefoxCache') -match 'not installed') $true 'Firefox cache: not installed is logged'
	foreach ($root in $env:LOCALAPPDATA, $env:APPDATA) { New-SandboxFile (Join-Path $root 'Mozilla\Firefox\Profiles\abc.default\cache2\entries\x'); New-SandboxFile (Join-Path $root 'Mozilla\Firefox\Profiles\abc.default\cookies.sqlite'); New-SandboxFile (Join-Path $root 'Mozilla\Firefox\Profiles\abc.default\places.sqlite') }
	$run = Invoke-TestScript 'SelfX_Browser_ClearFirefoxCache.ps1'
	Assert-Equal $run.ExitCode 0 'Firefox cache: exit code'
	Assert-Equal "$(Test-Path (Join-Path $env:APPDATA 'Mozilla\Firefox\Profiles\abc.default\cookies.sqlite'))/$(Test-Path (Join-Path $env:APPDATA 'Mozilla\Firefox\Profiles\abc.default\places.sqlite'))" 'False/True' 'Firefox cache: cookies removed, places kept'
	Assert-Equal ((Get-SandboxLog 'SelfX_Browser_ClearFirefoxCache') -match '2 profile folder') $true 'Firefox cache: both profile roots logged'

	$global:DnsFails = $false
	Assert-Equal (Invoke-TestScript 'SelfX_Device_ClearCache.ps1').ExitCode 0 'DNS cache: exit code'
	Assert-Equal ($script:calls -join ';') 'Dns-Clear' 'DNS cache: cleared through CIM (MSFT_DNSClientCache.Clear) only'
	$global:DnsFails = $true
	Assert-Equal (Invoke-TestScript 'SelfX_Device_ClearCache.ps1').ExitCode 1 'DNS cache: failure is exit 1'
	Assert-Equal ((Get-SandboxLog 'SelfX_Device_ClearCache') -match 'Error.*Access denied') $true 'DNS cache: failure logged'

	New-SandboxFile (Join-Path $env:TEMP 'a.tmp'); New-SandboxFile (Join-Path $env:TEMP 'sub\b.tmp')
	$run = Invoke-TestScript 'SelfX_Device_DeviceSlow.ps1'
	Assert-Equal $run.ExitCode 0 'Device slow: an empty recycle bin is no error'
	Assert-Equal @(Get-ChildItem -LiteralPath $env:TEMP -Force | Where-Object { $_.Name -ne 'SelfX' }).Count 0 'Device slow: TEMP emptied'
	Assert-Equal ((Get-SandboxLog 'SelfX_Device_DeviceSlow') -match 'TEMP: 2 item\(s\) removed') $true 'Device slow: logged'
	Assert-Equal @($run.Output | Where-Object { "$_" -match '^SELFX_FREED_BYTES=\d+$' }).Count 1 'Device slow: one result line with the freed bytes, also when TEMP holds only tiny files'

	# Freed space counts every deleted file of the whole tree (not only the first level); a file in use is not counted.
	function New-SandboxBytes([string]$Path, [int]$Size) { [void][IO.Directory]::CreateDirectory((Split-Path -Parent $Path)); [IO.File]::WriteAllBytes($Path, (New-Object byte[] $Size)) }
	New-SandboxBytes (Join-Path $env:TEMP 'a.bin') 1000
	New-SandboxBytes (Join-Path $env:TEMP 'sub\b.bin') 2000
	New-SandboxBytes (Join-Path $env:TEMP 'sub\deep\c.bin') 3000
	[void][IO.Directory]::CreateDirectory((Join-Path $env:TEMP 'emptydir'))
	New-SandboxBytes (Join-Path $env:TEMP 'locked\keep.bin') 5000
	New-SandboxBytes (Join-Path $env:TEMP 'locked\other.bin') 700
	$lock = [IO.File]::Open((Join-Path $env:TEMP 'locked\keep.bin'), [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::None)
	try { $run = Invoke-TestScript 'SelfX_Device_DeviceSlow.ps1' } finally { $lock.Dispose() }
	Assert-Equal $run.ExitCode 0 'Device slow: a file in use is no failure'
	$freed = @($run.Output | Where-Object { "$_" -match '^SELFX_FREED_BYTES=\d+$' })
	Assert-Equal ($freed -join '|') 'SELFX_FREED_BYTES=6700' 'Device slow: freed bytes = all deleted files of the tree (1000 + 2000 + 3000 + 700), the file in use is not counted'
	# The window reads the output only after the end of the process: one line and nothing else (no progress, no other output).
	Assert-Equal (@($run.Output | ForEach-Object { "$_" }) -join '|') 'SELFX_FREED_BYTES=6700' 'Device slow: the output of the tree run is exactly one line'
	Assert-Equal "$(Test-Path (Join-Path $env:TEMP 'locked\keep.bin'))/$(Test-Path (Join-Path $env:TEMP 'locked\other.bin'))/$(Test-Path (Join-Path $env:TEMP 'sub'))/$(Test-Path (Join-Path $env:TEMP 'emptydir'))" 'True/False/False/False' 'Device slow: the file in use stays, everything else around it is deleted'
	Assert-Equal ((Get-SandboxLog 'SelfX_Device_DeviceSlow') -match '3 item\(s\) removed, [\d.,]+ MB freed .*1 item\(s\) in use or not accessible') $true 'Device slow: log names removed items, freed size and items in use'
	Remove-Item -LiteralPath (Join-Path $env:TEMP 'locked') -Recurse -Force
	# A file that another program holds open with delete sharing may be deleted, but Windows frees its space only when that program closes
	# it: it is never counted (the result named more than the drive gained).
	New-SandboxBytes (Join-Path $env:TEMP 'free.bin') 1500
	New-SandboxBytes (Join-Path $env:TEMP 'held.bin') 4000
	$shared = [IO.File]::Open((Join-Path $env:TEMP 'held.bin'), [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]'ReadWrite, Delete')
	try { $run = Invoke-TestScript 'SelfX_Device_DeviceSlow.ps1' } finally { $shared.Dispose() }
	Assert-Equal (@($run.Output | ForEach-Object { "$_" }) -join '|') 'SELFX_FREED_BYTES=1500' 'Device slow: a file held open with delete sharing is not counted as freed'
	Assert-Equal $run.ExitCode 0 'Device slow: a held file is no failure'
	Remove-Item -LiteralPath (Join-Path $env:TEMP 'held.bin') -Force -ErrorAction SilentlyContinue
	# An empty TEMP folder: nothing freed, result line with 0.
	$run = Invoke-TestScript 'SelfX_Device_DeviceSlow.ps1'
	Assert-Equal (@($run.Output | Where-Object { "$_" -match '^SELFX_FREED_BYTES=' }) -join '|') 'SELFX_FREED_BYTES=0' 'Device slow: empty TEMP = 0 bytes freed'
	Assert-Equal (@($run.Output | ForEach-Object { "$_" }) -join '|') 'SELFX_FREED_BYTES=0' 'Device slow: the output with an empty TEMP is exactly one line'
	Assert-Equal $run.ExitCode 0 'Device slow: empty TEMP is no failure'

	# Free up space, part of the user: recycle bin, TEMP; the Teams cache only while no Teams process of the session runs.
	$classicTeams = Join-Path $env:APPDATA 'Microsoft\Teams'
	$newTeams = Join-Path $env:LOCALAPPDATA 'Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams'
	New-SandboxFile (Join-Path $env:TEMP 'c.tmp'); New-SandboxFile (Join-Path $classicTeams 'GPUcache\x'); New-SandboxFile (Join-Path $classicTeams 'desktop-config.json'); New-SandboxFile (Join-Path $newTeams 'EBWebView\y')
	New-FakeProcess 'ms-teams' 'C:\Program Files\WindowsApps\MSTeams\ms-teams.exe'
	$run = Invoke-TestScript 'SelfX_Device_FreeSpaceUser.ps1'
	Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" '2|Clear-RecycleBin' "Free up space (user): Teams runs = exit 2, Teams not closed ($($run.Error))"
	Assert-Equal "$(Test-Path (Join-Path $env:TEMP 'c.tmp'))/$(Test-Path (Join-Path $classicTeams 'GPUcache'))/$(Test-Path (Join-Path $newTeams 'EBWebView'))" 'False/True/True' 'Free up space (user): TEMP emptied, Teams cache kept while Teams runs'
	$global:FakeProcesses.Clear()
	$run = Invoke-TestScript 'SelfX_Device_FreeSpaceUser.ps1'
	Assert-Equal $run.ExitCode 0 "Free up space (user): exit 0 when Teams is closed ($($run.Error))"
	Assert-Equal "$(Test-Path (Join-Path $classicTeams 'GPUcache'))/$(Test-Path (Join-Path $classicTeams 'desktop-config.json'))/$(Test-Path (Join-Path $newTeams 'EBWebView'))" 'False/True/False' 'Free up space (user): Teams cache removed, Teams settings kept'
	Assert-Equal @($script:calls | Where-Object { $_ -match 'Stop-Process|Start-Process' }).Count 0 'Free up space (user): no process closed or started'
	$freeUserLog = Get-SandboxLog 'SelfX_Device_FreeSpaceUser'
	Assert-Equal "$($freeUserLog -match 'Teams cache skipped')/$($freeUserLog -match 'Teams cache: 2 item')" 'True/True' 'Free up space (user): logged'
	$freeUserText = [IO.File]::ReadAllText((Join-Path $scripts 'SelfX_Device_FreeSpaceUser.ps1'))
	$freeUserCode = $freeUserText.Substring($freeUserText.IndexOf('#>') + 2)
	Assert-Equal ($freeUserCode -match '(?i)Stop-Process|Start-Process|SystemRoot|windir|Invoke-Expression|iex\b') $false 'Free up space (user): only the profile of the user, nothing is closed or started'

	# Outlook auto-complete list (SelfXOffice.ps1): program path independent of the Office version, bitness and installation type;
	# only a file below Program Files is used; registry reads are simulated, nothing outside the sandbox is read.
	$savedProgramFiles = @{ PF = $env:ProgramFiles; PF6432 = $env:ProgramW6432; PF86 = ${env:ProgramFiles(x86)} }
	$global:FakeRegValues = @{}; $global:FakeRegKeys = @{}
	function global:Get-ItemProperty {
		param($LiteralPath, $Path, $Name, $ErrorAction)
		if ("$LiteralPath" -like 'HKLM:*') { if ($global:FakeRegValues.ContainsKey("$LiteralPath")) { return $global:FakeRegValues["$LiteralPath"] }; return $null }
		Microsoft.PowerShell.Management\Get-ItemProperty @PSBoundParameters
	}
	function global:Get-ChildItem {
		param($LiteralPath, $Path, $Filter, [switch]$Recurse, [switch]$File, [switch]$Force, $ErrorAction)
		if ("$LiteralPath" -like 'HKLM:*') { if ($global:FakeRegKeys.ContainsKey("$LiteralPath")) { return @($global:FakeRegKeys["$LiteralPath"] | ForEach-Object { [pscustomobject]@{ PSChildName = $_ } }) }; return @() }
		Microsoft.PowerShell.Management\Get-ChildItem @PSBoundParameters
	}
	try {
		$pf64 = Join-Path $sandbox 'PF64'; $pf86 = Join-Path $sandbox 'PF86'
		$env:ProgramFiles = $pf64; $env:ProgramW6432 = $pf64; ${env:ProgramFiles(x86)} = $pf86
		$out64 = Join-Path $pf64 'Microsoft Office\root\Office16\OUTLOOK.EXE'
		$out86 = Join-Path $pf86 'Microsoft Office\root\Office16\OUTLOOK.EXE'
		$outMsi = Join-Path $pf64 'Microsoft Office\Office15\OUTLOOK.EXE'
		foreach ($file in $out64, $out86, $outMsi) { New-SandboxFile $file }
		$actionScript = 'SelfX_Outlook_CleanAutoComplete.ps1'

		New-FakeProcess 'OUTLOOK' $out64
		New-FakeProcess 'olk' 'C:\Program Files\WindowsApps\Microsoft.OutlookForWindows_1_x64__8wekyb3d8bbwe\olk.exe'
		$run = Invoke-TestScript $actionScript
		Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" "0|Stop-Process OUTLOOK;Start-Process $out64 /cleanautocompletecache" 'Auto-complete: running Outlook is closed and started with the switch'
		Assert-Equal @($global:FakeProcesses | Where-Object ProcessName -eq 'olk').Count 1 'Auto-complete: new Outlook keeps running'
		Assert-Equal ((Get-SandboxLog 'SelfX_Outlook_CleanAutoComplete') -match 'started with /cleanautocompletecache') $true 'Auto-complete: logged'
		$global:FakeProcesses.Clear()

		# Outlook not running, 32-bit Click-to-Run on 64-bit Windows: only the App Paths entry of the 32 bit view exists.
		$global:FakeRegValues['HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\App Paths\OUTLOOK.EXE'] = [pscustomobject]@{ '(default)' = $out86 }
		$run = Invoke-TestScript $actionScript
		Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" "0|Start-Process $out86 /cleanautocompletecache" 'Auto-complete: Outlook not running, 32-bit path from App Paths, started with the switch'
		$global:FakeRegValues.Clear()

		# MSI Office 2013 style layout: no App Paths, only InstallRoot of the version key.
		$global:FakeRegKeys['HKLM:\SOFTWARE\Microsoft\Office'] = @('15.0', 'Common')
		$global:FakeRegValues['HKLM:\SOFTWARE\Microsoft\Office\15.0\Outlook\InstallRoot'] = [pscustomobject]@{ Path = (Split-Path -Parent $outMsi) + '\' }
		$run = Invoke-TestScript $actionScript
		Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" "0|Start-Process $outMsi /cleanautocompletecache" 'Auto-complete: path from the Office InstallRoot of any version'
		$global:FakeRegValues.Clear(); $global:FakeRegKeys.Clear()

		# No classic Outlook found: nothing is started.
		New-FakeProcess 'olk' 'C:\Program Files\WindowsApps\Microsoft.OutlookForWindows_1_x64__8wekyb3d8bbwe\olk.exe'
		$run = Invoke-TestScript $actionScript
		Assert-Equal "$($run.ExitCode)|$($script:calls.Count)" '3|0' 'Auto-complete: only the new Outlook, classic Outlook not installed = exit 3, nothing closed and nothing started'
		Assert-Equal ((Get-SandboxLog 'SelfX_Outlook_CleanAutoComplete') -match 'not installed') $true 'Auto-complete: missing classic Outlook is logged as not installed'
		Assert-Equal ((Get-SandboxLog 'SelfX_Outlook_CleanAutoComplete') -match 'Error.*was not found') $false 'Auto-complete: a missing Outlook is no error line any more'
		$global:FakeProcesses.Clear()

		# Outlook runs from a folder outside Program Files and no valid path is registered: nothing is closed, nothing is started.
		New-FakeProcess 'OUTLOOK' 'C:\Users\Public\OUTLOOK.EXE'
		$run = Invoke-TestScript $actionScript
		Assert-Equal "$($run.ExitCode)|$($script:calls.Count)" '1|0' 'Auto-complete: untrusted program path, nothing closed and no start'
		$global:FakeProcesses.Clear()

		# Outlook that cannot be closed: error, no start.
		New-FakeProcess 'OUTLOOK' $out64
		$global:StopIgnored = $true
		$run = Invoke-TestScript $actionScript
		$global:StopIgnored = $false
		Assert-Equal "$($run.ExitCode)|$(@($script:calls | Where-Object { $_ -like 'Start-Process*' }).Count)" '1|0' 'Auto-complete: Outlook that does not close, no start'
		$global:FakeProcesses.Clear()

		# Restart actions (SelfX_Excel_Reboot, SelfX_Word_Reboot, SelfX_Outlook_Reboot, SelfX_Outlook_TeamsAddIn): closed and started again through
		# Stop-SelfXOfficeApp; the program path must pass the check (below Program Files, no link).
		$word64 = Join-Path $pf64 'Microsoft Office\root\Office16\WINWORD.EXE'
		$excel86 = Join-Path $pf86 'Microsoft Office\root\Office16\EXCEL.EXE'
		foreach ($file in $word64, $excel86) { New-SandboxFile $file }

		New-FakeProcess 'EXCEL' $excel86
		$run = Invoke-TestScript 'SelfX_Excel_Reboot.ps1'
		Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" "0|Stop-Process EXCEL;Start-Process $excel86" 'Excel: closed and started again (32-bit path accepted)'
		$run = Invoke-TestScript 'SelfX_Excel_Reboot.ps1'
		Assert-Equal "$($run.ExitCode)|$($script:calls.Count)" '3|0' 'Excel: not running and no program registered = not installed, exit 3'
		$global:FakeRegValues['HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\App Paths\EXCEL.EXE'] = [pscustomobject]@{ '(default)' = $excel86 }
		$run = Invoke-TestScript 'SelfX_Excel_Reboot.ps1'
		Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" "0|Start-Process $excel86" 'Excel: installed (App Paths) but not running, started once with the checked path (B42 review)'
		$global:FakeRegValues.Clear()
		$global:FakeProcesses.Clear()

		New-FakeProcess 'WINWORD' $word64
		New-FakeProcess '1Password' 'C:\Apps\1Password.exe'
		New-FakeProcess 'wordpad' 'C:\Windows\wordpad.exe'
		$run = Invoke-TestScript 'SelfX_Word_Reboot.ps1'
		Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" "0|Stop-Process WINWORD;Start-Process $word64" 'Word: only WINWORD is closed and started again'
		Assert-Equal @($global:FakeProcesses | Where-Object { $_.ProcessName -in '1Password', 'wordpad' }).Count 2 'Word: 1Password and WordPad keep running'
		$global:FakeProcesses.Clear()

		New-FakeProcess 'OUTLOOK' $out64
		New-FakeProcess 'olk' 'C:\Program Files\WindowsApps\Microsoft.OutlookForWindows_1_x64__8wekyb3d8bbwe\olk.exe'
		$run = Invoke-TestScript 'SelfX_Outlook_Reboot.ps1'
		Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" "0|Stop-Process OUTLOOK;Start-Process $out64" 'Outlook: only classic Outlook is closed and started again'
		Assert-Equal @($global:FakeProcesses | Where-Object ProcessName -eq 'olk').Count 1 'Outlook: new Outlook keeps running'
		$run = Invoke-TestScript 'SelfX_Outlook_Reboot.ps1'
		Assert-Equal "$($run.ExitCode)|$($script:calls.Count)" '3|0' 'Outlook: only the new Outlook runs and classic Outlook is not registered = not installed, exit 3'
		# B42 review: classic Outlook installed but only the new Outlook runs: classic Outlook is started (the user said Yes), the new Outlook is not touched.
		$global:FakeRegValues['HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\OUTLOOK.EXE'] = [pscustomobject]@{ '(default)' = $out64 }
		$run = Invoke-TestScript 'SelfX_Outlook_Reboot.ps1'
		Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" "0|Start-Process $out64" 'Outlook: classic installed, only the new Outlook runs: classic Outlook started, nothing stopped'
		Assert-Equal @($global:FakeProcesses | Where-Object ProcessName -eq 'olk').Count 1 'Outlook: new Outlook keeps running when classic Outlook is started'
		Assert-Equal ((Get-SandboxLog 'SelfX_Outlook_Reboot') -match 'new Outlook') $true 'Outlook: the log names that only the new Outlook was running'
		$global:FakeProcesses.Clear()
		$run = Invoke-TestScript 'SelfX_Outlook_Reboot.ps1'
		Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" "0|Start-Process $out64" 'Outlook: installed (App Paths) but not running, started once with the checked path'
		$global:FakeRegValues.Clear()

		# Process path without a usable value: the path comes from App Paths (any bitness).
		New-FakeProcess 'WINWORD' ''
		$global:FakeRegValues['HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\WINWORD.EXE'] = [pscustomobject]@{ '(default)' = $word64 }
		$run = Invoke-TestScript 'SelfX_Word_Reboot.ps1'
		Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" "0|Stop-Process WINWORD;Start-Process $word64" 'Word: path from App Paths when the process has none'
		$global:FakeProcesses.Clear()
		$run = Invoke-TestScript 'SelfX_Word_Reboot.ps1'
		Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" "0|Start-Process $word64" 'Word: installed (App Paths) but not running, started once with the checked path (B42 review)'
		Assert-Equal ((Get-SandboxLog 'SelfX_Word_Reboot') -match 'not running; started') $true 'Word: the log says that Word was not running and was started'
		$global:FakeRegValues.Clear()
		$run = Invoke-TestScript 'SelfX_Word_Reboot.ps1'
		Assert-Equal "$($run.ExitCode)|$($script:calls.Count)" '3|0' 'Word: not running and no program registered = not installed, exit 3'
		Assert-Equal ((Get-SandboxLog 'SelfX_Word_Reboot') -match 'not installed') $true 'Word: not installed is logged'

		# Program path unknown or untrusted (outside Program Files, no registration): nothing is closed and nothing is started.
		foreach ($case in @(@('Outlook_Reboot', 'OUTLOOK', ''), @('Outlook_Reboot', 'OUTLOOK', 'C:\Users\Public\OUTLOOK.EXE'), @('Word_Reboot', 'WINWORD', 'C:\Office\WINWORD.EXE'), @('Excel_Reboot', 'EXCEL', 'C:\Office\EXCEL.EXE'))) {
			New-FakeProcess $case[1] $case[2]
			$run = Invoke-TestScript "SelfX_$($case[0]).ps1"
			Assert-Equal "$($run.ExitCode)|$($script:calls.Count)" '1|0' "$($case[0]): untrusted or unknown program path '$($case[2])', nothing closed and no start"
			$global:FakeProcesses.Clear()
		}

		# An app that does not close: error, no start.
		New-FakeProcess 'EXCEL' $excel86
		$global:StopIgnored = $true
		$run = Invoke-TestScript 'SelfX_Excel_Reboot.ps1'
		$global:StopIgnored = $false
		Assert-Equal "$($run.ExitCode)|$(@($script:calls | Where-Object { $_ -like 'Start-Process*' }).Count)" '1|0' 'Excel: app that does not close, no start'
		Assert-Equal ((Get-SandboxLog 'SelfX_Excel_Reboot') -match 'Error.*Excel is still running after 15 seconds') $true 'Excel: failure logged'
		$global:FakeProcesses.Clear()

		# Second Excel instance (SelfX_Excel_NewInstance.ps1): only the fixed switch /x is passed; nothing is closed or ended.
		$global:FakeRegValues['HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\App Paths\EXCEL.EXE'] = [pscustomobject]@{ '(default)' = $excel86 }
		$run = Invoke-TestScript 'SelfX_Excel_NewInstance.ps1'
		Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" "0|Start-Process $excel86 /x" 'Excel new instance: not running, started with /x (32-bit path from App Paths)'
		New-FakeProcess 'EXCEL' $excel86
		$run = Invoke-TestScript 'SelfX_Excel_NewInstance.ps1'
		Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')|$(@($global:FakeProcesses | Where-Object ProcessName -eq 'EXCEL').Count)" "0|Start-Process $excel86 /x|1" 'Excel new instance: running Excel is not closed, a second instance is started'
		Assert-Equal ((Get-SandboxLog 'SelfX_Excel_NewInstance') -match 'New Excel instance started') $true 'Excel new instance: logged'
		$global:FakeProcesses.Clear()

		# Excel missing: no process, no registration = exit 3, nothing started.
		$global:FakeRegValues.Clear(); $global:FakeProcesses.Clear()
		$run = Invoke-TestScript 'SelfX_Excel_NewInstance.ps1'
		Assert-Equal "$($run.ExitCode)|$($script:calls.Count)" '3|0' 'Excel new instance: Excel not installed = exit 3, nothing started'

		# Process path outside Program Files and no registration: nothing is started, error.
		New-FakeProcess 'EXCEL' 'C:\Office\EXCEL.EXE'
		$global:FakeRegValues.Clear()
		$savedPf = @{ PF = $env:ProgramFiles; PF6432 = $env:ProgramW6432; PF86 = ${env:ProgramFiles(x86)} }
		$env:ProgramFiles = Join-Path $sandbox 'NoPf'; $env:ProgramW6432 = $env:ProgramFiles; ${env:ProgramFiles(x86)} = $env:ProgramFiles
		$run = Invoke-TestScript 'SelfX_Excel_NewInstance.ps1'
		$env:ProgramFiles = $savedPf.PF; $env:ProgramW6432 = $savedPf.PF6432; ${env:ProgramFiles(x86)} = $savedPf.PF86
		Assert-Equal "$($run.ExitCode)|$($script:calls.Count)" '1|0' 'Excel new instance: no valid program path, nothing started'
		Assert-Equal ((Get-SandboxLog 'SelfX_Excel_NewInstance') -match 'Error.*running Excel is not below Program Files') $true 'Excel new instance: failure logged'
		$global:FakeProcesses.Clear()

		# Citrix Workspace restart (SelfX_Citrix_RestartWorkspace.ps1): only the Workspace app processes of the own session are closed,
		# open sessions (wfica32) are not; the program path must pass the check (below Program Files, no link).
		$citrixScript = 'SelfX_Citrix_RestartWorkspace.ps1'
		$selfService = Join-Path $pf86 'Citrix\ICA Client\SelfServicePlugin\SelfService.exe'
		$run = Invoke-TestScript $citrixScript
		Assert-Equal "$($run.ExitCode)|$($script:calls.Count)" '3|0' 'Citrix: not installed and not running, nothing to do (exit 3 = not needed)'
		New-SandboxFile $selfService
		$run = Invoke-TestScript $citrixScript
		Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" "0|Start-Process $selfService" 'Citrix: installed but not running, only started'
		New-FakeProcess 'SelfService' $selfService
		New-FakeProcess 'AuthManSvr' (Join-Path $pf86 'Citrix\ICA Client\Authentication\AuthManSvr.exe')
		New-FakeProcess 'wfica32' (Join-Path $pf86 'Citrix\ICA Client\wfica32.exe')
		New-FakeProcess 'chrome' 'C:\Program Files\Google\Chrome\Application\chrome.exe'
		$run = Invoke-TestScript $citrixScript
		Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" "0|Stop-Process SelfService;Stop-Process AuthManSvr;Start-Process $selfService" 'Citrix: Workspace processes closed and the app started again'
		Assert-Equal @($global:FakeProcesses | Where-Object { $_.ProcessName -in 'wfica32', 'chrome' }).Count 2 'Citrix: open session (wfica32) and other programs keep running'
		$global:FakeProcesses.Clear()

		# A Workspace process that does not close: error, no start.
		New-FakeProcess 'SelfService' $selfService
		$global:StopIgnored = $true
		$run = Invoke-TestScript $citrixScript
		$global:StopIgnored = $false
		Assert-Equal "$($run.ExitCode)|$(@($script:calls | Where-Object { $_ -like 'Start-Process*' }).Count)" '1|0' 'Citrix: app that does not close, no start'
		$global:FakeProcesses.Clear()

		# Untrusted program path and no installation below Program Files: nothing is closed, nothing is started.
		Remove-Item -LiteralPath $selfService -Force
		New-FakeProcess 'SelfService' 'C:\Users\Public\SelfService.exe'
		$run = Invoke-TestScript $citrixScript
		Assert-Equal "$($run.ExitCode)|$($script:calls.Count)|$($global:FakeProcesses.Count)" '1|0|1' 'Citrix: untrusted program path, nothing closed or started'
		$global:FakeProcesses.Clear()

		# Teams meeting add-in: registry values are set, Outlook is restarted only if it runs.
		New-FakeProcess 'OUTLOOK' $out64
		$run = Invoke-TestScript 'SelfX_Outlook_TeamsAddIn.ps1'
		Assert-Equal $run.ExitCode 0 'Outlook add-in: exit code'
		Assert-Equal (@($script:calls | Where-Object { $_ -like 'Set-ItemProperty HKCU:*TeamsAddin.FastConnect LoadBehavior=3' }).Count) 1 'Outlook add-in: LoadBehavior 3'
		Assert-Equal (@($script:calls | Where-Object { $_ -like 'Set-ItemProperty HKCU:*DoNotDisableAddinList TeamsAddin.FastConnect=1' }).Count) 1 'Outlook add-in: not disabled again'
		Assert-Equal "$($script:calls[-2])|$($script:calls[-1])" "Stop-Process OUTLOOK|Start-Process $out64" 'Outlook add-in: Outlook restarted'
		$global:FakeProcesses.Clear()
		# B42: without classic Outlook (not running, nothing registered) nothing is written to the registry and nothing is closed or started.
		$run = Invoke-TestScript 'SelfX_Outlook_TeamsAddIn.ps1'
		Assert-Equal "$($run.ExitCode)|$($script:calls.Count)" '3|0' 'Outlook add-in: classic Outlook not installed = exit 3, no registry value or key written, nothing closed or started'
		Assert-Equal ((Get-SandboxLog 'SelfX_Outlook_TeamsAddIn') -match 'not installed') $true 'Outlook add-in: not installed is logged'
		$global:FakeRegValues['HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\OUTLOOK.EXE'] = [pscustomobject]@{ '(default)' = $out64 }
		$run = Invoke-TestScript 'SelfX_Outlook_TeamsAddIn.ps1'
		Assert-Equal "$($run.ExitCode)|$(@($script:calls | Where-Object { $_ -like 'Set-ItemProperty*' }).Count)|$(@($script:calls | Where-Object { $_ -like 'Stop-Process*' -or $_ -like 'Start-Process*' }).Count)" '0|2|1' 'Outlook add-in: Outlook installed but not running, two values set, Outlook started once (B42 review)'
		Assert-Equal "$($script:calls[-1])" "Start-Process $out64" 'Outlook add-in: Outlook is started with the checked path and no argument'
		$global:FakeRegValues.Clear()
	} finally {
		$env:ProgramFiles = $savedProgramFiles.PF; $env:ProgramW6432 = $savedProgramFiles.PF6432; ${env:ProgramFiles(x86)} = $savedProgramFiles.PF86
		Remove-Item -LiteralPath Function:\Get-ItemProperty, Function:\Get-ChildItem -ErrorAction SilentlyContinue
	}

	# Office license reset (SelfX_Office_ResetLicence.ps1): only the contents of the token folders are removed, whatever the Office
	# version; Office apps of the own session are closed, Teams is not; links are never followed.
	$licenceScript = 'SelfX_Office_ResetLicence.ps1'
	$officeBase = Join-Path $env:LOCALAPPDATA 'Microsoft\Office'
	$outsideFolder = Join-Path $sandbox 'OutsideLicence'
	New-SandboxFile (Join-Path $outsideFolder 'keep.txt')
	foreach ($file in 'Licenses\token1.json', 'Licenses\Sub\token2.json', '16.0\Licensing\a.tok', '15.0\Licensing\b.tok', '16.0\Wef\keep.dat', 'Settings.dat') { New-SandboxFile (Join-Path $officeBase $file) }
	New-FakeProcess 'WINWORD' 'C:\Program Files\Microsoft Office\root\Office16\WINWORD.EXE'
	New-FakeProcess 'EXCEL' 'C:\Program Files (x86)\Microsoft Office\root\Office16\EXCEL.EXE'
	New-FakeProcess 'ms-teams' 'C:\Program Files\WindowsApps\MSTeams_1_x64__8wekyb3d8bbwe\ms-teams.exe'
	$run = Invoke-TestScript $licenceScript
	Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" '0|Stop-Process WINWORD;Stop-Process EXCEL' 'Licence reset: Office apps closed, Teams is left running'
	Assert-Equal @($global:FakeProcesses | Where-Object ProcessName -eq 'ms-teams').Count 1 'Licence reset: Teams keeps running'
	$left = @(foreach ($folder in 'Licenses', '16.0\Licensing', '15.0\Licensing') { Get-ChildItem -LiteralPath (Join-Path $officeBase $folder) -Force })
	Assert-Equal $left.Count 0 'Licence reset: contents of Licenses and of every Licensing folder removed'
	Assert-Equal "$(Test-Path (Join-Path $officeBase 'Licenses'))/$(Test-Path (Join-Path $officeBase '16.0\Licensing'))" 'True/True' 'Licence reset: the folders themselves stay'
	Assert-Equal "$(Test-Path (Join-Path $officeBase '16.0\Wef\keep.dat'))/$(Test-Path (Join-Path $officeBase 'Settings.dat'))" 'True/True' 'Licence reset: nothing outside the token folders is removed'
	Assert-Equal ((Get-SandboxLog 'SelfX_Office_ResetLicence') -match 'Finished: 4 item\(s\) removed, 0 item\(s\) not removed') $true 'Licence reset: logged'
	$global:FakeProcesses.Clear()

	# No token folder at all: nothing to remove, exit 3 (not needed); a running Office app is NOT closed for nothing.
	Remove-Item -LiteralPath $officeBase -Recurse -Force
	$run = Invoke-TestScript $licenceScript
	Assert-Equal "$($run.ExitCode)|$($script:calls.Count)" '3|0' 'Licence reset: no token folder = exit 3 and nothing done'
	New-FakeProcess 'WINWORD' 'C:\Program Files\Microsoft Office\root\Office16\WINWORD.EXE'
	$run = Invoke-TestScript $licenceScript
	Assert-Equal "$($run.ExitCode)|$($script:calls.Count)|$(@($global:FakeProcesses | Where-Object ProcessName -eq 'WINWORD').Count)" '3|0|1' 'Licence reset: no token folder, a running Word is not closed'
	Assert-Equal ((Get-SandboxLog 'SelfX_Office_ResetLicence') -match 'No license token folder') $true 'Licence reset: missing folders are logged'
	$global:FakeProcesses.Clear()

	# A link inside a token folder is not followed and not deleted; the rest is removed; exit 1.
	New-SandboxFile (Join-Path $officeBase 'Licenses\token.json')
	New-SandboxFile (Join-Path $officeBase 'Licenses\Real\x.json')
	$linkType = if ($PSVersionTable.PSEdition -eq 'Desktop' -or $IsWindows) { 'Junction' } else { 'SymbolicLink' }
	Microsoft.PowerShell.Management\New-Item -ItemType $linkType -Path (Join-Path $officeBase 'Licenses\Link') -Value $outsideFolder | Out-Null
	$run = Invoke-TestScript $licenceScript
	Assert-Equal "$($run.ExitCode)|$(Test-Path (Join-Path $outsideFolder 'keep.txt'))|$(Test-Path (Join-Path $officeBase 'Licenses\Link'))|$(Test-Path (Join-Path $officeBase 'Licenses\token.json'))" '1|True|True|False' 'Licence reset: a link is not followed or removed, the other items are removed'
	Assert-Equal ((Get-SandboxLog 'SelfX_Office_ResetLicence') -match 'Skipped .*Licenses\\Link') $true 'Licence reset: the skipped link is logged'
	[IO.Directory]::Delete((Join-Path $officeBase 'Licenses\Link'))

	# A Licensing folder that is a link (below a version folder): the folder is skipped, nothing outside is touched.
	Remove-Item -LiteralPath $officeBase -Recurse -Force
	[void][IO.Directory]::CreateDirectory((Join-Path $officeBase '16.0'))
	Microsoft.PowerShell.Management\New-Item -ItemType $linkType -Path (Join-Path $officeBase '16.0\Licensing') -Value $outsideFolder | Out-Null
	$run = Invoke-TestScript $licenceScript
	Assert-Equal "$($run.ExitCode)|$(Test-Path (Join-Path $outsideFolder 'keep.txt'))" '1|True' 'Licence reset: a Licensing folder that is a link is skipped, nothing outside is removed'
	[IO.Directory]::Delete((Join-Path $officeBase '16.0\Licensing'))
	Remove-Item -LiteralPath $officeBase -Recurse -Force

	# An Office app that does not close: nothing is deleted.
	New-SandboxFile (Join-Path $officeBase 'Licenses\token.json')
	New-FakeProcess 'WINWORD' 'C:\Program Files\Microsoft Office\root\Office16\WINWORD.EXE'
	$global:StopIgnored = $true
	$run = Invoke-TestScript $licenceScript
	$global:StopIgnored = $false
	Assert-Equal "$($run.ExitCode)|$(Test-Path (Join-Path $officeBase 'Licenses\token.json'))" '1|True' 'Licence reset: an app that does not close, nothing is removed'
	$global:FakeProcesses.Clear()
	Remove-Item -LiteralPath $officeBase -Recurse -Force

	New-FakeProcess 'ms-teams' 'C:\Program Files\WindowsApps\MSTeams_1_x64__8wekyb3d8bbwe\ms-teams.exe'
	New-FakeProcess 'ms-teams' 'C:\Program Files\WindowsApps\MSTeams_1_x64__8wekyb3d8bbwe\ms-teams.exe'
	New-FakeProcess 'TeamViewer' 'C:\Apps\TeamViewer.exe'
	$run = Invoke-TestScript 'SelfX_Teams_Reboot.ps1'
	Assert-Equal $run.ExitCode 0 'Teams restart: exit code'
	Assert-Equal @($script:calls | Where-Object { $_ -like 'Stop-Process*' }).Count 2 'Teams restart: both Teams processes closed'
	Assert-Equal ($script:calls[-1] -like '*explorer.exe shell:AppsFolder\MSTeams_8wekyb3d8bbwe!MSTeams') $true 'Teams restart: new Teams started through its app ID'
	Assert-Equal @($global:FakeProcesses | Where-Object ProcessName -eq 'TeamViewer').Count 1 'Teams restart: TeamViewer keeps running'

	# B42: Teams missing (no process, no data folder of the classic or the new Teams) = exit 3, nothing closed, nothing removed or started.
	$global:FakeProcesses.Clear()
	foreach ($teamsRoot in (Join-Path $env:APPDATA 'Microsoft\Teams'), (Join-Path $env:LOCALAPPDATA 'Packages'), (Join-Path $env:LOCALAPPDATA 'Microsoft\Teams')) { if (Test-Path -LiteralPath $teamsRoot) { Remove-Item -LiteralPath $teamsRoot -Recurse -Force } }
	New-FakeProcess 'TeamViewer' 'C:\Apps\TeamViewer.exe'
	$run = Invoke-TestScript 'SelfX_Teams_ResetCache.ps1'
	Assert-Equal "$($run.ExitCode)|$($script:calls.Count)" '3|0' "Teams cache: Teams not installed = exit 3, nothing closed, removed or started ($($run.Error))"
	Assert-Equal ((Get-SandboxLog 'SelfX_Teams_ResetCache') -match 'not installed') $true 'Teams cache: not installed is logged'
	# Teams runs but has no data folder yet: it counts as installed.
	New-FakeProcess 'ms-teams' 'C:\Program Files\WindowsApps\MSTeams_1_x64__8wekyb3d8bbwe\ms-teams.exe'
	$run = Invoke-TestScript 'SelfX_Teams_ResetCache.ps1'
	Assert-Equal "$($run.ExitCode)|$($script:calls[0])|$($script:calls[-1] -like '*shell:AppsFolder\MSTeams_8wekyb3d8bbwe!MSTeams')" '0|Stop-Process ms-teams|True' 'Teams cache: Teams running (no data folder yet) counts as installed'
	$global:FakeProcesses.Clear()
	$newTeamsCache = Join-Path $env:LOCALAPPDATA 'Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams'
	New-SandboxFile (Join-Path $newTeamsCache 'EBWebView\a'); New-SandboxFile (Join-Path $newTeamsCache 'settings.json')
	New-SandboxFile (Join-Path $env:APPDATA 'Microsoft\Teams\IndexedDB\x'); New-SandboxFile (Join-Path $env:APPDATA 'Microsoft\Teams\desktop-config.json')
	$run = Invoke-TestScript 'SelfX_Teams_ResetCache.ps1'
	Assert-Equal $run.ExitCode 0 'Teams cache: exit code'
	Assert-Equal "$(@(Get-ChildItem -LiteralPath $newTeamsCache -Force).Count)/$(Test-Path (Join-Path $env:APPDATA 'Microsoft\Teams\IndexedDB'))/$(Test-Path (Join-Path $env:APPDATA 'Microsoft\Teams\desktop-config.json'))" '0/False/True' 'Teams cache: caches removed, configuration kept'
	Assert-Equal ($script:calls[-1] -like '*shell:AppsFolder\MSTeams_8wekyb3d8bbwe!MSTeams') $true 'Teams cache: new Teams started again'
	$global:FakeProcesses.Clear()
	# F23: any account can start a program named Teams in the session. Both Teams actions close it, but never open or start a program outside
	# the program places of the classic Teams (Get-SelfXClassicTeamsPath, Test-OfficeHelper.ps1); the new Teams is started through its app ID.
	$plantedTeams = Join-Path $sandbox 'Planted\Teams.exe'
	function global:Get-Item {
		[CmdletBinding()] param([Parameter(Position = 0)][string[]]$Path, [string[]]$LiteralPath, [switch]$Force)
		if ("$LiteralPath$Path" -like '*\Planted\*') { $global:SelfXTestCalls.Add("Get-Item $LiteralPath$Path"); return $null }
		Microsoft.PowerShell.Management\Get-Item @PSBoundParameters
	}
	try {
		foreach ($teamsScript in 'SelfX_Teams_Reboot.ps1', 'SelfX_Teams_ResetCache.ps1') {
			New-FakeProcess 'Teams' $plantedTeams
			$run = Invoke-TestScript $teamsScript
			Assert-Equal "$($run.ExitCode)|$($script:calls[0])|$(@($script:calls | Where-Object { $_ -like '*Planted*' }).Count)" '0|Stop-Process Teams|0' "$teamsScript : a program named Teams outside the program places of the classic Teams is closed, never opened or started ($($run.Error))"
			Assert-Equal ($script:calls[-1] -like '*explorer.exe shell:AppsFolder\MSTeams_8wekyb3d8bbwe!MSTeams') $true "$teamsScript : the new Teams is started through its app ID instead"
			Assert-Equal ((Get-SandboxLog ([IO.Path]::GetFileNameWithoutExtension($teamsScript))) -match 'closed but not started again') $true "$teamsScript : the refused program is logged"
			$global:FakeProcesses.Clear()
		}
	} finally { Microsoft.PowerShell.Management\Remove-Item Function:\Get-Item }

	$oneDrive = Join-Path $env:LOCALAPPDATA 'Microsoft\OneDrive\OneDrive.exe'
	# B42: OneDrive missing (not running, no OneDrive.exe in the profile or below Program Files) = exit 3 for all three scripts, nothing started.
	foreach ($oneDriveScript in 'SelfX_OneDrive_Reboot.ps1', 'SelfX_OneDrive_Reset.ps1', 'SelfX_OneDrive_Run.ps1') {
		$run = Invoke-TestScriptNoProgramFiles $oneDriveScript
		Assert-Equal "$($run.ExitCode)|$($script:calls.Count)" '3|0' "$oneDriveScript : OneDrive not installed = exit 3, nothing started ($($run.Error))"
		$logName = [IO.Path]::GetFileNameWithoutExtension($oneDriveScript)
		Assert-Equal ((Get-SandboxLog $logName) -match 'not installed') $true "$oneDriveScript : not installed is logged"
		Assert-Equal ((Get-SandboxLog $logName) -match 'Error.*not found') $false "$oneDriveScript : a missing OneDrive is no error line"
	}
	New-SandboxFile $oneDrive
	New-FakeProcess 'OneDrive' $oneDrive
	$run = Invoke-TestScript 'SelfX_OneDrive_Reboot.ps1'
	Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" "0|Stop-Process OneDrive;Start-Process $oneDrive /background" 'OneDrive restart: closed and started in the background'
	New-FakeProcess 'OneDrive' $oneDrive
	$run = Invoke-TestScript 'SelfX_OneDrive_Reset.ps1'
	Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" "0|Stop-Process OneDrive;Start-Process $oneDrive /reset;Start-Process $oneDrive /background" 'OneDrive reset: reset and background start'
	$run = Invoke-TestScript 'SelfX_OneDrive_Run.ps1'
	Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" "0|Start-Process $oneDrive" 'OneDrive start: started from LOCALAPPDATA'
	New-FakeProcess 'OneDrive' $oneDrive
	$run = Invoke-TestScript 'SelfX_OneDrive_Run.ps1'
	Assert-Equal "$($run.ExitCode)|$($script:calls.Count)" '0|0' 'OneDrive start: no second start when running'
	$global:FakeProcesses.Clear()

	$run = Invoke-TestScript 'SelfX_Poste_WSReset.ps1'
	Assert-Equal "$($run.ExitCode)|$($script:calls[0])" "0|Start-Process $(Join-Path $env:SystemRoot 'System32\wsreset.exe')" 'Store reset: wsreset started'

	#------------------------------------------------------------------------------------------------
	# System actions and repairs (through the service as SYSTEM)
	#------------------------------------------------------------------------------------------------
	$global:SignatureVersion = '1.441.85.0'
	$global:UpdateFails = $false
	$run = Invoke-TestScript 'SelfX_Defender_UpdateSignature.ps1'
	Assert-Equal ($run.ExitCode -eq 0 -and "$($run.Output[0])" -like 'Defender signatures: 1.441.85.0 -> 1.441.99.0 (last update *)') $true 'Defender: signatures updated'
	$global:UpdateFails = $true
	Assert-Equal (Invoke-TestScript 'SelfX_Defender_UpdateSignature.ps1').ExitCode 1 'Defender: failure is exit 1'
	$global:UpdateFails = $false
	$global:UpdateReturn = 3
	$run = Invoke-TestScript 'SelfX_Defender_UpdateSignature.ps1'
	Assert-Equal ($run.ExitCode -eq 1 -and "$($run.Output[0])" -like '*Defender signature update returned 3*') $true 'Defender: a return value other than 0 is an error (exit 1)'
	$global:UpdateReturn = $null
	$global:SignatureVersion = '1.441.85.0'
	$run = Invoke-TestScript 'SelfX_Defender_UpdateSignature.ps1'
	Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" '0|Defender-Update' 'Defender: the update runs through CIM (MSFT_MpSignature.Update) only'

	# Defender quick scan: CIM only (ScanType 1), result from the detections, exit codes 0 / 1 / 2, no file paths.
	$global:DefenderActive = $null; $global:ScanFails = $false; $global:ScanReturn = $null; $global:FakeDetections = @()
	$run = Invoke-TestScript 'SelfX_Defender_QuickScan.ps1'
	Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" '0|Defender-Scan type=1' 'Quick scan: no threats = exit 0, quick scan type 1 through CIM only'
	$global:FakeDetections = @([pscustomobject]@{ ThreatID = 2147519003; InitialDetectionTime = (Get-Date).AddSeconds(5); Resources = 'file:_C:\\Users\\secret\\eicar.com' })
	$run = Invoke-TestScript 'SelfX_Defender_QuickScan.ps1'
	Assert-Equal ($run.ExitCode -eq 2 -and "$($run.Output -join ' ')" -like '*1 threat(s)*') $true 'Quick scan: detection = exit 2 with the number of threats'
	Assert-Equal ("$($run.Output -join ' ')" -notmatch 'EICAR|Virus|secret|Users') $true 'Quick scan: no threat name and no file path in the output'
	# R2-F: two detections of different threats (they may lie in the profiles of other users). The output gives the number and no name; the script
	# log (it reaches the report of the user who started the scan) gives the number and no name.
	$global:FakeDetections = @(
		[pscustomobject]@{ ThreatID = 2147519003; InitialDetectionTime = (Get-Date).AddSeconds(5); Resources = 'file:_C:\\Users\\secret\\eicar.com' },
		[pscustomobject]@{ ThreatID = 2147519004; InitialDetectionTime = (Get-Date).AddSeconds(6); Resources = 'file:_C:\\Users\\other\\dropper.exe' })
	$run = Invoke-TestScript 'SelfX_Defender_QuickScan.ps1'
	$scanLog = Get-SandboxLog 'SelfX_Defender_QuickScan'
	Assert-Equal ($run.ExitCode -eq 2 -and "$($run.Output -join ' ')" -like '*2 threat(s)*') $true "Quick scan: two detections = exit 2, the output gives the number 2 ($($run.Output -join ' '))"
	Assert-Equal ("$($run.Output -join ' ')" -notmatch 'EICAR|Virus|Trojan|Secret|secret|other|Users') $true "Quick scan: two detections, no threat name and no path in the output ($($run.Output -join ' '))"
	Assert-Equal ($scanLog -notmatch 'EICAR|Virus|Trojan|SecretOtherUser|secret|dropper|Users\\') $true 'Quick scan: two detections, no threat name and no path in the script log'
	Assert-Equal ($scanLog -match 'detected 2 threat\(s\) during the quick scan\.') $true 'Quick scan: the script log gives the number'
	Assert-Equal ($scanLog -notmatch 'everity') $true 'Quick scan: the script log gives no severity'
	$global:FakeDetections = @([pscustomobject]@{ ThreatID = 2147519003; InitialDetectionTime = (Get-Date).AddDays(-3) })
	Assert-Equal (Invoke-TestScript 'SelfX_Defender_QuickScan.ps1').ExitCode 0 'Quick scan: old detections are ignored'
	$global:FakeDetections = @()
	$global:ScanFails = $true
	Assert-Equal (Invoke-TestScript 'SelfX_Defender_QuickScan.ps1').ExitCode 1 'Quick scan: scan error = exit 1'
	# R2-F: the text of an exception can hold a path (of another user): neither the output nor the script log carries it, only the type.
	$global:ScanFailText = 'Access denied: C:\Users\otheruser\AppData\dropper.exe'
	$run = Invoke-TestScript 'SelfX_Defender_QuickScan.ps1'
	$global:ScanFailText = $null
	$scanLog = Get-SandboxLog 'SelfX_Defender_QuickScan'
	Assert-Equal $run.ExitCode 1 'Quick scan: an exception with a path in its text = exit 1'
	Assert-Equal ("$($run.Output -join ' ')" -notmatch 'otheruser|dropper|Users|Access denied') $true "Quick scan: the text of the exception is not in the output ($($run.Output -join ' '))"
	Assert-Equal ($scanLog -notmatch 'otheruser|dropper|Access denied') $true 'Quick scan: the text of the exception is not in the script log'
	$global:ScanFails = $false; $global:ScanReturn = 5
	Assert-Equal (Invoke-TestScript 'SelfX_Defender_QuickScan.ps1').ExitCode 1 'Quick scan: return value other than 0 = exit 1'
	$global:ScanReturn = $null; $global:DefenderActive = $false
	$run = Invoke-TestScript 'SelfX_Defender_QuickScan.ps1'
	Assert-Equal ($run.ExitCode -eq 1 -and "$($script:calls -join ';')" -eq '') $true 'Quick scan: Defender not active = exit 1, no scan started'
	$global:DefenderActive = $null

	# Group policy update (User context): only domain / hybrid devices, fixed arguments, empty input, time limit, exit codes 0 / 1 / 3.
	# The mode comes from the product type of Windows (SelfXEnvironment.ps1, read from the registry). The script loads that file itself, so the
	# test mocks the registry read below it (the CI runs on Windows Server, a developer PC on Windows 11). Client = "/force";
	# TerminalServer (every other or unreadable product type) = "/target:user /force", never the computer part.
	$global:TestProductType = 'WinNT'; $global:TestProductTypeFails = $false
	function global:Get-ItemProperty {
		param($LiteralPath, $Path, $Name, $ErrorAction)
		if ("$LiteralPath" -like '*Control\ProductOptions') {
			if ($global:TestProductTypeFails) { throw 'Mock registry denied' }
			return [pscustomobject]@{ ProductType = $global:TestProductType }
		}
		Microsoft.PowerShell.Management\Get-ItemProperty @PSBoundParameters
	}
	$gpupdateExe = Join-Path $env:SystemRoot 'System32\gpupdate.exe'
	try {
		$global:PartOfDomain = $null; $global:ProcExit = $null; $global:ProcHang = $false
		$run = Invoke-TestScript 'SelfX_Device_GpUpdate.ps1'
		Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" "0|Start-Process $gpupdateExe /force;  stdin-empty=True" 'GPUpdate: Windows 11 (Client): fixed program, only /force, empty input'
		Assert-Equal (($script:calls -join ' ') -match '(?i)/boot|/logoff|echo|/target') $false 'GPUpdate: Windows 11: never /boot, /logoff, echo or /target'
		foreach ($case in @(@('ServerNT', 'Windows Server'), @('LanmanNT', 'a domain controller'), @('', 'an unreadable product type'), @('SomethingNew', 'an unknown product type'))) {
			$global:TestProductType = $case[0]
			$run = Invoke-TestScript 'SelfX_Device_GpUpdate.ps1'
			Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" "0|Start-Process $gpupdateExe /target:user /force;  stdin-empty=True" "GPUpdate: $($case[1]): only the user policies (/target:user /force), no computer part"
			Assert-Equal (($script:calls -join ' ') -match '(?i)/boot|/logoff|echo') $false "GPUpdate: $($case[1]): never /boot, /logoff or echo"
			Assert-Equal "$($run.Output -join ' ')" 'Your group policy settings were updated.' "GPUpdate: $($case[1]): the message names only the user settings"
		}
		$global:TestProductType = 'WinNT'; $global:TestProductTypeFails = $true
		$run = Invoke-TestScript 'SelfX_Device_GpUpdate.ps1'
		Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" "0|Start-Process $gpupdateExe /target:user /force;  stdin-empty=True" 'GPUpdate: the registry cannot be read: user policies only (fail closed)'
		$global:TestProductTypeFails = $false
		# Without SelfXEnvironment.ps1 next to the scripts the mode is unknown: user policies only. A copy of the script in a sandbox folder
		# whose parent has no SelfXEnvironment.ps1 proves it; nothing of the delivered files changes.
		$noEnvRoot = Join-Path $sandbox 'NoEnv'
		$noEnvScripts = Join-Path $noEnvRoot 'Scripts_to_run'
		[void][IO.Directory]::CreateDirectory($noEnvScripts)
		[IO.File]::Copy((Join-Path $scripts 'SelfX_Device_GpUpdate.ps1'), (Join-Path $noEnvScripts 'SelfX_Device_GpUpdate.ps1'), $true)
		$script:calls.Clear(); $global:LASTEXITCODE = $null
		& (Join-Path $noEnvScripts 'SelfX_Device_GpUpdate.ps1') 2>&1 | Out-Null
		Assert-Equal "$global:LASTEXITCODE|$($script:calls -join ';')" "0|Start-Process $gpupdateExe /target:user /force;  stdin-empty=True" 'GPUpdate: SelfXEnvironment.ps1 missing: user policies only (fail closed)'
		# A failed or hanging gpupdate and a device without a domain behave the same in both modes.
		foreach ($productType in 'WinNT', 'ServerNT') {
			$global:TestProductType = $productType
			$global:ProcHang = $false; $global:PartOfDomain = $null; $global:ProcExit = 1
			Assert-Equal (Invoke-TestScript 'SelfX_Device_GpUpdate.ps1').ExitCode 1 "GPUpdate ($productType): a failed gpupdate is exit 1"
			$global:ProcExit = $null; $global:ProcHang = $true
			$run = Invoke-TestScript 'SelfX_Device_GpUpdate.ps1'
			Assert-Equal ($run.ExitCode -eq 1 -and ($script:calls -contains 'Kill')) $true "GPUpdate ($productType): a run that does not finish is ended (exit 1)"
			$global:ProcHang = $false; $global:PartOfDomain = $false
			$run = Invoke-TestScript 'SelfX_Device_GpUpdate.ps1'
			Assert-Equal "$($run.ExitCode)|$($script:calls.Count)" '3|0' "GPUpdate ($productType): not domain joined = exit 3, nothing started"
			$global:PartOfDomain = $null
		}
		# Static: no parameter, no caller input, no other switch than the two fixed argument lists.
		$gpText = [IO.File]::ReadAllText((Join-Path $scripts 'SelfX_Device_GpUpdate.ps1'))
		$gpCode = $gpText.Substring($gpText.IndexOf('#>') + 2)
		Assert-Equal ($gpCode -match '(?im)^\s*param\s*\(') $false 'GPUpdate: script has no parameters'
		Assert-Equal ($gpCode -match '(?i)\$args|\$env:(?!SystemRoot)|Invoke-Expression|iex\b|/target:computer|/logoff|/boot|/sync') $false 'GPUpdate: no caller input, no computer target, no logoff, boot or sync'
		Assert-Equal @([regex]::Matches($gpCode, "@\('(/[a-z:]+)'(?:, '(/[a-z:]+)')?\)") | ForEach-Object { $_.Value }).Count 2 'GPUpdate: exactly two fixed argument lists'
	} finally {
		$global:PartOfDomain = $null; $global:ProcExit = $null; $global:ProcHang = $false
		Remove-Item -LiteralPath Function:\Get-ItemProperty -ErrorAction SilentlyContinue
	}

	# No sound (User context): the library is loaded through the checked loader only; without a valid install folder nothing runs (exit 1),
	# no process, no keys, no registry. The calls into Core Audio need a device and are covered by the manual device test.
	$audioText = [IO.File]::ReadAllText((Join-Path $scripts 'SelfX_Audio_Restore.ps1'))
	$audioCode = $audioText.Substring($audioText.IndexOf('#>') + 2)
	Assert-Equal ($audioCode -match '(?im)^\s*param\s*\(') $false 'No sound: script has no parameters'
	Assert-Equal ($audioCode -match 'Import-SelfXAudio -InstallFolder \$installFolder') $true 'No sound: the library is loaded through Import-SelfXAudio'
	Assert-Equal ($audioCode -match '(?i)Start-Process|Invoke-Expression|iex\b|SendKeys|Add-Type|Assembly\]::Load|Set-ItemProperty|New-ItemProperty|reg\.exe|sc\.exe|\$args|\$env:') $false 'No sound: no process, no keys, no own code loading, no registry, no caller input'
	Assert-Equal ($audioCode -match '\$MinimumVolumePercent = 30\b') $true 'No sound: the minimum volume is a fixed 30 %'
	$run = Invoke-TestScript 'SelfX_Audio_Restore.ps1'
	Assert-Equal ($run.ExitCode -eq 1 -and "$($run.Output -join ' ')" -like '*Sound could not be switched on*SelfX.Code.json is missing*') $true 'No sound: without a checked install folder nothing is loaded (exit 1, short reason)'

	# The time action may only synchronize: no input, no change of time, time zone, time source or service configuration.
	$syncText = [IO.File]::ReadAllText((Join-Path $scripts 'SelfX_Device_SyncTime.ps1'))
	$syncCode = $syncText.Substring($syncText.IndexOf('#>') + 2)
	Assert-Equal ($syncCode -match '(?im)^\s*param\s*\(') $false 'Time sync: script has no parameters'
	Assert-Equal ($syncCode -match '(?i)/config|/set|/update|/register|/unregister|/stripchart|/peers|Set-Date|Set-TimeZone|tzutil|Set-Service|sc\.exe|Set-ItemProperty|New-ItemProperty|W32Time\\Parameters|Invoke-Expression|iex\b') $false 'Time sync: no setting of time, time zone, time source or configuration'
	Assert-Equal ([regex]::Matches($syncCode, "(?i)-ArgumentList\s+('[^']*'(?:\s*,\s*'[^']*')*)").Count) 1 'Time sync: exactly one call with fixed literal arguments'
	Assert-Equal ($syncCode.Contains("-ArgumentList '/resync', '/force'")) $true 'Time sync: arguments are only /resync /force'
	$run = Invoke-TestScript 'SelfX_Device_SyncTime.ps1'
	Assert-Equal "$($run.ExitCode)|$($script:calls.Count)|$($script:calls[0] -like '*\System32\w32tm.exe /resync /force')" '0|1|True' "Time sync: w32tm called once with fixed arguments ($($run.Error))"
	$run = Invoke-TestScript 'SelfX_Intune_RestartService.ps1'
	Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" '0|Restart-Service IntuneManagementExtension' 'IME restart'
	# B42: without the Intune service (device not enrolled yet) exit 3 (not needed), no restart, no advice to restart the device.
	$global:FakeServiceMissing = $true
	$run = Invoke-TestScript 'SelfX_Intune_RestartService.ps1'
	$global:FakeServiceMissing = $false
	Assert-Equal "$($run.ExitCode)|$($script:calls.Count)" '3|0' "IME restart: service not installed = exit 3 and no restart ($($run.Error))"
	Assert-Equal ((Get-SandboxLog 'SelfX_Intune_RestartService') -match 'not installed') $true 'IME restart: not installed is logged'
	# B62: the app retry without the Intune service (device not enrolled yet) is exit 3 (not needed): nothing is changed in the
	# registry and nothing is restarted. The IME cache is hidden from the script, so a developer PC with the IME is never touched.
	function global:Test-Path {
		param([Parameter(Position = 0)][string[]]$Path, [string[]]$LiteralPath, $PathType)
		if ("$LiteralPath$Path" -like 'HKLM:\SOFTWARE\Microsoft\IntuneManagementExtension*') { $global:SelfXTestCalls.Add("Test-Path $LiteralPath$Path"); return $false }
		Microsoft.PowerShell.Management\Test-Path @PSBoundParameters
	}
	$global:FakeServiceMissing = $true
	try { $run = Invoke-TestScript 'SelfX_Apps_RetryInstall.ps1' }
	finally { $global:FakeServiceMissing = $false; Microsoft.PowerShell.Management\Remove-Item Function:\Test-Path }
	Assert-Equal "$($run.ExitCode)|$($script:calls.Count)" '3|0' "App retry: Intune service not installed = exit 3, no registry read or change and no restart ($($run.Error); $($script:calls -join ';'))"
	Assert-Equal ((Get-SandboxLog 'SelfX_Apps_RetryInstall') -match 'The Intune Management Extension service is not installed; nothing was changed\.') $true 'App retry: not installed is logged'
	Assert-Equal ("$($run.Output -join ' ')" -match 'not installed; nothing was changed') $true 'App retry: not installed is the output'

	# R2-F: the output and the script log of the app retry name no app and no user object ID, whatever the IME cache holds. The cache is mocked: the
	# keys and values come from the globals below (the registry cmdlets only answer for the IME cache, everything else goes to the real cmdlets).
	$imeBase = 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\IntuneManagementExtension\Win32Apps'
	$imeDeviceUser = '00000000-0000-0000-0000-000000000000'
	$imeCallerUser = '57f4b2f0-0ef4-4927-ab53-d91d54f4a5fd'
	$imeOtherUser = '9a3c1d5e-7b2f-4c68-8e10-3f6a2b9d4c71'
	$imeUserIds = "$imeDeviceUser|$imeCallerUser|$imeOtherUser"
	function Invoke-FakeImeRetry([object[]]$Keys, [hashtable]$Values) {
		$global:FakeImeKeys = $Keys; $global:FakeImeValues = $Values; $global:FakeImeRemoved = New-Object System.Collections.Generic.List[string]
		function global:Test-Path {
			[CmdletBinding()] param([Parameter(Position = 0)][string[]]$Path, [string[]]$LiteralPath, $PathType)
			$target = "$LiteralPath$Path"
			if ($target -like '*IntuneManagementExtension*Win32Apps*') { return ($target -notlike '*\GRS') }
			Microsoft.PowerShell.Management\Test-Path @PSBoundParameters
		}
		function global:Get-ChildItem {
			[CmdletBinding()] param([Parameter(Position = 0)][string[]]$Path, [string[]]$LiteralPath, [switch]$Recurse, [switch]$File, [switch]$Force)
			if ("$LiteralPath$Path" -like 'HKLM:*IntuneManagementExtension*Win32Apps') { return @($global:FakeImeKeys) }
			Microsoft.PowerShell.Management\Get-ChildItem @PSBoundParameters
		}
		function global:Get-ItemProperty {
			[CmdletBinding()] param([Parameter(Position = 0)][string[]]$Path, [string[]]$LiteralPath)
			if ($global:FakeImeValues.ContainsKey("$LiteralPath")) { return $global:FakeImeValues["$LiteralPath"] }
			Microsoft.PowerShell.Management\Get-ItemProperty @PSBoundParameters
		}
		function global:Remove-Item {
			[CmdletBinding()] param([Parameter(Position = 0)][string[]]$Path, [string[]]$LiteralPath, [switch]$Recurse, [switch]$Force)
			if ("$LiteralPath$Path" -like 'Registry::*') { $global:FakeImeRemoved.Add("$LiteralPath$Path"); return }
			Microsoft.PowerShell.Management\Remove-Item @PSBoundParameters
		}
		try { return (Invoke-TestScript 'SelfX_Apps_RetryInstall.ps1') }
		finally { Microsoft.PowerShell.Management\Remove-Item Function:\Test-Path, Function:\Get-ChildItem, Function:\Get-ItemProperty, Function:\Remove-Item }
	}
	function New-FakeImeApp([string]$UserId, [string]$AppId, [string]$Name) {
		$key = [pscustomobject]@{ PSPath = "fake:$UserId/$AppId"; Name = "$imeBase\$UserId\$($AppId)_1" }
		$value = [pscustomobject]@{ DisplayName = $Name; EnforcementStateMessage = '{"EnforcementState":5000,"ErrorCode":-2016345060}' }
		return [pscustomobject]@{ Key = $key; Value = $value }
	}
	$imeApps = @(
		(New-FakeImeApp $imeDeviceUser '046f98d8-667e-4463-b776-d69d48a632d3' 'SecretDeviceApp'),
		(New-FakeImeApp $imeCallerUser '0675cabb-3d3d-4c3f-abfd-349fb022d5cc' 'SecretOwnApp'),
		(New-FakeImeApp $imeOtherUser 'a1b2c3d4-0000-4000-8000-000000000001' 'SecretOtherUserApp'))
	$imeValues = @{}
	foreach ($app in $imeApps) { $imeValues[$app.Key.PSPath] = $app.Value }
	$run = Invoke-FakeImeRetry @($imeApps | ForEach-Object { $_.Key }) $imeValues
	$imeText = "$($run.Output -join ' ')"
	$imeLog = Get-SandboxLog 'SelfX_Apps_RetryInstall'
	Assert-Equal "$($run.ExitCode)|$($global:FakeImeRemoved.Count)" '0|3' "App retry: a device app, an app of the caller and an app of another user, all failed, are reset ($($run.Error))"
	Assert-Equal ($imeText -match 'retried for 3 app\(s\)') $true "App retry: the output gives the number 3 ($imeText)"
	Assert-Equal ($imeText -notmatch 'Secret') $true "App retry: no app name in the output ($imeText)"
	Assert-Equal ($imeText -notmatch $imeUserIds) $true "App retry: no user object ID in the output ($imeText)"
	Assert-Equal ($imeLog -notmatch 'Secret') $true 'App retry: no app name in the script log'
	Assert-Equal ($imeLog -notmatch $imeUserIds) $true 'App retry: no user object ID in the script log'
	# A key that Get-SelfXAppReports does not recognize throws "Cannot identify app in <key path>" (here with the user ID in braces): the path and the ID
	# are neither in the output nor in the script log; the exit code stays 1 and nothing is reset.
	$badKey = [pscustomobject]@{ PSPath = 'fake:bad'; Name = "$imeBase\{$imeOtherUser}\NotAnApp" }
	$run = Invoke-FakeImeRetry @($badKey) @{ 'fake:bad' = $imeApps[2].Value }
	$imeText = "$($run.Output -join ' ')"
	$imeLog = Get-SandboxLog 'SelfX_Apps_RetryInstall'
	Assert-Equal "$($run.ExitCode)|$($global:FakeImeRemoved.Count)" '1|0' "App retry: an unknown key = exit 1, nothing reset ($($run.Error))"
	Assert-Equal ($imeText -notmatch 'Cannot identify|Win32Apps|HKEY_|NotAnApp|Secret' -and $imeText -notmatch $imeUserIds) $true "App retry: the key path and the user object ID are not in the output ($imeText)"
	Assert-Equal ($imeLog -notmatch 'Cannot identify|Win32Apps|HKEY_|NotAnApp' -and $imeLog -notmatch $imeUserIds) $true 'App retry: the key path and the user object ID are not in the script log'
	$global:FakeImeKeys = $null; $global:FakeImeValues = $null; $global:FakeImeRemoved = $null

	# Free up space, SYSTEM part. Static: no parameter, DISM only with the three fixed arguments (never /ResetBase), the delete
	# helper only with the fixed folder names, nothing from the caller or the environment.
	$freeText = [IO.File]::ReadAllText((Join-Path $scripts 'SelfX_Device_FreeSpace.ps1'))
	$freeCode = $freeText.Substring($freeText.IndexOf('#>') + 2)
	Assert-Equal ($null -eq ([Management.Automation.Language.Parser]::ParseInput($freeText, [ref]$null, [ref]$null)).ParamBlock) $true 'Free up space: script has no parameters'
	Assert-Equal ([regex]::Matches($freeCode, '(?i)Start-Process').Count) 1 'Free up space: exactly one program start with Start-Process (DISM)'
	Assert-Equal ($freeCode.Contains('Start-Process -FilePath $dism -ArgumentList ''/Online'', ''/Cleanup-Image'', ''/StartComponentCleanup'' -Wait')) $true 'Free up space: DISM only with /Online /Cleanup-Image /StartComponentCleanup'
	Assert-Equal ($freeCode.Contains('$dism = Join-Path $system32 ''Dism.exe''') -and $freeCode.Contains('$system32 = [Environment]::SystemDirectory')) $true 'Free up space: DISM by its full path in System32'
	# Without comments (they name what is not done).
	$freeTokens = $null
	[void][Management.Automation.Language.Parser]::ParseInput($freeCode, [ref]$freeTokens, [ref]$null)
	$freeCodeOnly = (@($freeTokens | Where-Object { $_.Kind -ne 'Comment' } | ForEach-Object { $_.Text })) -join ' '
	Assert-Equal ($freeCodeOnly -match '(?i)ResetBase|RestoreHealth|/Remove|/Disable|/Defer|Remove-Item|Clear-RecycleBin|\$env:|\$args|Invoke-Expression|iex\b|-IncludePinnedFiles|Restart-Computer|shutdown') $false 'Free up space: no /ResetBase, no own deletion, no environment, no caller input'
	Assert-Equal ([regex]::Matches($freeCode, '\[Diagnostics\.Process\]::Start\b').Count) 1 'Free up space: one start of the delete helper'
	Assert-Equal ([regex]::Matches($freeCode, '& \$').Count) 0 'Free up space: no other program start with the call operator'
	Assert-Equal ([regex]::Matches($freeCode, 'ArgumentList\.Add\(').Count -eq 2 -and $freeCode.Contains('$start.ArgumentList.Add("/cleanold:$Root")') -and $freeCode.Contains('$start.ArgumentList.Add("/minage:$MinimumAgeDays")')) $true 'Free up space: helper arguments are only /cleanold: and /minage:'
	# The helper stops by itself before the script ends it, and all four folders at their limit leave most of the time of the action to DISM.
	$helperLimit = [int][regex]::Match($freeCode, '(?m)^\$script:SelfXFreeSpaceHelperSeconds = ([0-9]+)\r?$').Groups[1].Value
	$ownLimit = [int][regex]::Match([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Service\SelfXService\SafeTree.cs')), 'const int CleanOldMaxSeconds = ([0-9]+);').Groups[1].Value
	$actionLimit = [int][regex]::Match([IO.File]::ReadAllText((Join-Path $sources 'Health_Config.xml')), '<Remediation Id="Disk"[^>]*Script="SelfX_Device_FreeSpace\.ps1"[^>]*TimeoutSeconds="([0-9]+)"').Groups[1].Value
	Assert-Equal ($ownLimit -gt 0 -and $helperLimit -ge ($ownLimit + 30) -and (4 * ($helperLimit + 5)) -le ($actionLimit / 2)) $true "Free up space: limits of the helper, the script and the action fit together ($ownLimit/$helperLimit/$actionLimit)"
	Assert-Equal ($freeCode.Contains('$roots = @(''WindowsTemp'')') -and $freeCode.Contains('$roots += @(''ImeIncoming'', ''ImeStaging'', ''ImeCache'')')) $true 'Free up space: only the four fixed folder names of the helper'
	# Functions of the script, tested alone.
	$freeAst = [Management.Automation.Language.Parser]::ParseInput($freeText, [ref]$null, [ref]$null)
	foreach ($fn in 'Read-SelfXDiskCleanupSettings', 'Get-SelfXImeBusyReason', 'ConvertFrom-SelfXCleanOldOutput', 'Invoke-SelfXCleanOldHelper') {
		$def = $freeAst.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $fn }, $true)
		. ([scriptblock]::Create($def.Extent.Text))
	}
	$settingsFile = Join-Path $sandbox 'Health_Config_FreeSpace.xml'
	[IO.File]::WriteAllText($settingsFile, '<HealthConfig><Disk UsedPercentError="90" MinimumFreeGB="20"/></HealthConfig>')
	$read = Read-SelfXDiskCleanupSettings -Path $settingsFile
	Assert-Equal "$($read.MinimumAgeDays)/$($read.ImeQuietMinutes)" '7/60' 'Free up space: defaults without DiskCleanup'
	$read = Read-SelfXDiskCleanupSettings -Path (Join-Path $sources 'Health_Config.xml')
	Assert-Equal "$($read.MinimumAgeDays)/$($read.ImeQuietMinutes)" '7/60' 'Free up space: delivered thresholds'
	[IO.File]::WriteAllText($settingsFile, '<HealthConfig><DiskCleanup MinimumAgeDays="30" ImeQuietMinutes="5"/></HealthConfig>')
	$read = Read-SelfXDiskCleanupSettings -Path $settingsFile
	Assert-Equal "$($read.MinimumAgeDays)/$($read.ImeQuietMinutes)" '30/5' 'Free up space: own thresholds'
	foreach ($case in @('MinimumAgeDays="0"', 'MinimumAgeDays="366"', 'MinimumAgeDays="-1"', 'MinimumAgeDays="7.5"', 'MinimumAgeDays=" 7"', 'MinimumAgeDays=""', 'ImeQuietMinutes="0"', 'ImeQuietMinutes="1441"', 'ImeQuietMinutes="abc"')) {
		[IO.File]::WriteAllText($settingsFile, "<HealthConfig><DiskCleanup $case /></HealthConfig>")
		$thrown = ''
		try { $null = Read-SelfXDiskCleanupSettings -Path $settingsFile } catch { $thrown = $_.Exception.Message }
		Assert-Equal ($thrown -like 'DiskCleanup *') $true "Free up space: invalid setting refused ($case)"
	}
	[IO.File]::WriteAllText($settingsFile, '<?xml version="1.0"?><!DOCTYPE HealthConfig [<!ENTITY x "7">]><HealthConfig><DiskCleanup MinimumAgeDays="&x;"/></HealthConfig>')
	$thrown = ''
	try { $null = Read-SelfXDiskCleanupSettings -Path $settingsFile } catch { $thrown = $_.Exception.Message }
	Assert-Equal ($thrown -match '(?i)DTD') $true 'Free up space: settings are read without DTD'
	$imeFolder = Join-Path $sandbox 'IME\Incoming'
	New-SandboxFile (Join-Path $imeFolder 'old.bin')
	foreach ($item in @((Get-Item -LiteralPath (Join-Path $imeFolder 'old.bin')), (Get-Item -LiteralPath $imeFolder))) { $item.CreationTimeUtc = [datetime]::UtcNow.AddDays(-3); $item.LastWriteTimeUtc = [datetime]::UtcNow.AddDays(-3) }
	$global:FakeProcesses.Clear()
	Assert-Equal (Get-SelfXImeBusyReason -Folders @($imeFolder, (Join-Path $sandbox 'IME\Missing')) -QuietMinutes 60 -NowUtc ([datetime]::UtcNow)) '' 'Free up space: Intune content may be cleaned when nothing runs and nothing changed'
	New-FakeProcess 'AgentExecutor' 'C:\Program Files (x86)\Microsoft Intune Management Extension\AgentExecutor.exe'
	Assert-Equal (Get-SelfXImeBusyReason -Folders @($imeFolder) -QuietMinutes 60 -NowUtc ([datetime]::UtcNow)) 'AgentExecutor runs' 'Free up space: skipped while AgentExecutor runs'
	$global:FakeProcesses.Clear()
	New-FakeProcess 'msiexec' 'C:\Windows\System32\msiexec.exe'
	Assert-Equal (Get-SelfXImeBusyReason -Folders @($imeFolder) -QuietMinutes 60 -NowUtc ([datetime]::UtcNow)) 'msiexec runs' 'Free up space: skipped while msiexec runs'
	$global:FakeProcesses.Clear()
	New-SandboxFile (Join-Path $imeFolder 'new.bin')
	Assert-Equal ((Get-SelfXImeBusyReason -Folders @($imeFolder) -QuietMinutes 60 -NowUtc ([datetime]::UtcNow)) -like 'changes during the last 60 minutes*') $true 'Free up space: skipped after a recent change'
	Assert-Equal (Get-SelfXImeBusyReason -Folders @($imeFolder) -QuietMinutes 60 -NowUtc ([datetime]::UtcNow.AddHours(2))) '' 'Free up space: quiet time over'
	$parsed = ConvertFrom-SelfXCleanOldOutput -Lines @('noise', 'SELFX-CLEANOLD-OK removed=12 kept=3 bytes=4096')
	Assert-Equal "$($parsed.Removed)/$($parsed.Kept)/$($parsed.Bytes)" '12/3/4096' 'Free up space: helper result read'
	Assert-Equal ($null -eq (ConvertFrom-SelfXCleanOldOutput -Lines @('SELFX-CLEANOLD-ERROR: unknown folder.', 'SELFX-CLEANOLD-OK removed=1 kept=0 bytes=x'))) $true 'Free up space: an error or a malformed line is no result'
	# The start of the helper with harmless programs of Windows: one that ends at once and one that waits (the limit ends it).
	if ($PSVersionTable.PSVersion.Major -ge 7) {
		$script:SelfXFreeSpaceHelperSeconds = 30; $script:SelfXFreeSpaceOutputSeconds = 5
		$ends = Invoke-SelfXCleanOldHelper -Helper (Join-Path ([Environment]::SystemDirectory) 'where.exe') -Root 'WindowsTemp' -MinimumAgeDays 7
		Assert-Equal ($ends.ExitCode -is [int] -and $ends.ExitCode -ne 0) $true "Free up space: the exit code of the helper is returned ($($ends.ExitCode))"
		$script:SelfXFreeSpaceHelperSeconds = 0
		$thrown = ''
		try { $null = Invoke-SelfXCleanOldHelper -Helper (Join-Path $PSHOME 'pwsh.exe') -Root 'WindowsTemp' -MinimumAgeDays 7 } catch { $thrown = $_.Exception.GetBaseException().GetType().Name }
		Assert-Equal $thrown 'TimeoutException' 'Free up space: a helper that takes too long is ended and reported'
	}
	# Run with mocks: DISM and the Delivery Optimization cache are simulated; the delete helper is missing in the repository
	# layout, so the old files are skipped and the run counts as failed (exit 1) after the other steps ran.
	function global:Import-Module { param([string]$Name, $ErrorAction) $global:SelfXTestCalls.Add("Import-Module $([IO.Path]::GetFileName($Name))") }
	function global:Delete-DeliveryOptimizationCache { param([switch]$Force, [switch]$IncludePinnedFiles, $ErrorAction) $global:SelfXTestCalls.Add("Delete-DeliveryOptimizationCache Force=$Force Pinned=$IncludePinnedFiles") }
	try {
		$global:ProcExit = 0
		$run = Invoke-TestScript 'SelfX_Device_FreeSpace.ps1'
		Assert-Equal "$($run.ExitCode)|$($script:calls.Count)" '1|3' "Free up space: three steps simulated, missing helper = exit 1 ($($run.Error) $($run.Output -join ' '))"
		Assert-Equal ($script:calls[0] -like '*\System32\Dism.exe /Online /Cleanup-Image /StartComponentCleanup') $true "Free up space: DISM from System32 with fixed arguments ($($script:calls[0]))"
		Assert-Equal "$($script:calls[1])|$($script:calls[2])" 'Import-Module DeliveryOptimization.psd1|Delete-DeliveryOptimizationCache Force=True Pinned=False' 'Free up space: Delivery Optimization cache without pinned files'
		$freeLog = Get-SandboxLog 'SelfX_Device_FreeSpace'
		Assert-Equal "$($freeLog -match 'Free space before: .* GB\. MinimumAgeDays 7, ImeQuietMinutes 60')/$($freeLog -match 'SelfXService\.exe of the installation is missing')/$($freeLog -match 'Free space after')" 'True/True/True' 'Free up space: logged'
		$global:ProcExit = 1
		$run = Invoke-TestScript 'SelfX_Device_FreeSpace.ps1'
		Assert-Equal "$($run.ExitCode)|$($script:calls.Count)" '1|3' 'Free up space: a DISM error does not stop the other steps'
	} finally {
		$global:ProcExit = $null
		Remove-Item -LiteralPath 'Function:\Import-Module', 'Function:\Delete-DeliveryOptimizationCache' -ErrorAction SilentlyContinue
	}

	# Rebuild of the Windows search (SYSTEM, row SearchIndex). Static: no parameter, nothing from the caller, no deletion, no process
	# start, no hard end; one registry value; the order timestamp -> reset -> stop -> start; the rules come from HealthStatus.ps1.
	$searchText = [IO.File]::ReadAllText((Join-Path $scripts 'SelfX_Search_ResetIndex.ps1'))
	$searchAst = [Management.Automation.Language.Parser]::ParseInput($searchText, [ref]$null, [ref]$null)
	Assert-Equal ($null -eq $searchAst.ParamBlock) $true 'Search rebuild: script has no parameters'
	$searchTokens = $null
	[void][Management.Automation.Language.Parser]::ParseInput($searchText.Substring($searchText.IndexOf('#>') + 2), [ref]$searchTokens, [ref]$null)
	$searchCode = (@($searchTokens | Where-Object { $_.Kind -ne 'Comment' } | ForEach-Object { $_.Text })) -join ' '
	Assert-Equal ($searchCode -match '(?i)Remove-Item|Remove-ItemProperty|New-ItemProperty|Start-Process|Stop-Process|taskkill|\bsc(\.exe)?\b|\bnet(\.exe)?\b|\.Kill\b|Invoke-Expression|\biex\b|Set-Service|Restart-Service|Restart-Computer|\$env:|\$args') $false 'Search rebuild: no deletion, no process start or end, no sc.exe or net.exe, no change of the start type, no environment, no caller input'
	Assert-Equal ([regex]::Matches($searchCode, 'Stop-Service').Count) 1 'Search rebuild: one Stop-Service'
	Assert-Equal ($searchText.Contains('Stop-Service -Name $script:SelfXSearchServiceName -NoWait -ErrorAction Stop')) $true 'Search rebuild: Stop-Service with the fixed name, -NoWait and without -Force'
	Assert-Equal ($searchText.Contains("`$script:SelfXSearchServiceName = 'WSearch'")) $true 'Search rebuild: the service name is the constant WSearch'
	Assert-Equal ($searchText.Contains('$script:SelfXSearchStopSeconds = 60') -and $searchText.Contains('$script:SelfXSearchStartSeconds = 60')) $true 'Search rebuild: 60 s to stop and 60 s to start'
	Assert-Equal ([regex]::Matches($searchCode, 'WaitForStatus').Count) 2 'Search rebuild: both waits are time-limited (WaitForStatus with a TimeSpan)'
	Assert-Equal ([regex]::Matches($searchCode, '::\s*ResetCatalog\s*\(').Count) 1 'Search rebuild: one call of ResetCatalog'
	Assert-Equal ([regex]::Matches($searchCode, 'Set-ItemProperty').Count) 1 'Search rebuild: one registry write'
	Assert-Equal ($searchText.Contains("`$key = 'HKLM:\SOFTWARE\SelfX\SearchIndex'") -and $searchText.Contains("-Name 'LastResetUtc'")) $true 'Search rebuild: the only value is HKLM\SOFTWARE\SelfX\SearchIndex\LastResetUtc'
	$searchMain = $searchAst.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Invoke-SelfXSearchIndexReset' }, $true).Body.Extent.Text
	$searchOrder = @('Get-SelfXSearchResetBlock', 'Test-SelfXSearchLibraryLoaded', 'Set-SelfXSearchLastResetUtc', 'Invoke-SelfXSearchCatalogReset', 'Stop-SelfXSearchService', 'Start-SelfXSearchService') | ForEach-Object { $searchMain.IndexOf($_) }
	Assert-Equal (($searchOrder -join ',') -eq ((@($searchOrder | Sort-Object)) -join ',') -and $searchOrder[0] -ge 0) $true "Search rebuild: requirements, library, timestamp, reset, stop, start in this order ($($searchOrder -join ','))"
	$searchDefined = @($searchAst.FindAll({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] }, $true) | ForEach-Object { $_.Name })
	foreach ($rule in 'Get-SelfXSearchIndexHealth', 'Get-SelfXSearchFixBlock', 'Read-SelfXSearchIndexSettings', 'Test-SelfXOnBattery', 'Get-SelfXSearchLastReset', 'Get-SelfXSearchIndexFreeGB', 'Get-SelfXSearchCatalogInfo', 'Get-SelfXSearchIndexerMemory', 'Get-SelfXSearchIndexerProcess') {
		Assert-Equal ($searchDefined -contains $rule) $false "Search rebuild: $rule is not copied into the script (one set of rules in HealthStatus.ps1)"
	}
	# F26: the script never finds SearchIndexer.exe by its name (a user can start a program of that name); it reads the process of WSearch of the row.
	Assert-Equal (($searchCode -notmatch '(?i)Get-Process') -and $searchCode.Contains('Get-SelfXSearchIndexerProcess')) $true 'Search rebuild: the snapshot reads only the SearchIndexer.exe of WSearch (Get-SelfXSearchIndexerProcess), no Get-Process by name'
	Assert-Equal ($searchText.Contains(". (Join-Path `$SelfXAppRoot 'HealthStatus.ps1')") -and $searchMain.Contains('Get-SelfXSearchResetBlock')) $true 'Search rebuild: the rules of the row are loaded from HealthStatus.ps1'
	Assert-Equal ($searchCode -cmatch 'Health\.json|\\Cache\\|\bSTATUS\b|\.FixBlocked\b|SelfXServiceClient') $false 'Search rebuild: no status cache and no FixBlocked value of a client'
	Assert-Equal ($searchText.Contains('$script:SelfXSearchEventId = 4015') -and $searchText.Contains("'The rebuild of the Windows Search index failed.'")) $true 'Search rebuild: event 4015 with a fixed text'
	Assert-Equal ($searchCode -match 'USERNAME|UserName|\$PSScriptRoot\s*\)\s*\+|FullName') $false 'Search rebuild: no user name and no path in the event'
	# Run the functions with the rules of the row (HealthStatus.ps1) and mocked sources of the values; every change is replaced.
	& {
		. (Join-Path $sources 'HealthStatus.ps1')
		foreach ($def in @($searchAst.FindAll({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] }, $false))) { . ([scriptblock]::Create($def.Extent.Text)) }
		foreach ($assign in @($searchAst.EndBlock.Statements | Where-Object { $_ -is [Management.Automation.Language.AssignmentStatementAst] -and $_.Left.Extent.Text -like '$script:SelfXSearch*' })) { . ([scriptblock]::Create($assign.Extent.Text)) }
		$t = $global:SearchTest = @{ Calls = (New-Object System.Collections.Generic.List[string]); Log = (New-Object System.Collections.Generic.List[string]) }
		function Write-SelfXLog { param($Message, $Level) $global:SearchTest.Log.Add("$Message") }
		function Get-SelfXWindowsProductType { $global:SearchTest.Product }
		function Get-SelfXWindowsBuildNumber { $global:SearchTest.Build }
		function Get-SelfXSearchService { $global:SearchTest.Service }
		function Get-SelfXSearchIndexerMemory { $global:SearchTest.Bytes }
		$realCatalog = ${function:Get-SelfXSearchCatalogInfo}
		function Get-SelfXSearchCatalogInfo { param([string]$Root) if ($global:SearchTest.RealLoader) { & $realCatalog -Root $Root } else { $global:SearchTest.Catalog } }
		function Test-SelfXOnBattery { $global:SearchTest.Battery }
		function Get-SelfXSearchLastReset { $global:SearchTest.Last }
		function Get-SelfXSearchIndexFreeGB { $global:SearchTest.Free }
		$realRead = ${function:Read-SelfXHealthConfig}
		function Read-SelfXHealthConfig { param([string]$Root) if ($global:SearchTest.ConfigXml) { $x = New-Object System.Xml.XmlDocument; $x.LoadXml($global:SearchTest.ConfigXml); return , $x }; & $realRead -Root $Root }
		function Test-SelfXSearchLibraryLoaded { $global:SearchTest.Loaded }
		function Get-SelfXSearchIndexerSnapshot { $global:SearchTest.Snapshots.Dequeue() }
		function Set-SelfXSearchLastResetUtc { param([datetime]$Time) $global:SearchTest.Calls.Add('LastResetUtc'); if ($global:SearchTest.StampFails) { throw [UnauthorizedAccessException]::new('denied') }; 'stamp' }
		function Invoke-SelfXSearchCatalogReset { $global:SearchTest.Calls.Add('ResetCatalog'); $global:SearchTest.Hresult }
		function Stop-SelfXSearchService { $global:SearchTest.Calls.Add('Stop'); if ($global:SearchTest.StopHangs) { throw [System.ServiceProcess.TimeoutException]::new('Time out has expired.') } }
		function Start-SelfXSearchService { $global:SearchTest.Calls.Add('Start'); if ($global:SearchTest.StartFails) { throw [InvalidOperationException]::new('cannot start') } }
		function Write-SelfXSearchResetEvent { param([int]$ExitCode, [int]$Hresult, [string]$Step) $global:SearchTest.Calls.Add("Event $ExitCode $(Format-SelfXSearchHresult $Hresult) $Step") }
		function Reset-SearchTest {
			$s = $global:SearchTest
			$s.Calls.Clear(); $s.Log.Clear()
			$s.Product = 'WinNT'; $s.Build = 26300; $s.Service = [pscustomobject]@{ Status = 'Running'; StartType = 'Automatic' }; $s.Bytes = [long](6GB)
			$s.Catalog = [pscustomobject]@{ Available = $true; Hresult = 0; Status = 0; PausedReason = 0; ItemCount = 40000 }
			$s.Battery = $false; $s.Last = [pscustomobject]@{ State = 'None'; Time = $null }; $s.Free = [double]50; $s.ConfigXml = ''; $s.RealLoader = $false
			$s.Loaded = $true; $s.StampFails = $false; $s.Hresult = 0; $s.StopHangs = $false; $s.StartFails = $false
			$s.Snapshots = New-Object System.Collections.Generic.Queue[object]
			$s.Snapshots.Enqueue([pscustomobject]@{ Id = 3144; Bytes = [long](6GB) }); $s.Snapshots.Enqueue([pscustomobject]@{ Id = 7710; Bytes = [long](20MB) })
		}
		function Invoke-SearchRebuild([string]$Root = $sources) { Invoke-SelfXSearchIndexReset -Root $Root }
		# Every requirement is met: the timestamp is written before the call, then stop and start.
		Reset-SearchTest
		Assert-Equal "$(Invoke-SearchRebuild)|$($t.Calls -join ';')" '0|LastResetUtc;ResetCatalog;Stop;Start' 'Search rebuild: all requirements met = timestamp before ResetCatalog, then WSearch stopped and started (exit 0)'
		Assert-Equal (($t.Log -join "`n") -match 'private bytes 6.?144[.,]0 MB' -and ($t.Log -join "`n") -match 'new process: True') $true "Search rebuild: Private Bytes before and after and the new process ID are logged ($($t.Log -join ' | '))"
		# One requirement after the other is not met: the matching exit code and no change at all.
		$searchCases = @(
			@('Windows Server', { $global:SearchTest.Product = 'ServerNT' }, 10),
			@('domain controller', { $global:SearchTest.Product = 'LanmanNT' }, 10),
			@('unreadable product type', { $global:SearchTest.Product = '' }, 10),
			@('build before Windows 11 25H2', { $global:SearchTest.Build = 22631 }, 10),
			@('switched off (Enabled=false)', { $global:SearchTest.ConfigXml = '<HealthConfig><Applications/><SearchIndex Enabled="false"/></HealthConfig>' }, 11),
			@('invalid settings', { $global:SearchTest.ConfigXml = '<HealthConfig><Applications/><SearchIndex CooldownHours="1"/></HealthConfig>' }, 11),
			@('WSearch missing', { $global:SearchTest.Service = $null }, 11),
			@('WSearch disabled', { $global:SearchTest.Service = [pscustomobject]@{ Status = 'Stopped'; StartType = 'Disabled' } }, 11),
			@('WSearch stopped', { $global:SearchTest.Service = [pscustomobject]@{ Status = 'Stopped'; StartType = 'Manual' } }, 11),
			@('memory not readable', { $global:SearchTest.Bytes = [long]-1 }, 11),
			@('catalog state not readable', { $global:SearchTest.Catalog.Hresult = -2147023436 }, 11),
			@('catalog shutting down', { $global:SearchTest.Catalog.Status = 6 }, 11),
			@('memory below the threshold', { $global:SearchTest.Bytes = [long](3GB) }, 14),
			@('library missing or changed', { $global:SearchTest.Catalog = [pscustomobject]@{ Available = $false; Hresult = 0; Status = -1; PausedReason = -1; ItemCount = -1 } }, 21),
			@('index being built', { $global:SearchTest.Catalog.Status = 3 }, 15),
			@('index paused', { $global:SearchTest.Catalog.Status = 1 }, 15),
			@('on battery', { $global:SearchTest.Battery = $true }, 12),
			@('cooldown', { $global:SearchTest.Last = [pscustomobject]@{ State = 'Valid'; Time = [datetime]::UtcNow.AddHours(-1) } }, 13),
			@('LastResetUtc invalid or in the future', { $global:SearchTest.Last = [pscustomobject]@{ State = 'Invalid'; Time = $null } }, 13),
			@('too little free space', { $global:SearchTest.Free = [double]1.5 }, 16),
			@('free space not readable', { $global:SearchTest.Free = [double]-1 }, 16),
			@('just rebuilt, index still being built, memory low', { $global:SearchTest.Bytes = [long](20MB); $global:SearchTest.Catalog.Status = 3; $global:SearchTest.Last = [pscustomobject]@{ State = 'Valid'; Time = [datetime]::UtcNow.AddMinutes(-5) } }, 15),
			@('library not loaded in the process', { $global:SearchTest.Loaded = $false }, 21))
		foreach ($case in $searchCases) {
			Reset-SearchTest
			& $case[1]
			$code = Invoke-SearchRebuild
			Assert-Equal "$code|$($t.Calls.Count)" "$($case[2])|0" "Search rebuild: $($case[0]) = exit $($case[2]), no LastResetUtc, no ResetCatalog, no Stop-Service"
		}
		# A direct start through the pipe (no window, no cache) is checked the same way: several blocks at once, the first one counts.
		Reset-SearchTest
		$t.Battery = $true; $t.Free = [double]0; $t.Last = [pscustomobject]@{ State = 'Valid'; Time = [datetime]::UtcNow.AddHours(-2) }; $t.Catalog.Status = 4
		Assert-Equal "$(Invoke-SearchRebuild)|$($t.Calls.Count)" '15|0' 'Search rebuild: direct start while the index is built, on battery, in the cooldown and with little space = no reset'
		Reset-SearchTest
		$t.Battery = $true; $t.Free = [double]0; $t.Last = [pscustomobject]@{ State = 'Valid'; Time = [datetime]::UtcNow.AddHours(-2) }
		Assert-Equal "$(Invoke-SearchRebuild)|$($t.Calls.Count)" '12|0' 'Search rebuild: direct start on battery, in the cooldown and with little space = no reset (battery first)'
		# Real check of the loader: a library whose SHA256 differs from SelfX.Code.json is not loaded (exit 21, nothing changed).
		$searchRoot = Join-Path $sandbox 'SearchInstall'
		[void][IO.Directory]::CreateDirectory((Join-Path $searchRoot 'Search'))
		[IO.File]::WriteAllText((Join-Path $searchRoot 'Search\SelfXSearch.dll'), 'not the built library')
		[IO.File]::WriteAllText((Join-Path $searchRoot 'SelfX.Code.json'), (@{ ManifestVersion = 1; Files = @{ 'Search/SelfXSearch.dll' = ('A' * 64) } } | ConvertTo-Json))
		Copy-Item -LiteralPath (Join-Path $sources 'Health_Config.xml') -Destination (Join-Path $searchRoot 'Health_Config.xml')
		Reset-SearchTest
		$t.RealLoader = $true
		Assert-Equal "$(Invoke-SearchRebuild -Root $searchRoot)|$($t.Calls.Count)|$($null -eq ('SelfX.SelfXSearch' -as [type]))" '21|0|True' 'Search rebuild: wrong hash of SelfXSearch.dll = exit 21, nothing loaded, nothing changed'
		if ($Script:SelfXSearchHandle) { $Script:SelfXSearchHandle.Dispose(); $Script:SelfXSearchHandle = $null }
		# Failures after the timestamp: the timestamp stays (the cooldown runs), WSearch is not touched after a failed reset.
		Reset-SearchTest
		$t.Hresult = -2147467259
		Assert-Equal "$(Invoke-SearchRebuild)|$($t.Calls -join ';')" '20|LastResetUtc;ResetCatalog;Event 20 0x80004005 Reset' 'Search rebuild: an HRESULT error = exit 20, event with the HRESULT, timestamp stays, no restart'
		Reset-SearchTest
		$t.Hresult = -2147023436
		Assert-Equal "$(Invoke-SearchRebuild)|$($t.Calls -join ';')" '20|LastResetUtc;ResetCatalog;Event 20 0x800705B4 Reset' 'Search rebuild: no answer within the time limit (ERROR_TIMEOUT) = exit 20, no restart'
		Reset-SearchTest
		$t.StampFails = $true
		Assert-Equal "$(Invoke-SearchRebuild)|$($t.Calls -join ';')" '20|LastResetUtc' 'Search rebuild: LastResetUtc cannot be written = exit 20, no reset'
		Reset-SearchTest
		$t.StopHangs = $true
		Assert-Equal "$(Invoke-SearchRebuild)|$($t.Calls -join ';')" '22|LastResetUtc;ResetCatalog;Stop;Event 22 0x00000000 Stop' 'Search rebuild: WSearch does not stop in time = exit 22, not started, no hard end'
		Assert-Equal (($t.Log -join "`n") -match 'not ended by force') $true 'Search rebuild: the log says that WSearch was not ended by force'
		Reset-SearchTest
		$t.StartFails = $true
		Assert-Equal "$(Invoke-SearchRebuild)|$($t.Calls -join ';')" '22|LastResetUtc;ResetCatalog;Stop;Start;Event 22 0x00000000 Start' 'Search rebuild: WSearch does not start = exit 22'
		Assert-Equal (Format-SelfXSearchHresult -2147024891) '0x80070005' 'Search rebuild: HRESULT as 0x and eight hex digits'
	}
	# The wrappers of the service and the registry, with the commands mocked (nothing is stopped, started or written).
	& {
		foreach ($def in @($searchAst.FindAll({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -in @('Stop-SelfXSearchService', 'Start-SelfXSearchService', 'Set-SelfXSearchLastResetUtc') }, $false))) { . ([scriptblock]::Create($def.Extent.Text)) }
		$script:SelfXSearchServiceName = 'WSearch'; $script:SelfXSearchStopSeconds = 60; $script:SelfXSearchStartSeconds = 60
		$global:SearchService = @{ StartType = 'Automatic'; Status = 'Stopped'; RefreshStatus = 'Stopped'; StartThrows = $false; Hang = $false; Calls = (New-Object System.Collections.Generic.List[string]) }
		function Write-SelfXLog { param($Message, $Level) }
		# Every exception in the chain (a method of a mock wraps what it throws).
		function Get-ExceptionTypes($Record) { $e = $Record.Exception; $names = @(); while ($e) { $names += $e.GetType().Name; $e = $e.InnerException }; return $names }
		function Stop-Service { param([string]$Name, [switch]$NoWait, [switch]$Force, $ErrorAction) $global:SearchService.Calls.Add("Stop-Service $Name NoWait=$NoWait Force=$Force") }
		function Get-Service {
			param([string]$Name, $ErrorAction)
			$service = [pscustomobject]@{ Name = $Name; StartType = $global:SearchService.StartType; Status = $global:SearchService.Status }
			$service | Add-Member ScriptMethod WaitForStatus { param($Status, $Timeout) $global:SearchService.Calls.Add("Wait $Status $([int]$Timeout.TotalSeconds)"); if ($global:SearchService.Hang) { throw [System.ServiceProcess.TimeoutException]::new('Time out has expired.') } }
			$service | Add-Member ScriptMethod Start { $global:SearchService.Calls.Add('Start'); if ($global:SearchService.StartThrows) { throw [InvalidOperationException]::new('Cannot start service.') } }
			$service | Add-Member ScriptMethod Refresh { $global:SearchService.Calls.Add('Refresh'); $this.Status = $global:SearchService.RefreshStatus }
			return $service
		}
		$svc = $global:SearchService
		Stop-SelfXSearchService
		Assert-Equal ($svc.Calls -join ';') 'Stop-Service WSearch NoWait=True Force=False;Wait Stopped 60' 'Search rebuild: Stop-Service WSearch -NoWait without -Force, then at most 60 s for Stopped'
		$svc.Calls.Clear(); $svc.Hang = $true
		$thrown = ''
		try { Stop-SelfXSearchService } catch { $thrown = (Get-ExceptionTypes $_) -contains 'TimeoutException' }
		Assert-Equal "$thrown|$($svc.Calls -join ';')|$(@($global:SelfXTestCalls | Where-Object { $_ -like 'Stop-Process*' }).Count)" 'True|Stop-Service WSearch NoWait=True Force=False;Wait Stopped 60|0' 'Search rebuild: a stop that takes too long throws a TimeoutException, nothing is ended by force'
		$svc.Calls.Clear(); $svc.Hang = $false
		Start-SelfXSearchService
		Assert-Equal ($svc.Calls -join ';') 'Start;Wait Running 60' 'Search rebuild: WSearch is started and waited for at most 60 s'
		$svc.Calls.Clear(); $svc.Hang = $true
		$thrown = ''
		try { Start-SelfXSearchService } catch { $thrown = (Get-ExceptionTypes $_) -contains 'TimeoutException' }
		Assert-Equal "$thrown|$($svc.Calls -join ';')" 'True|Start;Wait Running 60' 'Search rebuild: a start that takes too long throws a TimeoutException'
		# Windows started WSearch itself after the stop: no second start, only the wait (no false exit 22).
		$svc.Calls.Clear(); $svc.Hang = $false; $svc.Status = 'StartPending'
		Start-SelfXSearchService
		Assert-Equal ($svc.Calls -join ';') 'Wait Running 60' 'Search rebuild: a WSearch that Windows already starts is not started again'
		$svc.Calls.Clear(); $svc.Status = 'Stopped'; $svc.StartThrows = $true; $svc.RefreshStatus = 'Running'
		Start-SelfXSearchService
		Assert-Equal ($svc.Calls -join ';') 'Start;Refresh;Wait Running 60' 'Search rebuild: a start that fails because Windows started WSearch in the meantime is no error'
		$svc.Calls.Clear(); $svc.RefreshStatus = 'Stopped'
		$thrown = ''
		try { Start-SelfXSearchService } catch { $thrown = (Get-ExceptionTypes $_) -contains 'InvalidOperationException' }
		Assert-Equal "$thrown|$($svc.Calls -join ';')" 'True|Start;Refresh' 'Search rebuild: a start that fails while WSearch stays stopped throws (exit 22)'
		$svc.StartThrows = $false; $svc.Status = 'Stopped'
		$svc.Calls.Clear(); $svc.Hang = $false; $svc.StartType = 'Disabled'
		$thrown = ''
		try { Start-SelfXSearchService } catch { $thrown = @(Get-ExceptionTypes $_)[0] }
		Assert-Equal "$thrown|$($svc.Calls.Count)" 'InvalidOperationException|0' 'Search rebuild: a disabled WSearch is never started'
		$script:calls.Clear()
		$stamp = Set-SelfXSearchLastResetUtc -Time ([datetime]::new(2026, 11, 29, 21, 44, 5, [DateTimeKind]::Utc))
		Assert-Equal "$stamp|$(@($script:calls | Where-Object { $_ -like 'Set-ItemProperty*' }) -join ';')" '2026-11-29T21:44:05Z|Set-ItemProperty HKLM:\SOFTWARE\SelfX\SearchIndex LastResetUtc=2026-11-29T21:44:05Z' 'Search rebuild: LastResetUtc as ISO 8601 UTC, the only value'
		Remove-Variable -Name SearchService -Scope Global
	}
	Remove-Variable -Name SearchTest -Scope Global -ErrorAction SilentlyContinue

	$run = Invoke-TestScript 'SelfX_OneDrive_CHKDSK.ps1'
	Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" "0|Repair $("$env:SystemDrive".TrimEnd(':', '\')) offline=True" 'Disk check: offline scan and fix scheduled through CIM (language independent)'
	$global:RepairReturn = 5
	$run = Invoke-TestScript 'SelfX_OneDrive_CHKDSK.ps1'
	Assert-Equal ($run.ExitCode -eq 1 -and "$($run.Output)" -like '*Repair returned 5*') $true 'Disk check: a return value other than 0 is an error (exit 1)'
	$global:RepairReturn = $null

	# Network adapters (B47): physical adapters that are up or disconnected are restarted; the wait ends when those that were up are up again; the
	# result counts the restarted adapters that are up again.
	function New-FakeCimAdapter($Name, $Description, $Index, $Operational, $Admin, [bool]$Disconnected, $Ndis, $NdisMedium, [bool]$Hardware, [bool]$Virtual, [bool]$Hidden = $false) {
		[pscustomobject]@{ Name = $Name; InterfaceDescription = $Description; InterfaceIndex = $Index; InterfaceOperationalStatus = $Operational; InterfaceAdminStatus = $Admin
			OperationalStatusDownMediaDisconnected = $Disconnected; NdisPhysicalMedium = $Ndis; NdisMedium = $NdisMedium; HardwareInterface = $Hardware; ConnectorPresent = $Hardware; Virtual = $Virtual; Hidden = $Hidden }
	}
	function New-FakeCimRoute($Prefix, $Index, $NextHop) { [pscustomobject]@{ DestinationPrefix = $Prefix; InterfaceIndex = $Index; NextHop = $NextHop } }
	function New-HostAdapters {
		@(
			(New-FakeCimAdapter 'Ethernet' 'Realtek USB GbE' 11 1 1 $false 14 0 $true $false)
			(New-FakeCimAdapter 'Wi-Fi' 'Intel Wi-Fi 6E' 5 1 1 $false 9 16 $true $false)
			(New-FakeCimAdapter 'Wi-Fi 2' 'Intel Wi-Fi 7' 6 2 1 $true 9 16 $true $false)
			(New-FakeCimAdapter 'Cellular 7' 'Fibocom L860' 41 1 1 $false 8 0 $true $false -Hidden $true)
			(New-FakeCimAdapter 'vEthernet (Default Switch)' 'Hyper-V Virtual Ethernet Adapter' 60 1 1 $false 0 0 $false $true)
			(New-FakeCimAdapter 'VPN' 'WireGuard Tunnel' 70 1 1 $false 0 19 $false $false)
			(New-FakeCimAdapter 'Ethernet 2' 'Disabled NIC' 12 2 2 $false 14 0 $true $false))
	}
	function Invoke-NetworkRestart {
		Get-ChildItem -LiteralPath $sandbox -Recurse -File -Filter 'SelfX_Device_AirePlaneMode_*.log' -ErrorAction SilentlyContinue | Remove-Item -Force
		$run = Invoke-TestScript 'SelfX_Device_AirePlaneMode.ps1'
		$run | Add-Member -NotePropertyName Log -NotePropertyValue (Get-SandboxLog 'SelfX_Device_AirePlaneMode')
		return $run
	}
	$global:FakeCimFails = $false
	$global:FakeRestartDenied = @()
	$global:FakeStayDown = @()
	$global:FakeComeUp = @()
	$global:FakeAdapters = New-HostAdapters
	$global:FakeRoutes = @((New-FakeCimRoute '0.0.0.0/0' 11 '192.168.10.1'), (New-FakeCimRoute '0.0.0.0/0' 70 '10.8.0.1'), (New-FakeCimRoute '192.168.10.0/24' 5 '0.0.0.0'))
	$global:FakeAdapterReads = 0
	$run = Invoke-NetworkRestart
	Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" '0|Restart-NetAdapter Ethernet;Restart-NetAdapter Wi-Fi;Restart-NetAdapter Wi-Fi 2' 'Network restart: physical adapters that are up or disconnected (disabled, hidden, Hyper-V and VPN adapters are kept)'
	Assert-Equal ($run.Log -match "Restarted 'Ethernet' \(Realtek USB GbE\), was up\.") $true 'Network restart: the log says that an adapter was up'
	Assert-Equal ($run.Log -match "Restarted 'Wi-Fi 2' \(Intel Wi-Fi 7\), was disconnected\.") $true 'Network restart: the log says that an adapter was disconnected'
	Assert-Equal ($run.Log -match "'Wi-Fi 2' was disconnected before and is still not connected") $true 'Network restart: a disconnected adapter that stays disconnected gets an information line'
	Assert-Equal ($run.Log -match "Error.*'Wi-Fi 2'") $false 'Network restart: a disconnected adapter that stays disconnected is no error'
	Assert-Equal ($run.Log -match 'Finished: 2 of 3 adapter\(s\) restarted and up again \(3 restarted\)') $true 'Network restart: the log counts the adapters that came back'
	Assert-Equal $global:FakeAdapterReads 2 'Network restart: the wait ends as soon as the adapters that were up are up again (no wait for the disconnected Wi-Fi)'
	Assert-Equal ($run.Log -match '\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}|([0-9A-F]{2}[-:]){5}[0-9A-F]{2}') $false 'Network restart: no IP or MAC address in the log'

	$global:FakeAdapters = New-HostAdapters
	$global:FakeRestartDenied = @('Ethernet')
	$run = Invoke-NetworkRestart
	Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" '0|Restart-NetAdapter Ethernet;Restart-NetAdapter Wi-Fi;Restart-NetAdapter Wi-Fi 2' 'Network restart: one adapter fails, the others are restarted: exit 0'
	Assert-Equal ($run.Log -match "Could not restart 'Ethernet': access denied") $true 'Network restart: the failed adapter has its own log line (access denied)'
	Assert-Equal ($run.Log -match 'Finished: 1 of 3 adapter\(s\) restarted and up again \(2 restarted\)') $true 'Network restart: partial result counted'

	$global:FakeAdapters = New-HostAdapters
	$global:FakeRestartDenied = @('Ethernet', 'Wi-Fi', 'Wi-Fi 2')
	$run = Invoke-NetworkRestart
	Assert-Equal $run.ExitCode 1 'Network restart: a rights error on every adapter is exit 1'
	Assert-Equal (@([regex]::Matches($run.Log, "Could not restart '[^']+': access denied")).Count) 3 'Network restart: one log line per refused adapter'
	Assert-Equal ($run.Log -match 'Finished: 0 of 3 adapter\(s\) restarted') $true 'Network restart: nothing restarted is logged'
	$global:FakeRestartDenied = @()

	$global:FakeAdapters = New-HostAdapters
	$global:FakeStayDown = @('Ethernet', 'Wi-Fi')
	$run = Invoke-NetworkRestart
	Assert-Equal $run.ExitCode 1 'Network restart: adapters that do not come back are exit 1'
	Assert-Equal ($run.Log -match "'Ethernet' was up before, but is not up again after \d+ s") $true 'Network restart: an adapter that was up and stays down has its own error line'
	$global:FakeAdapters = New-HostAdapters
	$global:FakeStayDown = @('Wi-Fi')
	$run = Invoke-NetworkRestart
	Assert-Equal $run.ExitCode 0 'Network restart: one adapter back up is enough for exit 0'
	Assert-Equal ($run.Log -match "'Wi-Fi' was up before, but is not up again") $true 'Network restart: the adapter that stays down is logged'
	$global:FakeStayDown = @()

	# Only a disconnected Wi-Fi: it is restarted; exit 0 when it connects again, exit 1 (with an information line) when it does not.
	$global:FakeAdapters = @((New-FakeCimAdapter 'Wi-Fi' 'Intel Wi-Fi 6E' 5 2 1 $true 9 16 $true $false), (New-FakeCimAdapter 'vEthernet (Default Switch)' 'Hyper-V Virtual Ethernet Adapter' 60 1 1 $false 0 0 $false $true))
	$global:FakeComeUp = @('Wi-Fi')
	$run = Invoke-NetworkRestart
	Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" '0|Restart-NetAdapter Wi-Fi' 'Network restart: a disconnected Wi-Fi that connects again is exit 0'
	$global:FakeComeUp = @()
	$global:FakeAdapters = @((New-FakeCimAdapter 'Wi-Fi' 'Intel Wi-Fi 6E' 5 2 1 $true 9 16 $true $false))
	$run = Invoke-NetworkRestart
	Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" '1|Restart-NetAdapter Wi-Fi' 'Network restart: a disconnected Wi-Fi that stays disconnected is exit 1'
	Assert-Equal ($run.Log -match "'Wi-Fi' was disconnected before and is still not connected") $true 'Network restart: no adapter connected again has an information line'

	$global:FakeAdapters = @(
		(New-FakeCimAdapter 'Ethernet 2' 'Disabled NIC' 12 2 2 $false 14 0 $true $false)
		(New-FakeCimAdapter 'vEthernet (Default Switch)' 'Hyper-V Virtual Ethernet Adapter' 60 1 1 $false 0 0 $false $true)
		(New-FakeCimAdapter 'Bluetooth' 'Bluetooth Device (PAN)' 9 2 1 $true 10 0 $false $true))
	$global:FakeRoutes = @((New-FakeCimRoute '0.0.0.0/0' 60 '172.20.0.1'))
	$run = Invoke-NetworkRestart
	Assert-Equal "$($run.ExitCode)|$(@($script:calls).Count)" '1|0' 'Network restart: no physical adapter up or disconnected (disabled NIC, Hyper-V switch, Bluetooth) is exit 1, nothing restarted'

	$global:FakeAdapters = @((New-FakeCimAdapter 'Ethernet' 'Microsoft Hyper-V Network Adapter' 4 1 1 $false 0 0 $false $false))
	$global:FakeRoutes = @((New-FakeCimRoute '0.0.0.0/0' 4 '192.168.250.1'))
	$run = Invoke-NetworkRestart
	Assert-Equal "$($run.ExitCode)|$($script:calls -join ';')" '0|Restart-NetAdapter Ethernet' 'Network restart: virtual machine adapter with default route'
	$global:FakeAdapters = @((New-FakeCimAdapter 'Ethernet' 'Microsoft Hyper-V Network Adapter' 4 2 1 $true 0 0 $false $false))
	$run = Invoke-NetworkRestart
	Assert-Equal "$($run.ExitCode)|$(@($script:calls).Count)" '1|0' 'Network restart: virtual machine adapter that is not Up is kept'
	$global:FakeRoutes = @()
	$global:FakeAdapters = @((New-FakeCimAdapter 'Ethernet' 'Microsoft Hyper-V Network Adapter' 4 1 1 $false 0 0 $false $false))
	Assert-Equal (Invoke-NetworkRestart).ExitCode 1 'Network restart: no adapter is exit 1'
	$global:FakeCimFails = $true
	$run = Invoke-NetworkRestart
	Assert-Equal ($run.ExitCode -ne 0 -and @($script:calls).Count -eq 0) $true 'Network restart: unreadable adapters are an error and nothing is restarted'
	$global:FakeCimFails = $false

	# Restart: only the function is called, with a non-existent shutdown.exe; the script body never runs.
	. (Join-Path $scripts 'SelfX_Device_Restart.ps1')
	$restartText = [IO.File]::ReadAllText((Join-Path $scripts 'SelfX_Device_Restart.ps1'))
	Assert-Equal ($restartText.Contains('& $ShutdownExe /r /t $DelaySeconds /d p:4:1')) $true 'Restart: shutdown /r with delay and planned reason'
	Assert-Equal ($restartText -match '/l\b|/s\b|/p\b|/h\b|logoff|LockWorkStation') $false 'Restart: no sign-out, shutdown or hibernate'
	$dummy = Join-Path $sandbox 'does-not-exist\shutdown.exe'
	Assert-Equal (Test-Path -LiteralPath $dummy) $false 'Restart: dummy shutdown.exe does not exist'
	$failed = $false
	try { [void](Invoke-SelfXRestart -ShutdownExe $dummy -DelaySeconds 30) } catch { $failed = $_.Exception.Message -like 'shutdown.exe not found*' }
	Assert-Equal $failed $true 'Restart: missing shutdown.exe is reported'

	# App retry: reset of the cached error and the retry schedule of failed apps (registry mocked).
	. "$sources\HealthStatus.ps1"
	. (Join-Path $scripts 'SelfX_Apps_RetryInstall.ps1')
	$userKey = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\IntuneManagementExtension\Win32Apps\57f4b2f0-0ef4-4927-ab53-d91d54f4a5fd'
	$appId = '046f98d8-667e-4463-b776-d69d48a632d3'
	$script:removed = New-Object System.Collections.Generic.List[string]
	function Test-Path { param([string]$LiteralPath, $PathType) $true }
	function Remove-Item { param([string]$LiteralPath, [switch]$Recurse, [switch]$Force, $ErrorAction) $script:removed.Add($LiteralPath) }
	function Get-ChildItem { param([string]$LiteralPath, $ErrorAction) @([pscustomobject]@{ PSPath = "$LiteralPath\hash1" }, [pscustomobject]@{ PSPath = "$LiteralPath\hash2" }) }
	function Get-ItemProperty { param([string]$LiteralPath, $ErrorAction) if ($LiteralPath -like '*hash1') { [pscustomobject]@{ "$($appId)_1" = 'x' } } else { [pscustomobject]@{ 'ffffffff-0000-0000-0000-000000000000' = 'x' } } }
	$report = [pscustomobject]@{ Id = $appId; AppKey = "$userKey\$($appId)_7"; UserKey = $userKey }
	Assert-Equal (Reset-SelfXFailedApp -Report $report) 2 'App retry: app result and its retry schedule removed'
	Assert-Equal ($script:removed -join ';') "$userKey\$($appId)_7;$userKey\GRS\hash1" 'App retry: only the keys of the failed app'
	$outside = $false
	try { [void](Reset-SelfXFailedApp -Report ([pscustomobject]@{ Id = $appId; AppKey = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Other\$appId"; UserKey = $userKey })) } catch { $outside = $true }
	Assert-Equal $outside $true 'App retry: nothing outside the IME cache is deleted'
	# The keys must have exactly the form of the IME cache: a prefix, a suffix, another hive or a foreign user key is refused.
	$badKeys = @(
		@{ Name = 'path prefix before the cache path'; App = "Registry::HKEY_CURRENT_USER\Evil\$($userKey.Substring(10))\$($appId)_7"; User = "Registry::HKEY_CURRENT_USER\Evil\$($userKey.Substring(10))" },
		@{ Name = 'other hive'; App = "$($userKey -replace 'HKEY_LOCAL_MACHINE', 'HKEY_CURRENT_USER')\$($appId)_7"; User = ($userKey -replace 'HKEY_LOCAL_MACHINE', 'HKEY_CURRENT_USER') },
		@{ Name = 'app key deeper than the app'; App = "$userKey\$($appId)_7\Sub"; User = $userKey },
		@{ Name = 'app key with a suffix'; App = "$userKey\$($appId)_7x"; User = $userKey },
		@{ Name = 'app key of another user key'; App = "$userKey\$($appId)_7"; User = "$($userKey)00" },
		@{ Name = 'user key is the whole cache'; App = "$($userKey -replace '\\[^\\]+$', '')\$($appId)_7"; User = ($userKey -replace '\\[^\\]+$', '') },
		@{ Name = 'user key with an extra level'; App = "$userKey\GRS\$($appId)_7"; User = "$userKey\GRS" }
	)
	foreach ($bad in $badKeys) {
		$script:removed.Clear()
		$refused = $false
		try { [void](Reset-SelfXFailedApp -Report ([pscustomobject]@{ Id = $appId; AppKey = $bad.App; UserKey = $bad.User })) } catch { $refused = $true }
		Assert-Equal ($refused -and $script:removed.Count -eq 0) $true "App retry: refused and nothing deleted ($($bad.Name))"
	}
	$script:removed.Clear()
	Microsoft.PowerShell.Management\Remove-Item Function:\Test-Path, Function:\Remove-Item, Function:\Get-ChildItem, Function:\Get-ItemProperty

	# Retry of one app (SELFX_APP_ID from the service): only the entries of this app, only while it failed or its download stalled.
	$oneId = '0675cabb-3d3d-4c3f-abfd-349fb022d5cc'
	$otherId = 'ffffffff-0000-4000-8000-000000000000'
	$retryReports = @(
		[pscustomobject]@{ Id = $appId; State = 5000 }, [pscustomobject]@{ Id = $oneId.ToUpperInvariant(); State = 2000 },
		[pscustomobject]@{ Id = $oneId; State = 1000 }, [pscustomobject]@{ Id = $oneId; State = 3000 }, [pscustomobject]@{ Id = $otherId; State = 5001 })
	Assert-Equal ((Select-SelfXRetryReports -Reports $retryReports | ForEach-Object { $_.Id }) -join ',') "$appId,$otherId" 'App retry: without an app every failed entry is reset'
	$picked = @(Select-SelfXRetryReports -Reports $retryReports -AppId $oneId -States @([pscustomobject]@{ Id = $oneId; Problem = 'Stalled' }))
	Assert-Equal "$($picked.Count)|$($picked[0].State)" '1|2000' 'App retry of one app: only the entry of this app that is not installed and not "not applicable"'
	$picked = @(Select-SelfXRetryReports -Reports $retryReports -AppId $appId -States @([pscustomobject]@{ Id = $appId; Problem = 'Failed' }))
	Assert-Equal "$($picked.Count)|$($picked[0].Id)" "1|$appId" 'App retry of one app: a failed app'
	foreach ($case in @(
		@($oneId, @([pscustomobject]@{ Id = $oneId; Problem = '' }), 'neither failed nor stalled any more'),
		@($oneId, @(), 'not listed by the status row any more (installed, excluded or removed)'),
		@($oneId, @([pscustomobject]@{ Id = $oneId.ToUpperInvariant(); Problem = 'Stalled' }), 'listed with another spelling of the ID'),
		@('eeeeeeee-0000-4000-8000-000000000000', @([pscustomobject]@{ Id = 'eeeeeeee-0000-4000-8000-000000000000'; Problem = 'Failed' }), 'listed but without an entry in the cache'),
		@($otherId, @([pscustomobject]@{ Id = $appId; Problem = 'Failed' }), 'another app is failed'))) {
		Assert-Equal @(Select-SelfXRetryReports -Reports $retryReports -AppId $case[0] -States $case[1]).Count 0 "App retry of one app: nothing is reset when the app is $($case[2])"
	}
	$retryCode = Get-Content -LiteralPath (Join-Path $scripts 'SelfX_Apps_RetryInstall.ps1') -Raw
	Assert-Equal ($retryCode.Contains('$target = "$env:SELFX_APP_ID"') -and $retryCode.Contains("-cnotmatch '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'")) $true 'App retry of one app: the ID comes from SELFX_APP_ID and is checked again'
	Assert-Equal ($retryCode.IndexOf('exit 4') -gt 0 -and $retryCode.IndexOf('exit 4') -lt $retryCode.IndexOf('Restart-Service')) $true 'App retry of one app: no restart of the IME when nothing is reset (exit 4)'
	Assert-Equal ($retryCode -notmatch '(?m)^\s*\[CmdletBinding|(?m)^param\(') $true 'App retry: the script has no parameter'
	[xml]$healthConfig = Get-Content -LiteralPath (Join-Path $sources 'Health_Config.xml') -Raw
	$appsRemediation = $healthConfig.SelectSingleNode("/HealthConfig/Remediations/Remediation[@Script='SelfX_Apps_RetryInstall.ps1']")
	Assert-Equal "$($appsRemediation.OtherSessions)|$($appsRemediation.TerminalServer)" 'Block|Hide' 'App retry: OtherSessions Block (restart of the IME) and TerminalServer Hide'
	Assert-Equal $healthConfig.HealthConfig.Applications.StalledMinutes '120' 'App retry: the delivered StalledMinutes is 120'

	# App status: app id from the key <app id>_<revision> (not the user id), names from the IME logs, error codes.
	function Get-ChildItem { param([string]$LiteralPath, [switch]$Recurse, $ErrorAction, [switch]$File)
		if ($LiteralPath -like 'HKLM:*') {
			@([pscustomobject]@{ PSPath = 'app1'; Name = "HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\IntuneManagementExtension\Win32Apps\57f4b2f0-0ef4-4927-ab53-d91d54f4a5fd\$($appId)_7" }
			  [pscustomobject]@{ PSPath = 'app2'; Name = 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\IntuneManagementExtension\Win32Apps\57f4b2f0-0ef4-4927-ab53-d91d54f4a5fd\0675cabb-3d3d-4c3f-abfd-349fb022d5cc_2' }
			  [pscustomobject]@{ PSPath = 'app3'; Name = 'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\IntuneManagementExtension\Win32Apps\00000000-0000-0000-0000-000000000000\11111111-2222-3333-4444-555555555555_1' })
		} else { Microsoft.PowerShell.Management\Get-ChildItem @PSBoundParameters } }
	function Get-ItemProperty { param([string]$LiteralPath, $ErrorAction)
		switch ($LiteralPath) {
			'app1' { [pscustomobject]@{ EnforcementStateMessage = '{"EnforcementState":5000,"ErrorCode":-2016345060}' } }
			'app2' { [pscustomobject]@{ EnforcementStateMessage = '{"EnforcementState":1000,"ErrorCode":0}' } }
			'app3' { [pscustomobject]@{ EnforcementStateMessage = '{"EnforcementState":3000,"ErrorCode":null}' } }
		} }
	function Test-Path { param([string]$LiteralPath, $PathType) if ($LiteralPath -like 'HKLM:*') { return $true }; Microsoft.PowerShell.Management\Test-Path -LiteralPath $LiteralPath }
	$reports = @(Get-SelfXAppReports)
	Assert-Equal $reports[0].Id $appId 'App status: app id from <app id>_<revision>, not the user id'
	Assert-Equal $reports[0].UserKey 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\IntuneManagementExtension\Win32Apps\57f4b2f0-0ef4-4927-ab53-d91d54f4a5fd' 'App status: user key'
	Assert-Equal (Format-SelfXAppError -2016345060) '0x87D1041C' 'App status: error code in hex'
	$imeLogs = Join-Path $sandbox 'ImeLogs'
	New-SandboxFile (Join-Path $imeLogs 'AppWorkload.log')
	[IO.File]::WriteAllText((Join-Path $imeLogs 'AppWorkload.log'), "Get policies [{`"Id`":`"$appId`",`"Name`":`"Monitoring \`"Agent\`"`",`"Version`":7}]")
	$names = Get-SelfXImeAppNames -Ids @($appId) -LogFolder $imeLogs
	Assert-Equal $names[$appId] 'Monitoring "Agent"' 'App status: name from the IME log (JSON unescaped)'
	function Get-SelfXImeAppNames { param($Ids, $LogFolder) @{ $appId = 'Monitoring Agent'; '0675cabb-3d3d-4c3f-abfd-349fb022d5cc' = 'Vantage Service' } }
	[xml]$appConfig = '<Applications/>'
	$appHealth = Get-SelfXApplicationHealth -Configuration $appConfig.DocumentElement
	Assert-Equal $appHealth.Status 'Error' 'App status: failed app is an error'
	# R2-F: app1 lies in the key of a user account, so the row does not name it; app3 (not applicable) lies in the key of the device.
	Assert-Equal "$($reports[0].Scope)|$($reports[2].Scope)" 'User|Device' 'App status: scope of the key (user account, device)'
	Assert-Equal $appHealth.Detail '1 of 2 app(s) could not be installed: App of a user account (error 0x87D1041C).' 'App status: an app of a user account is not named in the detail (not applicable app not counted)'
	[xml]$appConfigMapped = "<Applications><Application Id=`"$appId`" Name=`"Monitoring Agent`"/></Applications>"
	Assert-Equal (Get-SelfXApplicationHealth -Configuration $appConfigMapped.DocumentElement).Detail '1 of 2 app(s) could not be installed: Monitoring Agent (error 0x87D1041C).' 'App status: an app that Health_Config.xml names keeps the name, with error code'
	Microsoft.PowerShell.Management\Remove-Item Function:\Get-ChildItem, Function:\Get-ItemProperty, Function:\Test-Path, Function:\Get-SelfXImeAppNames

	#------------------------------------------------------------------------------------------------
	# Secure Boot from the registry (SelfXDeviceSecurity.ps1): the SecureBoot module is not used
	function global:Confirm-SecureBootUEFI { throw 'Confirm-SecureBootUEFI is not allowed (use SelfXDeviceSecurity.ps1)' }
	. (Join-Path $sources 'SelfXDeviceSecurity.ps1')
	function Test-Path { param([string]$LiteralPath) $script:sbKey }
	function Get-ItemProperty { param([string]$LiteralPath, $ErrorAction) $script:sbValues }
	$script:sbKey = $true; $script:sbValues = [pscustomobject]@{ UEFISecureBootEnabled = 1 }
	Assert-Equal (Get-SelfXSecureBootEnabled -Path 'HKLM:\x') $true 'Secure Boot: 1 is on'
	$script:sbValues = [pscustomobject]@{ UEFISecureBootEnabled = 0 }
	Assert-Equal (Get-SelfXSecureBootEnabled -Path 'HKLM:\x') $false 'Secure Boot: 0 is off'
	foreach ($case in @(@{ Key = $false; Values = $null }, @{ Key = $true; Values = [pscustomobject]@{ PolicyVersion = 1 } })) {
		$script:sbKey = $case.Key; $script:sbValues = $case.Values
		$thrown = ''
		try { $null = Get-SelfXSecureBootEnabled -Path 'HKLM:\x' } catch { $thrown = $_.Exception.GetType().Name }
		Assert-Equal $thrown 'PlatformNotSupportedException' 'Secure Boot: missing key or value means legacy BIOS (PlatformNotSupportedException)'
	}
	# Secure Boot certificates of 2023: the values that Windows writes below SecureBoot\Servicing (a REG_DWORD arrives as UInt32).
	$script:sbKey = $true
	foreach ($case in @(
		@([pscustomobject]@{ UEFICA2023Status = 'Updated' }, 'Updated/0/0', 'renewed, no error value'),
		@([pscustomobject]@{ UEFICA2023Status = 'NotStarted'; UEFICA2023Error = [uint32]0 }, 'NotStarted/0/0', 'not started'),
		@([pscustomobject]@{ UEFICA2023Status = 'inprogress'; UEFICA2023Error = [uint32]2147942402; UEFICA2023ErrorEvent = [uint32]1795 }, 'InProgress/2147942402/1795', 'an error as UInt32, fixed spelling of the state'),
		@([pscustomobject]@{ UEFICA2023Status = 'C:\Users\x'; UEFICA2023Error = 'text' }, '/0/0', 'an unknown state and a text as error are not passed on'),
		@([pscustomobject]@{ WindowsUEFICA2023Capable = 2 }, '/0/0', 'without UEFICA2023Status there is no state (WindowsUEFICA2023Capable does not count)'))) {
		$script:sbValues = $case[0]
		$sbState = Get-SelfXSecureBootCertificateState -Path 'HKLM:\x'
		Assert-Equal "$($sbState.Status)/$($sbState.Error)/$($sbState.ErrorEvent)" $case[1] "Secure Boot certificates: $($case[2])"
	}
	$script:sbKey = $false; $script:sbValues = $null
	Assert-Equal "[$((Get-SelfXSecureBootCertificateState -Path 'HKLM:\x').Status)]" '[]' 'Secure Boot certificates: missing key gives no state'
	Microsoft.PowerShell.Management\Remove-Item Function:\Test-Path, Function:\Get-ItemProperty

	#------------------------------------------------------------------------------------------------
	# BitLocker and TPM through CIM (SelfXDeviceSecurity.ps1): the BitLocker and TPM cmdlets are not used (values measured on a device)
	function global:Get-BitLockerVolume { throw 'Get-BitLockerVolume is not allowed (use SelfXDeviceSecurity.ps1)' }
	function global:Get-Tpm { throw 'Get-Tpm is not allowed (use SelfXDeviceSecurity.ps1)' }
	$global:FakeVolumes = @(
		[pscustomobject]@{ DriveLetter = 'C:'; VolumeType = 0; ProtectionStatus = 1; ConversionStatus = 1 },
		[pscustomobject]@{ DriveLetter = 'D:'; VolumeType = 1; ProtectionStatus = 0; ConversionStatus = 0 },
		[pscustomobject]@{ DriveLetter = 'E:'; VolumeType = 2; ProtectionStatus = 2; ConversionStatus = 2 })
	$bl = @(Get-SelfXBitLockerVolumes)
	Assert-Equal (($bl | ForEach-Object { "$($_.MountPoint)/$($_.VolumeType)/$($_.ProtectionStatus)/$($_.VolumeStatus)" }) -join ';') 'C:/OperatingSystem/On/FullyEncrypted;D:/FixedData/Off/FullyDecrypted;E:/Removable/Unknown/EncryptionInProgress' 'BitLocker: CIM values mapped like Get-BitLockerVolume'
	$global:FakeVolumes = @([pscustomobject]@{ DriveLetter = 'C:'; VolumeType = 9; ProtectionStatus = 7; ConversionStatus = $null })
	$bl = @(Get-SelfXBitLockerVolumes)
	Assert-Equal "$($bl[0].VolumeType)|$($null -eq $bl[0].ProtectionStatus)|$($null -eq $bl[0].VolumeStatus)" 'Unknown|True|True' 'BitLocker: unknown CIM values stay unknown (no guess)'
	$global:FakeCimFails = $true
	$thrown = ''
	try { $null = @(Get-SelfXBitLockerVolumes) } catch { $thrown = $_.Exception.Message }
	Assert-Equal $thrown 'Mock CIM denied' 'BitLocker: an unreadable class throws (callers show unknown)'
	$global:FakeCimFails = $false
	$global:FakeTpm = [pscustomobject]@{ IsEnabled_InitialValue = $true; IsActivated_InitialValue = $true; IsOwned_InitialValue = $true }
	Assert-Equal "$((Get-SelfXTpmStatus).TpmPresent)/$((Get-SelfXTpmStatus).TpmReady)" 'True/True' 'TPM: present and ready'
	$global:FakeTpm = [pscustomobject]@{ IsEnabled_InitialValue = $true; IsActivated_InitialValue = $false; IsOwned_InitialValue = $true }
	Assert-Equal "$((Get-SelfXTpmStatus).TpmPresent)/$((Get-SelfXTpmStatus).TpmReady)" 'True/False' 'TPM: not activated is not ready'
	$global:FakeTpm = $null
	Assert-Equal "$((Get-SelfXTpmStatus).TpmPresent)/$((Get-SelfXTpmStatus).TpmReady)" 'False/False' 'TPM: no instance means not present'

	#------------------------------------------------------------------------------------------------
	# Read-only scripts, run for real in a child process (sandbox ProgramData for their logs)
	#------------------------------------------------------------------------------------------------
	$powershell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
	[void][IO.Directory]::CreateDirectory((Join-Path $env:ProgramData 'SelfXService\Logs'))
	$output = @(& $powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $sources 'HealthChecks\Check-Compliance.ps1') 2>&1)
	Assert-Equal ($LASTEXITCODE -in 0, 1) $true 'Check-Compliance runs (exit 0 or 1)'
	Assert-Equal ("$($output[-1])" -match '^(Not met|Local compliance criteria met):') $true 'Check-Compliance: result is the last output line'
	Assert-Equal ((Get-SandboxLog 'Check-Compliance') -match '(Not met|criteria met)') $true 'Check-Compliance: result logged'

	# B23: Check-Compliance.ps1 writes the causes of the criteria that are not met as one line "SELFX-CAUSES: <ids>" before the result line
	# (HealthStatus.ps1 reads it; a criterion that cannot be read is the id Unreadable). Run in a child process with the system probes
	# replaced by stubs: the real device is not looked at.
	$b23Dir = Join-Path ([IO.Path]::GetTempPath()) ('SelfXCompliance-' + [guid]::NewGuid().ToString('N'))
	try {
		[void][IO.Directory]::CreateDirectory((Join-Path $b23Dir 'HealthChecks'))
		Copy-Item -LiteralPath (Join-Path $sources 'HealthChecks\Check-Compliance.ps1') -Destination (Join-Path $b23Dir 'HealthChecks\Check-Compliance.ps1')
		[IO.File]::WriteAllText((Join-Path $b23Dir 'SelfXDeviceSecurity.ps1'), @'
function Get-SelfXBitLockerVolumes { if ($env:B23_UNREADABLE -eq 'BitLocker') { throw 'Stub denied' }; [pscustomobject]@{ MountPoint = $env:SystemDrive; ProtectionStatus = $(if ($env:B23_FAIL -match 'BitLocker') { 'Off' } else { 'On' }) } }
function Get-SelfXSecureBootEnabled { $env:B23_FAIL -notmatch 'SecureBoot' }
function Get-SelfXTpmStatus { [pscustomobject]@{ TpmPresent = $true; TpmReady = ($env:B23_FAIL -notmatch 'Tpm') } }
'@)
		[IO.File]::WriteAllText((Join-Path $b23Dir 'SelfXDefender.ps1'), @'
function Get-SelfXDefenderStatus {
	if ($env:B23_UNREADABLE -eq 'Defender') { throw 'Stub denied' }
	$off = $env:B23_FAIL -match 'Defender,|Defender$'
	[pscustomobject]@{ AMServiceEnabled = -not $off; AntivirusEnabled = -not $off; AntispywareEnabled = -not $off; RealTimeProtectionEnabled = -not $off
		DefenderSignaturesOutOfDate = [bool]($env:B23_FAIL -match 'Signatures'); AntivirusSignatureAge = 9 }
}
'@)
		[IO.File]::WriteAllText((Join-Path $b23Dir 'Run.ps1'), @'
function Get-ChildItem { param($LiteralPath, $ErrorAction)
	if ($env:B23_FAIL -match 'Enrollment') { return @() }
	[pscustomobject]@{ PSPath = 'Stub\Enrollment' } }
function Get-ItemProperty { param($LiteralPath, $ErrorAction) [pscustomobject]@{ ProviderID = 'MS DM Server'; EnrollmentState = 1 } }
function Get-NetFirewallProfile { param($PolicyStore, $ErrorAction)
	[pscustomobject]@{ Name = 'Domain'; Enabled = ($env:B23_FAIL -notmatch 'Firewall') } }
# Called (not dot-sourced): an exit of the dot-sourced script would end only that script and the process would report 0.
& (Join-Path $PSScriptRoot 'HealthChecks\Check-Compliance.ps1')
exit $LASTEXITCODE
'@)
		$runCompliance = {
			param([string]$Fail, [string]$Unreadable = '')
			$env:B23_FAIL = $Fail; $env:B23_UNREADABLE = $Unreadable
			try { $lines = @(& $powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $b23Dir 'Run.ps1') 2>&1 | ForEach-Object { "$_" }) }
			finally { $env:B23_FAIL = ''; $env:B23_UNREADABLE = '' }
			[pscustomobject]@{ Code = $LASTEXITCODE; Lines = $lines }
		}
		$cases = @(
			@('', '', 0, $null, 'every criterion met'),
			@('Enrollment', '', 1, 'Enrollment', 'not enrolled'),
			@('BitLocker', '', 1, 'BitLocker', 'BitLocker off'),
			@('SecureBoot', '', 1, 'SecureBoot', 'Secure Boot off'),
			@('Tpm', '', 1, 'Tpm', 'TPM not ready'),
			@('Firewall', '', 1, 'Firewall', 'firewall off'),
			@('Defender', '', 1, 'Defender', 'Defender off'),
			@('Signatures', '', 1, 'Signatures', 'signatures out of date'),
			@('Enrollment,BitLocker', '', 1, 'Enrollment,BitLocker', 'not enrolled and BitLocker off (the finding B23)'),
			@('Signatures,Enrollment', '', 1, 'Enrollment,Signatures', 'several causes: fixed order, not the order of the text'),
			@('Enrollment,BitLocker,SecureBoot,Tpm,Firewall,Defender,Signatures', '', 1, 'Enrollment,BitLocker,SecureBoot,Tpm,Firewall,Defender,Signatures', 'every cause'),
			@('', 'BitLocker', 1, 'Unreadable', 'BitLocker cannot be read: Unreadable, not BitLocker'),
			@('', 'Defender', 1, 'Unreadable', 'Defender cannot be read: Unreadable'),
			@('Signatures', 'BitLocker', 1, 'Signatures,Unreadable', 'signatures and an unreadable criterion'))
		foreach ($case in $cases) {
			$run = & $runCompliance $case[0] $case[1]
			$marker = @($run.Lines | Where-Object { $_ -match '^SELFX-CAUSES: ' })
			Assert-Equal $run.Code $case[2] "B23 Check-Compliance ($($case[4])): exit code"
			if ($null -eq $case[3]) {
				Assert-Equal $marker.Count 0 "B23 Check-Compliance ($($case[4])): no marker line"
				Assert-Equal ("$($run.Lines[-1])" -match '^Local compliance criteria met: ') $true "B23 Check-Compliance ($($case[4])): result line"
			} else {
				Assert-Equal $marker.Count 1 "B23 Check-Compliance ($($case[4])): one marker line"
				Assert-Equal ($marker[0] -replace '^SELFX-CAUSES: ', '') $case[3] "B23 Check-Compliance ($($case[4])): the causes"
				Assert-Equal ($run.Lines.IndexOf($marker[0]) -lt ($run.Lines.Count - 1)) $true "B23 Check-Compliance ($($case[4])): the marker line comes before the result line"
				Assert-Equal ("$($run.Lines[-1])" -match '^Not met: .*Status in Intune: see Company Portal\.$') $true "B23 Check-Compliance ($($case[4])): the result line is last and unchanged"
			}
		}
	} finally {
		if ([IO.Directory]::Exists($b23Dir)) { [IO.Directory]::Delete($b23Dir, $true) }
	}

	# With SelfX installed, Detection.ps1 reports "installed" and reads ProgramFiles itself (no parameter): the check is skipped
	# and shown as such, the other checks run. Not installed (CI): the check stays active.
	if (Test-Path -LiteralPath (Join-Path $SelfXInstallFolder 'App\SelfXService.exe')) {
		Write-Output 'Detection: übersprungen (installiert)'
	} else {
		$output = @(& $powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'Detection.ps1') 2>&1)
		# "Not detected" is exit code 0 without output (Intune and Configuration Manager read that as "not installed").
		Assert-Equal "$LASTEXITCODE|$(@($output).Count)" '0|0' 'Detection: not installed here, exit 0 without output'
		# F3: the detection writes its log only while the install folder exists (before the first installation nothing is written).
		# The child reads ProgramFiles itself (Windows sets it for every new process), so the real folder decides, not the parameter.
		$expectLog = Test-Path -LiteralPath (Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'SelfXService') -PathType Container
		Assert-Equal ([bool]((Get-SandboxLog 'Detection') -match 'SelfX \d+\.\d+\.\d+: not detected')) $expectLog "Detection: result logged only with the install folder ($expectLog)"
	}

	$cache = Join-Path $sandbox 'Health.json'
	$json = (& $powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $sources 'HealthStatus.ps1') -Collect -OnlyId Disk -CacheFile $cache 2>&1) -join ''
	$parsed = ConvertFrom-Json $json
	Assert-Equal (@($parsed)[0].Id) 'Disk' 'HealthStatus -Collect: stdout is still pure JSON with logging'
	Assert-Equal ((Get-SandboxLog 'HealthStatus') -match 'Health check Disk finished') $true 'HealthStatus: run logged'

	# Logs of the scripts: user actions fall back to LOCALAPPDATA without the installed Logs\Users folder; an
	# elevated test run (for example a CI runner) logs to ProgramData\SelfXService\Logs. Both are inside the sandbox.
	Assert-Equal (@(Get-ChildItem -LiteralPath $sandbox -Recurse -File -Filter '*.log' -ErrorAction SilentlyContinue).Count -ge 10) $true 'Logs of the user actions written'
} finally {
	foreach ($key in $saved.Keys) { Set-Item -Path "Env:$key" -Value $saved[$key] }
	Microsoft.PowerShell.Management\Remove-Item -LiteralPath $sandbox -Recurse -Force -ErrorAction SilentlyContinue
}
if ($script:unused.Count) { Write-Output "Note: not used by the catalog or Health_Config (available for administrators): $($script:unused -join ', ')" }
Write-Output "PASS: $script:assertions assertions. All commands with effects mocked; files only in a temporary sandbox."
