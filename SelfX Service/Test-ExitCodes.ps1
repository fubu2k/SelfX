<#
.SYNOPSIS
    Tests the exit codes of Install.ps1 and Uninstall.ps1 for Intune (0 success, 1618 retry, 1 failed).

.DESCRIPTION
    Static checks: the exit code block is the same text in Install.ps1, Uninstall.ps1 and tools\SelfXPackage.Common.ps1; the three values
    are 0, 1 and 1618; the transient failure is registered only at the named places of Install.ps1 and never on a line that names a
    signature, a hash, a refusal, an unsafe folder or rights; the two places that clear it are there; every final exit uses the constants;
    Uninstall.ps1 gives 1618 only for files in use, 1 for a service that sc.exe cannot delete, and exits through SelfXExitFailed.
    Dynamic checks with functions taken out of Install.ps1: a folder with an open file, a service that does not stop and a service that
    stays registered give 1618; a missing folder and a target that exists give 1. The cases of an update (way back, refused stage,
    interrupted update) are in Test-InstallBinaries.ps1, those of -ConfigOnly in Test-InstallConfigOnly.ps1.
    End to end, as their own processes in Windows PowerShell 5.1 and PowerShell 7: Install.ps1 and Uninstall.ps1 with a relative
    -InstallFolder end with 1 before any change (the check is their first statement); the restart in PowerShell 7
    (Start-SelfXPowerShell7, taken out of Install.ps1) passes 1618 of the child on.
    Nothing on the device is changed: the service commands are replaced by functions of this test, folders are made in a temporary folder.
    Windows PowerShell 5.1 and PowerShell 7:
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test-ExitCodes.ps1

.NOTES
    Name    : Test-ExitCodes.ps1
    Package : SelfX Service
    Context : Packaging test (run by the administrator before building the package; not installed)
    Version : 3.1.3
    Exit code: 0 = all checks passed, 1 = errors found

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-12-04  fubu2k               E2 (R6b): first version.
    3.1.1    2026-12-04  fubu2k               Merge of main (P7-N3): Uninstall.ps1 has a third exit 1 (wrong target of -InstallFolder)
    3.1.2    2026-12-04  fubu2k               R6b-R4, R6b-R8, R6b-R10: description of the real content; a folder in use is a folder with an open file;
                                              a missing folder and a target that exists give 1; Uninstall.ps1 exits through SelfXExitFailed and gives 1
                                              for a service that sc.exe cannot delete; Install.ps1 and Uninstall.ps1 with a relative path end with 1 as
                                              their own processes; Start-SelfXPowerShell7 passes 1618 on
    3.1.3    2026-12-04  fubu2k               R6b-R12: a fourth place of the transient failure (the service stop after its time limit)
#>

$ErrorActionPreference = 'Stop'
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal {
	param($Actual, $Expected, [string]$Name)
	If($Actual -ne $Expected) { $script:errors.Add("$Name (expected '$Expected', got '$Actual')") }
}
function Get-FunctionText {
	param($Ast, [string]$Name)
	$Node = $Ast.Find({ param($Node) $Node -is [Management.Automation.Language.FunctionDefinitionAst] -and $Node.Name -eq $Name }, $true)
	If(-not $Node) { $script:errors.Add("function $Name not found"); return '' }
	return $Node.Extent.Text
}

