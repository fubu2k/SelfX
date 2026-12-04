<#
.SYNOPSIS
    Tests the exit codes of Install.ps1 and Uninstall.ps1 for Intune (0 success, 1618 retry, 1 failed).

.DESCRIPTION
    Static checks: the exit code block is the same text in Install.ps1, Uninstall.ps1 and tools\SelfXPackage.Common.ps1; the three values
    are 0, 1 and 1618; the transient failure is registered only at the named places (folder in use, service that does not stop, service
    that stays registered); every final exit uses the constants. Dynamic checks (functions taken out of Install.ps1; the scripts
    themselves are never run): a folder in use, a service that does not stop and a service that stays registered set the transient
    flag and give 1618; a refused package, a wrong signature, a wrong Windows version, an unsafe folder and a failed way back never
    give 1618. Nothing on the device is changed: the service commands are replaced by functions of this test.
    Windows PowerShell 5.1 and PowerShell 7:
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test-ExitCodes.ps1

.NOTES
    Name    : Test-ExitCodes.ps1
    Package : SelfX Service
    Context : Packaging test (run by the administrator before building the package; not installed)
    Version : 3.1.1
    Exit code: 0 = all checks passed, 1 = errors found

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-12-04  fubu2k               E2 (R6b): first version.
    3.1.1    2026-12-04  fubu2k               Merge of main (P7-N3): Uninstall.ps1 has a third exit 1 (wrong target of -InstallFolder)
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

. ([scriptblock]::Create($Blocks[0]))
Assert-Equal $script:SelfXExitSuccess 0 'success is 0'
Assert-Equal $script:SelfXExitFailed 1 'failed is 1'
Assert-Equal $script:SelfXExitRetry 1618 'retry is 1618'
Assert-Equal (Get-SelfXFailureExitCode) 1 'without a transient failure the exit code is 1'
Register-SelfXTransientFailure
Assert-Equal (Get-SelfXFailureExitCode) 1618 'after a transient failure the exit code is 1618'
$script:SelfXTransientFailure = $false

# Where the transient failure is registered: exactly the three places of Install.ps1, none in Uninstall.ps1.
Assert-Equal ([regex]::Matches($InstallText, '(?m)^[^#\r\n]*Register-SelfXTransientFailure').Count) 4 'Install.ps1: the definition and the three places (no other call)'
Assert-Equal ([regex]::Matches($UninstallText, '(?m)^[^#\r\n]*Register-SelfXTransientFailure').Count) 1 'Uninstall.ps1: only the definition'
# No security or validation message is transient: the throw lines that name them carry no registration.
ForEach($Line in ($InstallText -split "`n"))
{
	If($Line -match 'Register-SelfXTransientFailure; throw' -and $Line -match '(?i)signature|hash|not safe|unsafe|refused|Windows 11|build|rights')
	{
		$script:errors.Add("a security or validation failure is registered as transient: $($Line.Trim())")
	}
}
# The way back that fails and the refusal before the first change clear the flag.
Assert-Equal ([regex]::Matches($InstallText, '\$script:SelfXTransientFailure = \$false').Count) 3 'Install.ps1 clears the flag at the failed way back and at the refusal before the first change'
# Final exits use the constants.
Assert-Equal ($InstallText -match '\$ExitCode = Get-SelfXFailureExitCode') $true 'Install.ps1: the failure exit uses Get-SelfXFailureExitCode'
Assert-Equal ($InstallText -match '\$ConfigOnlyExit = Get-SelfXFailureExitCode') $true 'Install.ps1: -ConfigOnly uses Get-SelfXFailureExitCode'
Assert-Equal ($InstallText -match '\$ExitCode = \$script:SelfXExitSuccess') $true 'Install.ps1: success uses the constant'
Assert-Equal ($UninstallText -match '\$ExitCode = \$script:SelfXExitRetry') $true 'Uninstall.ps1: files or service still in use give the retry code'
Assert-Equal ([regex]::Matches($UninstallText, '(?m)^[^#\r\n]*exit 1\b').Count) 3 'Uninstall.ps1: a relative path, a wrong target of -InstallFolder (P7-N3) and a missing administrator right stay exit 1'

# Dynamic: the functions of Install.ps1.
$Tokens = $null; $ParseErrors = $null
$Ast = [Management.Automation.Language.Parser]::ParseFile($InstallPath, [ref]$Tokens, [ref]$ParseErrors)
Assert-Equal @($ParseErrors).Count 0 'Install.ps1 parses'
. ([scriptblock]::Create((Get-FunctionText -Ast $Ast -Name 'Move-SelfXFolderWithRetry')))
. ([scriptblock]::Create((Get-FunctionText -Ast $Ast -Name 'Stop-SelfXService')))
. ([scriptblock]::Create((Get-FunctionText -Ast $Ast -Name 'Remove-SelfXService')))

$Temp = Join-Path ([IO.Path]::GetTempPath()) ('SelfXExit' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $Temp | Out-Null
Try
{
	# 1. folder in use (the rename fails): transient.
	$script:SelfXTransientFailure = $false
	$Thrown = $false
	Try { Move-SelfXFolderWithRetry -From (Join-Path $Temp 'Missing') -To (Join-Path $Temp 'Target') -Attempts 2 -DelaySeconds 0 } Catch { $Thrown = $true }
	Assert-Equal $Thrown $true 'a folder that cannot be moved throws'
	Assert-Equal (Get-SelfXFailureExitCode) 1618 'a folder in use gives 1618'

	# 2. service does not stop: transient.
	$script:SelfXTransientFailure = $false
	function Get-Service { param($Name, $ErrorAction) [pscustomobject]@{ Status = 'Running' } }
	function Stop-Service { param($Name, [switch]$Force, $ErrorAction) throw 'Service cannot be stopped.' }
	$Thrown = $false
	Try { Stop-SelfXService -Name 'SelfXTest' } Catch { $Thrown = $true }
	Assert-Equal $Thrown $true 'a service that does not stop throws'
	Assert-Equal (Get-SelfXFailureExitCode) 1618 'a service that does not stop gives 1618'

	# 3. service stays registered after the delete: transient.
	$script:SelfXTransientFailure = $false
	function Stop-Service { param($Name, [switch]$Force, $ErrorAction) }
	function Invoke-SelfXServiceTool { param($Arguments) [pscustomobject]@{ ExitCode = 0; Output = '' } }
	$Thrown = $false
	Try { Remove-SelfXService -Name 'SelfXTest' -WaitSeconds 0 } Catch { $Thrown = $true }
	Assert-Equal $Thrown $true 'a service that stays registered throws'
	Assert-Equal (Get-SelfXFailureExitCode) 1618 'a service that stays registered gives 1618'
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
