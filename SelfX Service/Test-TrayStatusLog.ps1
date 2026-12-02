<#
.SYNOPSIS
    Test of the log line "Status not available" of Update-TrayStatus (SelfX_Tray.ps1): the line always names a reason.

.DESCRIPTION
    Calls Update-TrayStatus with the status data it can receive: an empty message, an exception text, no items
    (for example directly after the start, before the first status cache exists). Write-SelfXLog, the icon and the
    tooltip are replaced by stubs, so the test changes nothing on the device. Context: user (development PC).

.NOTES
    Name    : Test-TrayStatusLog.ps1
    Package : SelfX Service (build and test only; not shipped)
    Version : 1.2.0

    History:
    Version  Date        Author  Change
    -------  ----------  ------  ------------------------------------------------------------
    1.0.0    2026-12-02  fubu2k  First version
    1.1.0    2026-12-02  fubu2k  Level stub like the real one (ValidateSet); status job without result, exception type as reason, change
                                 from information to warning, change from Unknown to a valid status
    1.2.0    2026-12-03  fubu2k  B32: the icon goes through Set-TrayIconImage of SelfX_Tray.ps1 (loaded from the script, no host)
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

# Stubs: nothing is drawn, nothing is written to the user log.
$script:logged = New-Object System.Collections.Generic.List[object]
function Write-SelfXLog {
	param(
		[Parameter(Position = 0)][AllowEmptyString()][string]$Message = '',
		[Parameter(Position = 1)][ValidateSet('Info', 'Warning', 'Error')][string]$Level = 'Info'
	)
	$script:logged.Add([pscustomobject]@{ Message = $Message; Level = $Level })
}
function New-TrayIcon { param([string]$State) return $null }
function Set-TrayText { param([string]$Text) }
function Get-SelfXString { param([string]$Key, [Parameter(ValueFromRemainingArguments)]$Arguments) return $Key }
$Global:Tray = [pscustomobject]@{ Icon = $null }
$Global:Tray_Status_Item = [pscustomobject]@{ Text = '' }
$Global:Tray_Show_Result = $false
$Global:Tray_Notify = $false

# Dot-sourced here (script scope), so the functions stay visible.
# Set-TrayIconImage (B32) puts the icon on the icon in use; here the former icon of PowerShell (no host).
Add-Type -AssemblyName System.Drawing
$Global:Tray_Shell = $null
foreach ($name in 'Update-TrayStatus', 'Get-TrayStatusFailure', 'Set-TrayIconImage') { . ([scriptblock]::Create((Get-FunctionText (Join-Path $PSScriptRoot 'Sources\SelfX_Tray.ps1') $name))) }

# Calls Update-TrayStatus with a new state and returns the "Status not available" lines it wrote.
function Get-NotAvailableLines($Data) {
	$Global:Tray_LastState = ''
	$script:logged.Clear()
	Update-TrayStatus $Data
	return @($script:logged | Where-Object { $_.Message -like 'Status not available*' })
}

# 1. Error without a message: a reason is still logged, as a warning.
$lines = @(Get-NotAvailableLines ([pscustomobject]@{ Ok = $false; Items = @(); Message = '' }))
Assert-Equal $lines.Count 1 'an unavailable status without a message writes one line'
Assert-Equal ($lines[0].Message -match '^Status not available: \S') $true 'the line without a message names a reason (not an empty one)'
Assert-Equal $lines[0].Level 'Warning' 'an error without a message is logged as a warning'

# 2. Right after the start: no error, no items yet. Not a warning, and the reason says why.
$lines = @(Get-NotAvailableLines ([pscustomobject]@{ Ok = $true; Items = @(); Message = '' }))
Assert-Equal $lines.Count 1 'no items after the start writes one line'
Assert-Equal $lines[0].Message 'Status not available: no data yet' 'no items after the start name the reason "no data yet"'
Assert-Equal $lines[0].Level 'Info' 'no items after the start are logged as information, not as a warning'

# 3. Exception text from the status request is used as the reason.
$lines = @(Get-NotAvailableLines ([pscustomobject]@{ Ok = $false; Items = @(); Message = 'Access denied to the status cache' }))
Assert-Equal $lines.Count 1 'an exception writes one line'
Assert-Equal $lines[0].Message 'Status not available: Access denied to the status cache' 'the exception text is the reason'
Assert-Equal $lines[0].Level 'Warning' 'an exception is logged as a warning'

# 4. Whitespace only is no reason.
$lines = @(Get-NotAvailableLines ([pscustomobject]@{ Ok = $false; Items = @(); Message = '   ' }))
Assert-Equal $lines.Count 1 'a whitespace message writes one line'
Assert-Equal $lines[0].Message 'Status not available: unknown error' 'a whitespace message is replaced by "unknown error"'

# 5. The same state is logged only once.
$Global:Tray_LastState = ''
$script:logged.Clear()
Update-TrayStatus ([pscustomobject]@{ Ok = $false; Items = @(); Message = '' })
Update-TrayStatus ([pscustomobject]@{ Ok = $false; Items = @(); Message = '' })
Assert-Equal @($script:logged | Where-Object { $_.Message -like 'Status not available*' }).Count 1 'an unchanged unavailable state is logged once'

