<#
.SYNOPSIS
    Test the action "The printer does not print" (SelfX_Printer_ClearQueue.ps1, D_Device_PrinterQueue) without touching a service, a
    registry value or the spool folder of this device.
.DESCRIPTION
    The functions of the script are loaded from its source and run with a simulated service control manager (states, hanging stop,
    failing start, dependent services), simulated spool folders and a simulated delete helper. Checked are:
      the normal run, an empty queue, the service stopped, disabled (also while it runs), missing, a stop that hangs (also one that ends
      late), a start that fails, a helper that fails, cannot be started or leaves files, another spool folder of Windows or of a printer,
      unreadable spool folders, dependent services (order, failing stop and start), that nothing is deleted unless the service is
      stopped and that the service is started again after every failure;
      the log (states and numbers only, no names); fixed rules of the source (no parameter, no own deletion, no hard end of a process, no
      change of the start type); the catalogue entry, its time limit and its texts.
    The deletion itself (links, sub folders, other files, files in use) is tested in Test-SafeDelete.ps1 with the built helper.
.NOTES
    Name    : Test-PrinterQueue.ps1
    Package : SelfX Service
    Context : Developer / CI (PowerShell 7)
    Version : 3.1.3

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.3    2026-12-08  fubu2k               Initial version
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, [string]$Message) {
	$script:checks++
	if ("$Actual" -cne "$Expected") { $script:errors.Add("$Message (expected '$Expected', found '$Actual')") }
}
function Assert-True([bool]$Condition, [string]$Message) { Assert-Equal $Condition $true $Message }

$sources = Join-Path $PSScriptRoot 'Sources'
$path = Join-Path $sources 'Scripts_to_run\SelfX_Printer_ClearQueue.ps1'
$text = [IO.File]::ReadAllText($path)
$tokens = $null; $parseErrors = $null
$ast = [Management.Automation.Language.Parser]::ParseInput($text, [ref]$tokens, [ref]$parseErrors)
Assert-Equal @($parseErrors).Count 0 'The script parses'
# The types of the service control manager (System.ServiceProcess) are loaded with the first Get-Service.
$null = @(Get-Service -Name 'RpcSs' -ErrorAction SilentlyContinue)

#------------------------------------------------------------------------------------------------
# Rules of the source (without comments: they name what is not done)
#------------------------------------------------------------------------------------------------
$code = (@($tokens | Where-Object { $_.Kind -ne 'Comment' } | ForEach-Object { $_.Text })) -join ' '
Assert-True ($null -eq $ast.ParamBlock) 'Source: the script has no parameters'
Assert-True ($code -notmatch '(?i)\$args|\$env:|SELFX_CALLER|Invoke-Expression|\biex\b') 'Source: nothing from the caller or the environment'
Assert-True ($code -notmatch '(?i)Remove-Item|\.Delete\(|\[IO\.File\]::|\[IO\.Directory\]::|Get-Content|ReadAll|OpenRead|Get-ChildItem') 'Source: no own deletion, no listing and no reading of job files'
Assert-True ($code -notmatch '(?i)Stop-Process|taskkill|spoolsv|Set-Service|sc\.exe|net\.exe|Set-ItemProperty|New-ItemProperty|SetValue|Start-Process|Restart-Computer|-Force\b') 'Source: no hard end of a process, no change of the start type, no registry write, no -Force'
Assert-Equal ([regex]::Matches($code, 'Stop-Service').Count) 1 'Source: one Stop-Service'
Assert-True ($text.Contains('Stop-Service -Name $name -NoWait -ErrorAction Stop')) 'Source: the stop does not wait without a limit'
Assert-True ([regex]::Matches($text, '\.Kill\(').Count -eq 1 -and $text.Contains('$process.Kill()') -and [regex]::Matches($text, 'Process\]::').Count -eq 1) 'Source: the only process that can be ended is the delete helper that the script started itself'
Assert-True ([regex]::Matches($text, 'ArgumentList\.Add\(').Count -eq 1 -and $text.Contains("`$start.ArgumentList.Add('/cleanspool')")) 'Source: the helper gets the one fixed argument'
Assert-True ($text.Contains("param([string]`$Helper = (Join-Path (Split-Path -Parent `$PSScriptRoot) 'SelfXService.exe'))") -and ($text.Contains('$run = Invoke-SelfXPrinterSpoolHelper' + "`n") -or $text.Contains('$run = Invoke-SelfXPrinterSpoolHelper' + "`r`n"))) 'Source: the helper is the program of the installation (private copy)'
Assert-True ($text -notmatch '(?m)^[^#\r\n]*Write-SelfXLog[^\r\n]*Exception\.Message') 'Source: of an error only its type is logged'