$InstallPath = Join-Path $PSScriptRoot 'Install.ps1'
$UninstallPath = Join-Path $PSScriptRoot 'Uninstall.ps1'
$CommonPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'tools\SelfXPackage.Common.ps1'
$InstallText = [IO.File]::ReadAllText($InstallPath)
$UninstallText = [IO.File]::ReadAllText($UninstallPath)
$CommonText = [IO.File]::ReadAllText($CommonPath)
$Pattern = '(?s)# SELFX-EXITCODES-BEGIN.*?# SELFX-EXITCODES-END'
$Blocks = @($InstallText, $UninstallText, $CommonText | ForEach-Object { $Match = [regex]::Match($_, $Pattern); If($Match.Success) { $Match.Value.Replace("`r`n", "`n") } Else { '' } })
Assert-Equal ($Blocks[0].Length -gt 100) $true 'Install.ps1 has the exit code block'
Assert-Equal ($Blocks[1] -ceq $Blocks[0]) $true 'Uninstall.ps1 has the same exit code block as Install.ps1'
Assert-Equal ($Blocks[2] -ceq $Blocks[0]) $true 'SelfXPackage.Common.ps1 has the same exit code block as Install.ps1'
Assert-Equal ($Blocks[0] -match 'unhandled exception before the Try block ends through PowerShell with 1') $true 'R6b-R10: the block says that an unhandled exception ends with 1'

. ([scriptblock]::Create($Blocks[0]))
Assert-Equal $script:SelfXExitSuccess 0 'success is 0'
Assert-Equal $script:SelfXExitFailed 1 'failed is 1'
Assert-Equal $script:SelfXExitRetry 1618 'retry is 1618'
Assert-Equal (Get-SelfXFailureExitCode) 1 'without a transient failure the exit code is 1'
Register-SelfXTransientFailure
Assert-Equal (Get-SelfXFailureExitCode) 1618 'after a transient failure the exit code is 1618'
$script:SelfXTransientFailure = $false

# Where the transient failure is registered: exactly the places of Install.ps1 (folder in use, service stop refused, service stop after
# the time limit of R6b-R12, service still registered), none in Uninstall.ps1.
Assert-Equal ([regex]::Matches($InstallText, '(?m)^[^#\r\n]*Register-SelfXTransientFailure').Count) 5 'Install.ps1: the definition and the four places (no other call)'
$stopDefinition = [regex]::Match($InstallText, '(?s)function Stop-SelfXService \{.*?\r?\n\}').Value
Assert-Equal ([regex]::Matches($stopDefinition, '(?m)^[^#\r\n]*Register-SelfXTransientFailure').Count) 2 'R6b-R12: Stop-SelfXService registers a transient failure for a refused stop and for a stop after the time limit'
Assert-Equal ([regex]::Matches($UninstallText, '(?m)^[^#\r\n]*Register-SelfXTransientFailure').Count) 1 'Uninstall.ps1: only the definition'
# No security or validation message is transient: the lines that register carry no such word.
ForEach($Line in ($InstallText -split "`n"))
{
	If($Line -match '^[^#]*Register-SelfXTransientFailure' -and $Line -notmatch '^\s*function ' -and $Line -match '(?i)signature|hash|not safe|unsafe|refused|Windows 11|build|rights')
	{
		$script:errors.Add("a security or validation failure is registered as transient: $($Line.Trim())")
	}
}
# R6b-R8: the folder rename registers only when the folder is in use (Test-SelfXFolderInUse).
Assert-Equal ($InstallText -match 'If\(Test-SelfXFolderInUse -Exception \$_\.Exception\) \{ Register-SelfXTransientFailure \}') $true 'R6b-R8: Move-SelfXFolderWithRetry registers only for a folder in use'
# The way back that fails and the refusal before the first change clear the flag.
Assert-Equal ([regex]::Matches($InstallText, '\$script:SelfXTransientFailure = \$false').Count) 3 'Install.ps1 clears the flag at the failed way back and at the refusal before the first change'
# Final exits use the constants.
Assert-Equal ($InstallText -match '\$ExitCode = Get-SelfXFailureExitCode') $true 'Install.ps1: the failure exit uses Get-SelfXFailureExitCode'
Assert-Equal ($InstallText -match '\$ConfigOnlyExit = Get-SelfXFailureExitCode') $true 'Install.ps1: -ConfigOnly uses Get-SelfXFailureExitCode'
Assert-Equal ($InstallText -match '\$ExitCode = \$script:SelfXExitSuccess') $true 'Install.ps1: success uses the constant'
Assert-Equal ($UninstallText -match 'Else \{ \$ExitCode = \$script:SelfXExitRetry \}') $true 'Uninstall.ps1: files still in use give the retry code'
Assert-Equal ($UninstallText -match 'If\(\$ServiceLeft\) \{ \$ExitCode = \$script:SelfXExitFailed \}') $true 'R6b-R8: Uninstall.ps1: a service that sc.exe cannot delete gives 1'
Assert-Equal ([regex]::Matches($UninstallText, '(?m)^[^#\r\n]*exit 1\b').Count) 0 'R6b-R10: Uninstall.ps1 has no exit 1 as a number'
Assert-Equal ([regex]::Matches($UninstallText, '(?m)^[^#\r\n]*exit \$script:SelfXExitFailed\b').Count) 3 'R6b-R10: a relative path, a wrong target of -InstallFolder and a missing administrator right exit through SelfXExitFailed'