# 6. No data yet (information), then a real error: the reason is logged once more, as a warning.
$Global:Tray_LastState = ''
$script:logged.Clear()
Update-TrayStatus ([pscustomobject]@{ Ok = $true; Items = @(); Message = '' })
Update-TrayStatus ([pscustomobject]@{ Ok = $true; Items = @(); Message = '' })
Update-TrayStatus ([pscustomobject]@{ Ok = $false; Items = @(); Message = 'ServiceDown' })
Update-TrayStatus ([pscustomobject]@{ Ok = $false; Items = @(); Message = 'ServiceDown' })
$lines = @($script:logged | Where-Object { $_.Message -like 'Status not available*' })
Assert-Equal $lines.Count 2 'information, then error: two lines (the repeated states are not logged again)'
Assert-Equal $lines[0].Level 'Info' 'the first line (no data yet) is information'
Assert-Equal $lines[1].Message 'Status not available: ServiceDown' 'the second line names the real reason'
Assert-Equal $lines[1].Level 'Warning' 'the second line is a warning'

# 7. Warning first, then "no data yet": no extra line, so the two states cannot flap in the log.
$Global:Tray_LastState = ''
$script:logged.Clear()
Update-TrayStatus ([pscustomobject]@{ Ok = $false; Items = @(); Message = 'ServiceDown' })
Update-TrayStatus ([pscustomobject]@{ Ok = $true; Items = @(); Message = '' })
Update-TrayStatus ([pscustomobject]@{ Ok = $false; Items = @(); Message = 'ServiceDown' })
Assert-Equal @($script:logged | Where-Object { $_.Message -like 'Status not available*' }).Count 1 'a warning is followed by no further line for the same unavailable period'

# 8. No result at all ($null from EndInvoke): the reason says so, not "unknown error".
$lines = @(Get-NotAvailableLines (Get-TrayStatusFailure $null))
Assert-Equal $lines.Count 1 'no result writes one line'
Assert-Equal $lines[0].Message 'Status not available: no result from the status job' 'no result names the status job'
Assert-Equal $lines[0].Level 'Warning' 'no result is logged as a warning'
$lines = @(Get-NotAvailableLines $null)
Assert-Equal $lines.Count 1 'a $null status writes one line'
Assert-Equal $lines[0].Message 'Status not available: unknown error' 'a $null status passed to Update-TrayStatus is an unknown error'

# 9. Catch path: a real exception gives its type as the reason, never its text (the text can contain a path).
try { throw [System.IO.FileNotFoundException]::new('Could not find C:\Users\secret\status.json') }
catch { $failure = Get-TrayStatusFailure $_.Exception }
Assert-Equal $failure.Ok $false 'the failure data is not Ok'
Assert-Equal @($failure.Items).Count 0 'the failure data has no items'
Assert-Equal $failure.Message 'FileNotFoundException' 'the reason is the exception type'
$lines = @(Get-NotAvailableLines $failure)
Assert-Equal $lines[0].Message 'Status not available: FileNotFoundException' 'the log line names the exception type'
Assert-Equal (@($script:logged | Where-Object { $_.Message -match 'secret|status\.json' }).Count) 0 'the exception text and its path are not in the log'

# 9b. Like EndInvoke: an error of a .NET method call arrives wrapped in a MethodInvocationException (the folder does not exist).
$missing = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N') + '\secret-status.json')
try { [void][System.IO.File]::ReadAllText($missing) }
catch { $wrapped = $_.Exception }
Assert-Equal ($wrapped -is [System.Management.Automation.MethodInvocationException]) $true 'a failing .NET method call is wrapped in a MethodInvocationException'
$failure = Get-TrayStatusFailure $wrapped
Assert-Equal $failure.Message 'DirectoryNotFoundException' 'the reason is the type of the error inside the wrapper'
$lines = @(Get-NotAvailableLines $failure)
Assert-Equal $lines[0].Message 'Status not available: DirectoryNotFoundException' 'the log line names the inner type'
Assert-Equal (@($script:logged | Where-Object { $_.Message -match 'secret-status|MethodInvocation' }).Count) 0 'neither the path nor the wrapper type is in the log'
Assert-Equal (Get-TrayStatusFailure ([System.MethodAccessException]::new('x'))).Message 'MethodAccessException' 'another exception keeps its own type'

# 10. From Unknown to a valid status and back: the unavailable state is logged again.
$ok = [pscustomobject]@{ Ok = $true; Message = ''; Items = @([pscustomobject]@{ Status = 'OK'; HealthId = 'Disk'; HealthName = 'Disk'; Property = 'Disk' }) }
$Global:Tray_LastState = ''
$script:logged.Clear()
Update-TrayStatus ([pscustomobject]@{ Ok = $false; Items = @(); Message = 'ServiceDown' })
Update-TrayStatus $ok
Assert-Equal ($Global:Tray_LastState -like 'OK|*') $true 'a valid status replaces the Unknown state'
Update-TrayStatus ([pscustomobject]@{ Ok = $false; Items = @(); Message = 'ServiceDown' })
Assert-Equal @($script:logged | Where-Object { $_.Message -like 'Status not available*' }).Count 2 'Unknown after a valid status is logged again'
Update-TrayStatus ([pscustomobject]@{ Ok = $true; Items = @(); Message = '' })
$Global:Tray_LastState = ''
Update-TrayStatus ([pscustomobject]@{ Ok = $true; Items = @(); Message = '' })
Update-TrayStatus $ok
Assert-Equal ($Global:Tray_LastState -like 'OK|*') $true 'a valid status replaces the Unknown-Info state'

if ($script:errors.Count -gt 0) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
exit 0