#------------------------------------------------------------------------------------------------
# Functions with simulated services, folders and helper
#------------------------------------------------------------------------------------------------
$functions = @($ast.FindAll({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Parent.Parent -eq $ast }, $false))
foreach ($definition in $functions) { . ([scriptblock]::Create($definition.Extent.Text)) }
foreach ($assignment in @($ast.EndBlock.Statements | Where-Object { $_ -is [Management.Automation.Language.AssignmentStatementAst] -and $_.Left.Extent.Text -like '$script:SelfXPrinter*' })) { . ([scriptblock]::Create($assignment.Extent.Text)) }

$world = $global:PrinterWorld = @{ Services = @{}; Calls = (New-Object System.Collections.Generic.List[string]); Log = (New-Object System.Collections.Generic.List[string]) }
function New-FakeService([string]$Name, [string]$Status = 'Running', [string]$StartType = 'Automatic', [string[]]$Dependent = @()) {
	$service = [pscustomobject]@{ Name = $Name; Status = $Status; StartType = $StartType; Dependent = $Dependent; StopHangs = $false; StopFails = $false; StopsLate = $false; StartFails = $false; StartHangs = $false; StartedByOther = $false }
	$service | Add-Member ScriptProperty DependentServices { @($this.Dependent | ForEach-Object { $global:PrinterWorld.Services[$_] }) }
	$service | Add-Member ScriptMethod Refresh { }
	$service | Add-Member ScriptMethod Start {
		$global:PrinterWorld.Calls.Add("Start $($this.Name)")
		if ($this.StartedByOther) { $this.Status = 'Running'; throw [InvalidOperationException]::new('already running SECRET') }
		if ($this.StartFails) { throw [InvalidOperationException]::new('cannot start SECRET') }
		$this.Status = $(if ($this.StartHangs) { 'StartPending' } else { 'Running' })
	}
	$service | Add-Member ScriptMethod WaitForStatus {
		param($State, $Limit)
		if ($Limit -isnot [TimeSpan] -or $Limit.TotalSeconds -gt 90) { throw 'A wait without a limit of at most 90 seconds.' }
		# The second wait for the stop: a slow service has ended in the meantime.
		if ("$State" -eq 'Stopped' -and $this.Status -eq 'StopPending') { if ($this.StopsLate -and $Limit.TotalSeconds -le 30) { $this.Status = 'Stopped' } }
		if ("$State" -ne $this.Status) { throw [System.ServiceProcess.TimeoutException]::new('Time out has expired SECRET') }
	}
	$global:PrinterWorld.Services[$Name] = $service
}
function Get-Service {
	[CmdletBinding()] param([string]$Name)
	$service = $global:PrinterWorld.Services[$Name]
	if ($null -eq $service -and "$ErrorActionPreference" -eq 'Stop') { throw [InvalidOperationException]::new('missing') }
	return $service
}
function Stop-Service {
	[CmdletBinding()] param([string]$Name, [switch]$NoWait)
	$service = $global:PrinterWorld.Services[$Name]
	$global:PrinterWorld.Calls.Add("Stop $Name")
	if (-not $NoWait) { throw 'Stop-Service without -NoWait.' }
	if (@($service.DependentServices | Where-Object { $_.Status -ne 'Stopped' }).Count) { throw [InvalidOperationException]::new('dependent services run') }
	if ($service.StopFails) { throw [InvalidOperationException]::new('cannot stop SECRET') }
	$service.Status = $(if ($service.StopHangs) { 'StopPending' } else { 'Stopped' })
}
function Write-SelfXLog { param($Message, $Level) $global:PrinterWorld.Log.Add("$Level|$Message") }
$realHelper = ${function:Invoke-SelfXPrinterSpoolHelper}
function Invoke-SelfXPrinterSpoolHelper {
	$global:PrinterWorld.Calls.Add("Helper while $($global:PrinterWorld.Services['Spooler'].Status)")
	if ($global:PrinterWorld.HelperThrows) { throw [IO.FileNotFoundException]::new('C:\SECRET\helper.exe') }
	return $global:PrinterWorld.Helper
}
$realFolders = ${function:Get-SelfXPrinterSpoolFolder}
function Get-SelfXPrinterSpoolFolder { if ($global:PrinterWorld.FoldersThrow) { throw [Security.SecurityException]::new('\\SECRETSERVER\x') }; return $global:PrinterWorld.Folders }
$defaultFolder = [IO.Path]::Combine([Environment]::SystemDirectory, 'spool', 'PRINTERS')
function Reset-World {
	$world.Services.Clear(); $world.Calls.Clear(); $world.Log.Clear()
	New-FakeService 'Spooler'
	$world.Folders = @($defaultFolder); $world.FoldersThrow = $false; $world.HelperThrows = $false
	$world.Helper = [pscustomobject]@{ ExitCode = 0; Output = @('SELFX-CLEANSPOOL-OK removed=4 failed=0 skipped=0') }
}
$spooler = { $world.Services['Spooler'] }
function Test-Run([string]$Case, [int]$ExitCode, [string]$Calls, [string]$Status = 'Running') {
	$result = @(Invoke-SelfXPrinterQueueClear)
	Assert-Equal ($result -join ',') $ExitCode "${Case}: exit code (one value)"
	Assert-Equal ($world.Calls -join ';') $Calls "${Case}: steps"
	if ($world.Services.ContainsKey('Spooler')) { Assert-Equal (& $spooler).Status $Status "${Case}: state of the service afterwards" }
	$log = $world.Log -join "`n"
	Assert-True ($log -notmatch 'SECRET|\\|\.SPL|\.SHD') "${Case}: the log names no path, file, server or error text ($log)"
}
$full = 'Stop Spooler;Helper while Stopped;Start Spooler'