# Dynamic: the functions of Install.ps1.
$Tokens = $null; $ParseErrors = $null
$Ast = [Management.Automation.Language.Parser]::ParseFile($InstallPath, [ref]$Tokens, [ref]$ParseErrors)
Assert-Equal @($ParseErrors).Count 0 'Install.ps1 parses'
ForEach($Name in 'Test-SelfXFolderInUse', 'Move-SelfXFolderWithRetry', 'Stop-SelfXService', 'Remove-SelfXService', 'New-SelfXPowerShell7StartInfo', 'Start-SelfXPowerShell7')
{
	$Text = Get-FunctionText -Ast $Ast -Name $Name
	If($Text) { . ([scriptblock]::Create($Text)) }
}

$Temp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXExit' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $Temp | Out-Null
Try
{
	# 1. R6b-R8: a folder with an open file cannot be renamed: transient (1618).
	$InUse = Join-Path $Temp 'InUse'
	New-Item -ItemType Directory -Path $InUse | Out-Null
	[IO.File]::WriteAllText((Join-Path $InUse 'open.txt'), 'x')
	$Open = [IO.File]::Open((Join-Path $InUse 'open.txt'), [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
	$script:SelfXTransientFailure = $false
	$Thrown = $false
	Try { Move-SelfXFolderWithRetry -From $InUse -To (Join-Path $Temp 'InUseTarget') -Attempts 2 -DelaySeconds 0 } Catch { $Thrown = $true }
	Finally { $Open.Dispose() }
	Assert-Equal $Thrown $true 'a folder with an open file cannot be moved (throws)'
	Assert-Equal (Get-SelfXFailureExitCode) 1618 'R6b-R8: a folder with an open file gives 1618'

	# 2. R6b-R8: a missing folder is no folder in use: permanent (1).
	$script:SelfXTransientFailure = $false
	$Thrown = $false
	Try { Move-SelfXFolderWithRetry -From (Join-Path $Temp 'Missing') -To (Join-Path $Temp 'Target') -Attempts 2 -DelaySeconds 0 } Catch { $Thrown = $true }
	Assert-Equal $Thrown $true 'a missing folder cannot be moved (throws)'
	Assert-Equal (Get-SelfXFailureExitCode) 1 'R6b-R8: a missing folder gives 1'

	# 3. R6b-R8: a target that exists: permanent (1).
	$Source = Join-Path $Temp 'Source'
	$Exists = Join-Path $Temp 'Exists'
	New-Item -ItemType Directory -Path $Source, $Exists | Out-Null
	$script:SelfXTransientFailure = $false
	$Thrown = $false
	Try { Move-SelfXFolderWithRetry -From $Source -To $Exists -Attempts 2 -DelaySeconds 0 } Catch { $Thrown = $true }
	Assert-Equal $Thrown $true 'a folder cannot be moved onto a folder that exists (throws)'
	Assert-Equal (Get-SelfXFailureExitCode) 1 'R6b-R8: a target that exists gives 1'

	# 4. service does not stop: transient.
	$script:SelfXTransientFailure = $false
	function Get-Service { param($Name, $ErrorAction) [pscustomobject]@{ Status = 'Running' } }
	function Stop-Service { param($Name, [switch]$Force, $ErrorAction) throw 'Service cannot be stopped.' }
	$Thrown = $false
	Try { Stop-SelfXService -Name 'SelfXTest' } Catch { $Thrown = $true }
	Assert-Equal $Thrown $true 'a service that does not stop throws'
	Assert-Equal (Get-SelfXFailureExitCode) 1618 'a service that does not stop gives 1618'

	# 5. service stays registered after the delete: transient.
	$script:SelfXTransientFailure = $false
	function Stop-Service { param($Name, [switch]$Force, $ErrorAction) }
	function Invoke-SelfXServiceTool { param($Arguments) [pscustomobject]@{ ExitCode = 0; Output = '' } }
	$Thrown = $false
	Try { Remove-SelfXService -Name 'SelfXTest' -WaitSeconds 0 } Catch { $Thrown = $true }
	Assert-Equal $Thrown $true 'a service that stays registered throws'
	Assert-Equal (Get-SelfXFailureExitCode) 1618 'a service that stays registered gives 1618'
	Remove-Item Function:\Get-Service, Function:\Stop-Service, Function:\Invoke-SelfXServiceTool

	# 6. R6b-R4: end to end, as their own processes: a relative -InstallFolder stops both scripts with 1 before any change, in Windows
	# PowerShell 5.1 and in PowerShell 7 (fixed paths; an edition that is not installed is skipped and named).
	$Editions = @(
		@('Windows PowerShell 5.1', (Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe')),
		@('PowerShell 7', (Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'PowerShell\7\pwsh.exe')))
	ForEach($Edition in $Editions)
	{
		If(-not (Test-Path -LiteralPath $Edition[1] -PathType Leaf)) { Write-Output "SKIP: $($Edition[0]) not found at $($Edition[1])"; continue }
		ForEach($Script in $InstallPath, $UninstallPath)
		{
			$Process = Start-Process -FilePath $Edition[1] -ArgumentList @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', "`"$Script`"", '-InstallFolder', 'relative\SelfX') -WorkingDirectory $Temp -WindowStyle Hidden -PassThru
			$null = $Process.Handle
			If(-not $Process.WaitForExit(120000)) { Stop-Process -Id $Process.Id -Force -ErrorAction SilentlyContinue }
			Assert-Equal $Process.ExitCode 1 "R6b-R4: $(Split-Path -Leaf $Script) with a relative -InstallFolder ends with 1 ($($Edition[0]))"
		}
		Assert-Equal (Test-Path -LiteralPath (Join-Path $Temp 'relative')) $false "R6b-R4: nothing was created for the relative path ($($Edition[0]))"
	}

	# 7. R6b-R4: the restart in PowerShell 7 passes the exit code of the child on unchanged, also 1618.
	$Pwsh = Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'PowerShell\7\pwsh.exe'
	If(Test-Path -LiteralPath $Pwsh -PathType Leaf)
	{
		$Child = Join-Path $Temp 'child.ps1'
		[IO.File]::WriteAllText($Child, 'exit 1618')
		$Code = Start-SelfXPowerShell7 -Restart ([pscustomobject]@{ Executable = $Pwsh; Arguments = "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$Child`"" })
		Assert-Equal $Code 1618 'R6b-R4: Start-SelfXPowerShell7 passes 1618 of PowerShell 7 on'
	}
	Else { Write-Output "SKIP: PowerShell 7 not found at $Pwsh (restart case)" }
}
Finally { Remove-Item -LiteralPath $Temp -Recurse -Force -ErrorAction SilentlyContinue }

If($script:errors.Count -gt 0)
{
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) checks failed."
	exit 1
}
Write-Output 'All checks passed.'
exit 0