Reset-World
Test-Run 'Normal run' 0 $full
Assert-True (($world.Log -join "`n") -match 'Spooler before: Running, start type Automatic\.' -and ($world.Log -join "`n") -match 'Job files deleted: 4; not deleted \(in use or no time left\): 0;' -and ($world.Log -join "`n") -match 'Spooler after: Running\.') 'Normal run: state before and after and the number of files are logged'
Reset-World; $world.Helper.Output = @('SELFX-CLEANSPOOL-OK removed=0 failed=0 skipped=0')
Test-Run 'Empty queue' 0 $full
Reset-World; (& $spooler).Status = 'Stopped'; (& $spooler).StartType = 'Manual'
Test-Run 'Service stopped' 0 'Helper while Stopped;Start Spooler'
Assert-Equal (& $spooler).StartType 'Manual' 'Service stopped: the start type stays'
foreach ($state in 'Stopped', 'Running') {
	Reset-World; (& $spooler).StartType = 'Disabled'; (& $spooler).Status = $state
	Test-Run "Service disabled ($state)" 10 '' $state
}
Reset-World; $world.Services.Clear()
Test-Run 'Service missing' 11 ''

# Stop: nothing is deleted unless the service stands still; it is never ended by force.
Reset-World; (& $spooler).StopHangs = $true
Test-Run 'Stop hangs' 22 'Stop Spooler' 'StopPending'
Assert-True (($world.Log -join "`n") -match 'could not be stopped within 60 seconds \(.*TimeoutException\); nothing was deleted') 'Stop hangs: logged as an error'
Reset-World; (& $spooler).StopHangs = $true; (& $spooler).StopsLate = $true
# The first wait has 60 seconds left (a little less): only the second one (30 seconds) sees the late end.
Test-Run 'Stop ends late' 20 'Stop Spooler;Start Spooler'
Reset-World; (& $spooler).StopFails = $true
Test-Run 'Stop refused' 20 'Stop Spooler'

# Deletion fails: the service runs again in every case.
Reset-World; $world.HelperThrows = $true
Test-Run 'Helper cannot be started' 21 $full
Reset-World; $world.Helper = [pscustomobject]@{ ExitCode = 1; Output = @('SELFX-CLEANSPOOL-ERROR: the folder is not a real folder.') }
Test-Run 'Junction instead of PRINTERS' 21 $full
Assert-True (($world.Log -join "`n") -match 'No job file was deleted: .* exit code 1\. SELFX-CLEANSPOOL-ERROR: the folder is not a real folder\.') 'Junction instead of PRINTERS: the reason is logged'
Reset-World; $world.Helper.Output = @('SELFX-CLEANSPOOL-OK removed=3 failed=1 skipped=2')
Test-Run 'File in use' 21 $full
foreach ($bad in 'noise', 'SELFX-CLEANSPOOL-OK removed=x failed=0 skipped=0', 'x SELFX-CLEANSPOOL-OK removed=1 failed=0 skipped=0', "SELFX-CLEANSPOOL-OK removed=1 failed=0 skipped=0`n", '') {
	Reset-World; $world.Helper.Output = @($bad)
	Test-Run "Unknown output '$($bad.Trim())'" 21 $full
}
Reset-World; $world.Helper.ExitCode = 3
Test-Run 'Result line with an error code' 21 $full

# Start.
Reset-World; (& $spooler).StartFails = $true
Test-Run 'Start fails' 22 $full 'Stopped'
Reset-World; (& $spooler).StartHangs = $true
Test-Run 'Start hangs' 22 $full 'StartPending'
Reset-World; (& $spooler).StartedByOther = $true
Test-Run 'Started by another program meanwhile' 0 $full
Reset-World; $world.HelperThrows = $true; (& $spooler).StartFails = $true
Test-Run 'Deletion and start fail' 22 $full 'Stopped'
# Disabled while the action runs: it is not started any more.
Reset-World
function Invoke-SelfXPrinterSpoolHelper { $global:PrinterWorld.Calls.Add('Helper'); $global:PrinterWorld.Services['Spooler'].StartType = 'Disabled'; return $global:PrinterWorld.Helper }
Test-Run 'Disabled meanwhile' 22 'Stop Spooler;Helper' 'Stopped'
function Invoke-SelfXPrinterSpoolHelper {
	$global:PrinterWorld.Calls.Add("Helper while $($global:PrinterWorld.Services['Spooler'].Status)")
	return $global:PrinterWorld.Helper
}

# Another spool folder: only a restart.
foreach ($folders in @(, @('D:\Spool')), @(, @($defaultFolder, 'D:\Spool')), @(, @($defaultFolder, '\\SECRETSERVER\spool')), @(, @("$defaultFolder\..\PRINTERS")), @(, @("$defaultFolder\Sub"))) {
	Reset-World; $world.Folders = $folders[0]
	Test-Run "Other spool folder ($(@($folders[0]).Count), $(@($folders[0])[-1]))" 12 'Stop Spooler;Start Spooler'
}
Reset-World; $world.FoldersThrow = $true
Test-Run 'Spool folders unreadable' 12 'Stop Spooler;Start Spooler'
foreach ($same in @(, @()), @(, @($defaultFolder.ToUpperInvariant())), @(, @("$defaultFolder\")), @(, @('%SystemRoot%\System32\spool\PRINTERS', $defaultFolder.ToLowerInvariant()))) {
	Reset-World; $world.Folders = $same[0]
	Test-Run "Default spool folder ($(@($same[0]) -join ','))" 0 $full
}

# Services that depend on Spooler: stopped before it, started after it in the reverse order; one that stood still stays so.
function Reset-DependentWorld {
	Reset-World; $world.Services.Clear()
	New-FakeService 'DepA'; New-FakeService 'DepB'; New-FakeService 'DepIdle' 'Stopped' 'Manual'
	New-FakeService 'Spooler' 'Running' 'Automatic' @('DepB', 'DepIdle', 'DepA')
}
Reset-DependentWorld
Test-Run 'Dependent services' 0 'Stop DepB;Stop DepA;Stop Spooler;Helper while Stopped;Start Spooler;Start DepA;Start DepB'
Assert-Equal "$($world.Services['DepA'].Status)/$($world.Services['DepB'].Status)/$($world.Services['DepIdle'].Status)" 'Running/Running/Stopped' 'Dependent services: as before'
Assert-True (($world.Log -join "`n") -notmatch 'DepA|DepB') 'Dependent services: only their number is logged'
Reset-DependentWorld; $world.Services['DepA'].StopHangs = $true; $world.Services['DepA'].StopsLate = $false
$result = Invoke-SelfXPrinterQueueClear
Assert-True ($result -in 20, 22 -and -not ($world.Calls -match '^Helper|^Stop Spooler') -and (& $spooler).Status -eq 'Running' -and $world.Services['DepB'].Status -eq 'Running') "Dependent service does not stop: Spooler is not touched, nothing is deleted, the others run again ($result; $($world.Calls -join ';'))"
Reset-DependentWorld; $world.Services['DepA'].StopHangs = $true; $world.Services['DepA'].StopsLate = $true
Test-Run 'Dependent service stops late' 20 'Stop DepB;Stop DepA;Start DepA;Start DepB'
Assert-Equal "$($world.Services['DepA'].Status)/$($world.Services['DepB'].Status)" 'Running/Running' 'Dependent service stops late: it is started again'
Reset-DependentWorld; $world.Services['DepA'].StartFails = $true
Test-Run 'Dependent service does not start' 22 'Stop DepB;Stop DepA;Stop Spooler;Helper while Stopped;Start Spooler;Start DepA;Start DepB'
Assert-Equal $world.Services['DepB'].Status 'Running' 'Dependent service does not start: the next one is started nevertheless'

# No time left: no further service is stopped or started, because one such call can block for 30 seconds. Spooler has its own limit.
Reset-DependentWorld; $script:SelfXPrinterDependentStartSeconds = 0
Test-Run 'No time left for the dependent services' 22 'Stop DepB;Stop DepA;Stop Spooler;Helper while Stopped;Start Spooler'
Assert-Equal @($world.Log | Where-Object { $_ -match 'did not start again \(TimeoutException\)' }).Count 2 'No time left for the dependent services: logged for each of them'
$script:SelfXPrinterDependentStartSeconds = 60
Reset-DependentWorld; $script:SelfXPrinterStopSeconds = 0
Test-Run 'No time left for the stop' 20 ''
$script:SelfXPrinterStopSeconds = 60

# A running dependent service that is disabled could not be started again: nothing is stopped.
Reset-DependentWorld; $world.Services['DepA'].StartType = 'Disabled'
Test-Run 'Disabled dependent service' 20 ''

# The real start of the helper with a harmless program of Windows: one that ends at once and one that waits (the limit ends it).
Reset-World
$ends = & $realHelper -Helper (Join-Path ([Environment]::SystemDirectory) 'where.exe')
Assert-True ($ends.ExitCode -is [int] -and $ends.ExitCode -ne 0) "Helper: the exit code of the program is returned ($($ends.ExitCode))"
$limit = $script:SelfXPrinterHelperSeconds
$script:SelfXPrinterHelperSeconds = 0
$thrown = ''
try { $null = & $realHelper -Helper (Join-Path $PSHOME 'pwsh.exe') } catch { $thrown = $_.Exception.GetBaseException().GetType().Name }
$script:SelfXPrinterHelperSeconds = $limit
Assert-Equal $thrown 'TimeoutException' 'Helper: a program that takes too long is ended and reported; the caller goes on and starts Spooler again'

# The real reader of the spool folders (read only).
$read = @(& $realFolders)
Assert-True (@($read | Where-Object { [string]::IsNullOrWhiteSpace($_) }).Count -eq 0) 'Spool folders: empty values are left out'

#------------------------------------------------------------------------------------------------
# Catalogue entry, time limit, texts
#------------------------------------------------------------------------------------------------
$catalog = New-Object System.Xml.XmlDocument; $catalog.Load((Join-Path $sources 'Issues_List.xml'))
$entries = @($catalog.SelectNodes("//Action[normalize-space(Script)='SelfX_Printer_ClearQueue.ps1']"))
Assert-Equal $entries.Count 1 'Catalogue: one entry'
$entry = $entries[0]
Assert-Equal "$($entry.GetAttribute('Id'))/$($entry.Context)/$($entry.OtherSessions)/$($entry.TerminalServer)/$($entry.Category)/$($entry.Plain)" 'D_Device_PrinterQueue/System/Block/Hide/Device/Device_PrinterQueue' 'Catalogue: System, Block, Hide, Device'
$helperSource = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Service\SelfXService\SafeTree.cs'))
$helperSeconds = [int][regex]::Match($helperSource, 'const int CleanSpoolMaxSeconds = ([0-9]+);').Groups[1].Value
Assert-True ($script:SelfXPrinterHelperSeconds -gt $helperSeconds) 'Helper: its own limit is below the limit of the script'
# One call of ControlService or StartService can block for 30 seconds (Microsoft Learn). The last one starts just before its deadline. The
# limit of Spooler itself has room for its call: it has at least SelfXPrinterStartSeconds left when the call starts.
$callSeconds = 30
Assert-True ($script:SelfXPrinterStartSeconds -gt $callSeconds) 'Time limits: the call that starts Spooler ends within the limit of its start'
$spoolerBack = ($script:SelfXPrinterStopSeconds + $callSeconds) + ($script:SelfXPrinterHelperSeconds + $script:SelfXPrinterOutputSeconds) + ($script:SelfXPrinterLateStopSeconds + $script:SelfXPrinterStartSeconds)
$sum = $spoolerBack + $script:SelfXPrinterDependentStartSeconds + $callSeconds
Assert-Equal "$spoolerBack/$sum" '260/350' 'Time limits: Spooler is tried for at most 260 seconds, the dependent services end after at most 350'
Assert-True ($helperSeconds -gt 0 -and [int]$entry.TimeoutSeconds -ge ($sum + 60)) "Catalogue: the time limit ($($entry.TimeoutSeconds) s) is at least one minute above the sum of all waits ($sum s), so the service never ends the script between stop and start"
$health = [IO.File]::ReadAllText((Join-Path $sources 'Health_Config.xml'))
Assert-True ($health -match '<Remediation Id="Service" Name="Spooler" Script="SelfX_Printer_ClearQueue\.ps1" [^>]*OtherSessions="Block" TerminalServer="Hide"' -and $health -notmatch 'Repair-Spooler') 'Health_Config.xml: the example names the script with Block and Hide'
$healthXml = New-Object System.Xml.XmlDocument; $healthXml.LoadXml($health)
Assert-True (@($healthXml.SelectNodes("//Remediation[@Script='SelfX_Printer_ClearQueue.ps1']")).Count -eq 0 -and @($healthXml.SelectNodes("//Service[@Name='Spooler']")).Count -eq 0) 'Health_Config.xml: no active repair and no active check of Spooler'
$files = @(Get-ChildItem -LiteralPath (Join-Path $sources 'Languages') -Filter '*.xml')
Assert-Equal $files.Count 24 'Texts: 24 language files'
foreach ($file in $files) {
	$doc = New-Object System.Xml.XmlDocument; $doc.Load($file.FullName)
	foreach ($key in 'Printer_Queue_Off', 'Printer_Queue_Restarted', 'Printer_Queue_NotRunning') { Assert-True (-not [string]::IsNullOrWhiteSpace("$($doc.SelectSingleNode("/SelfX_Language/UI/$key").InnerText)")) "$($file.Name): $key" }
	$group = $doc.SelectSingleNode("/SelfX_Language/Catalog/Plain/Group[@Id='Device_PrinterQueue']")
	Assert-True ($null -ne $group -and -not [string]::IsNullOrWhiteSpace("$($group.Loses)") -and $null -eq $group.SelectSingleNode('NotNeeded')) "$($file.Name): the confirmation says what is lost; a disabled service is never 'not needed'"
	if ($file.BaseName -ne 'en') { Assert-True ($null -ne $doc.SelectSingleNode("/SelfX_Language/Catalog/Actions/Action[@Id='D_Device_PrinterQueue']/Alerte_MSG")) "$($file.Name): translated action" }
}

Remove-Variable -Name PrinterWorld -Scope Global
if ($script:errors.Count) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "FAILED: $($script:errors.Count) of $script:checks checks."
	exit 1
}
Write-Output "PASS: $script:checks checks. No service, registry value or spool folder was touched."
exit 0
