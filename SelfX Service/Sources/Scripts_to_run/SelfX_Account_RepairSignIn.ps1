<#
.SYNOPSIS
    Teams, Outlook or OneDrive keep asking for the sign-in: check the sign-in token of Windows and repair the sign-in package.

.DESCRIPTION
    Runs non-interactively in the context of the signed-in user (no administrator rights, no SelfX service). No parameters: nothing
    from the caller is used. The steps follow the order of Microsoft Learn ("Troubleshoot primary refresh token issues on Windows
    devices", "Troubleshoot devices by using the dsregcmd command") and of Microsoft Support (error 1001, package
    Microsoft.AAD.BrokerPlugin):
      1. State: dsregcmd.exe /status from the system folder, with a time limit. Only AzureAdJoined, AzureAdPrt and
         AzureAdPrtUpdateTime are read. A device that is not joined to Microsoft Entra ID: nothing is changed (exit 3).
      2. The primary refresh token is missing, older than four hours or of unknown age, and the sign-in package is in order: the user
         is asked to lock and unlock the PC, because Windows renews the token then (exit 10). Nothing is changed except the time of this
         hint (HKCU\Software\SelfX, SignInLockHintUtc). A second start within one minute asks the same again: nobody can have locked
         the PC and waited in that time.
      3. The token is fresh, or the hint is one minute to 12 hours old, or the package is missing or damaged: the package
         Microsoft.AAD.BrokerPlugin of Windows is registered again for this user (Add-AppxPackage -Register with the manifest in
         SystemApps) and read back (exit 1 when that fails). An open sign-in window closes. Exit 0 only with a fresh token; otherwise
         exit 11, because the cause may be the account or the device in Microsoft Entra ID, which only the support can check.
    Accounts, passwords, Windows Hello (PIN, passkeys) and the device registration are never touched.
    The module Appx is loaded from the system folder only (never by name), with the module path of this process set to the folders of
    PowerShell 7 and Windows first; both commands must be the cmdlets of Windows, else nothing is changed (exit 1).
    Logs to the user log of SelfX (SelfXLog.ps1): the states and the age in hours; never the account, the tenant or the device ID, never
    the output of dsregcmd, of an error only its type and HRESULT.
    Exit 0 = package registered again; 3 = not joined to Microsoft Entra ID; 10 = lock and unlock first, nothing changed;
    11 = package registered again, but the token is still missing, old or of unknown age; 1 = failure.

.NOTES
    Name    : SelfX_Account_RepairSignIn.ps1
    Package : SelfX Service
    Context : User
    Version : 3.1.7

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.7    2026-12-28  fubu2k               Initial version
#>

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
# Logging (SelfXLog.ps1 in the install folder); the action also works without it.
$SelfXLogScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXLog.ps1'
if (Test-Path -LiteralPath $SelfXLogScript) { . $SelfXLogScript; Initialize-SelfXLog -Component ([IO.Path]::GetFileNameWithoutExtension($PSCommandPath)) }
else { function Write-SelfXLog { param($Message, $Level) } }
trap { Write-SelfXLog "Failed: $($_.Exception.GetType().Name)" Error; Write-Output 'Sign-in: exit 1'; exit 1 }

# Time limit for dsregcmd.exe (it answers in less than a second; on some devices it runs checks of its own).
$script:SelfXDsregTimeoutMs = 60000
# Microsoft Learn: Windows renews the token every four hours at the sign-in or unlock; an older one is renewed by lock and unlock.
$script:SelfXTokenMaxAgeHours = 4
# So long a second start counts as "lock and unlock did not help".
$script:SelfXLockHintHours = 12
# Before this time the user cannot have locked the PC, waited and unlocked it (Microsoft Learn: wait 60 seconds on a hybrid joined device).
$script:SelfXLockHintMinMinutes = 1
$script:SelfXSignInKey = 'Software\SelfX'
$script:SelfXSignInValue = 'SignInLockHintUtc'
$script:SelfXTimeFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"
# The sign-in package of Windows; name, publisher ID and folder are the same on every Windows 11.
$script:SelfXBrokerName = 'Microsoft.AAD.BrokerPlugin'
$script:SelfXBrokerFamily = 'Microsoft.AAD.BrokerPlugin_cw5n1h2txyewy'

function Get-SelfXDsregText {
	# Output of "dsregcmd.exe /status" of the system folder, or '' when it is missing, does not end in time or fails. Never logged.
	$file = Join-Path ([Environment]::GetFolderPath([Environment+SpecialFolder]::System)) 'dsregcmd.exe'
	if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { Write-SelfXLog 'dsregcmd.exe is missing.' Warning; return '' }
	$start = [Diagnostics.ProcessStartInfo]::new($file)
	$start.ArgumentList.Add('/status')
	$start.UseShellExecute = $false
	$start.CreateNoWindow = $true
	$start.RedirectStandardOutput = $true
	$process = [Diagnostics.Process]::Start($start)
	try {
		$read = $process.StandardOutput.ReadToEndAsync()
		if (-not $process.WaitForExit($script:SelfXDsregTimeoutMs)) {
			$process.Kill()
			Write-SelfXLog 'dsregcmd.exe did not end in time.' Warning
			return ''
		}
		if (-not $read.Wait(5000)) { return '' }
		if ($process.ExitCode -ne 0) { Write-SelfXLog "dsregcmd.exe ended with $($process.ExitCode)." Warning }
		return [string]$read.Result
	} finally { $process.Dispose() }
}

function ConvertFrom-SelfXDsregText {
	# The three fields that count, from the text of dsregcmd: Joined and Token ($true, $false or $null = not readable) and UpdatedUtc
	# (or $null). The first line of a name counts; every other line is ignored.
	param([AllowNull()][AllowEmptyString()][string]$Text)
	$fields = @{}
	foreach ($line in ("$Text" -split '\r?\n')) {
		if ($line -cmatch '\A\s*(AzureAdJoined|AzureAdPrt|AzureAdPrtUpdateTime)\s+:\s+(.{1,60}?)\s*\z' -and -not $fields.ContainsKey($Matches[1])) { $fields[$Matches[1]] = $Matches[2] }
	}
	$flag = { param($Value) if ($Value -ceq 'YES') { $true } elseif ($Value -ceq 'NO') { $false } else { $null } }
	$updated = $null
	$parsed = [datetime]::MinValue
	$styles = [Globalization.DateTimeStyles]::AssumeUniversal -bor [Globalization.DateTimeStyles]::AdjustToUniversal
	if ([datetime]::TryParseExact("$($fields['AzureAdPrtUpdateTime'])", "yyyy-MM-dd HH:mm:ss.fff 'UTC'", [Globalization.CultureInfo]::InvariantCulture, $styles, [ref]$parsed)) { $updated = $parsed }
	return [pscustomobject]@{ Joined = (& $flag $fields['AzureAdJoined']); Token = (& $flag $fields['AzureAdPrt']); UpdatedUtc = $updated }
}

function Get-SelfXTokenState {
	# Fresh, Old, Missing or Unknown. A time in the future (clock changed) is Unknown.
	param([Parameter(Mandatory = $true)]$Status, [Parameter(Mandatory = $true)][datetime]$NowUtc)
	if ($Status.Token -eq $false) { return 'Missing' }
	if ($null -eq $Status.Token -or $null -eq $Status.UpdatedUtc) { return 'Unknown' }
	$age = ($NowUtc - $Status.UpdatedUtc).TotalHours
	if ($age -lt -0.25) { return 'Unknown' }
	if ($age -gt $script:SelfXTokenMaxAgeHours) { return 'Old' }
	return 'Fresh'
}

function Get-SelfXLockHint {
	# When the user was asked to lock and unlock: None, New (less than a minute ago) or Done (up to 12 hours ago). Any other text or a time
	# in the future counts as None.
	param([Parameter(Mandatory = $true)][datetime]$NowUtc, [string]$KeyPath = $script:SelfXSignInKey)
	$text = ''
	$key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($KeyPath, $false)
	if ($null -eq $key) { return 'None' }
	try { $text = "$($key.GetValue($script:SelfXSignInValue, ''))" } finally { $key.Dispose() }
	$time = [datetime]::MinValue
	$styles = [Globalization.DateTimeStyles]::AssumeUniversal -bor [Globalization.DateTimeStyles]::AdjustToUniversal
	if (-not [datetime]::TryParseExact($text, $script:SelfXTimeFormat, [Globalization.CultureInfo]::InvariantCulture, $styles, [ref]$time)) { return 'None' }
	$age = $NowUtc - $time
	if ($age.TotalHours -gt $script:SelfXLockHintHours -or $age.Ticks -lt 0) { return 'None' }
	if ($age.TotalMinutes -lt $script:SelfXLockHintMinMinutes) { return 'New' }
	return 'Done'
}

function Set-SelfXLockHint {
	# Writes the time of the hint, or removes it (-Clear). Returns whether that worked.
	param([datetime]$NowUtc, [switch]$Clear, [string]$KeyPath = $script:SelfXSignInKey)
	try {
		$key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($KeyPath)
		try {
			if ($Clear) { $key.DeleteValue($script:SelfXSignInValue, $false) }
			else { $key.SetValue($script:SelfXSignInValue, $NowUtc.ToString($script:SelfXTimeFormat, [Globalization.CultureInfo]::InvariantCulture), [Microsoft.Win32.RegistryValueKind]::String) }
		} finally { $key.Dispose() }
		return $true
	} catch {
		Write-SelfXLog "The time of the hint could not be saved ($($_.Exception.GetType().Name))." Warning
		return $false
	}
}

function Test-SelfXAppxCommand {
	# True only when every name runs the cmdlet of Windows: command type Cmdlet of the module Appx, from an assembly below the Windows folder.
	param([Parameter(Mandatory = $true)][string[]]$Names)
	$windows = [Environment]::GetFolderPath([Environment+SpecialFolder]::Windows).TrimEnd('\') + '\'
	foreach ($name in $Names) {
		$command = Get-Command -Name $name -ErrorAction SilentlyContinue
		if (@($command).Count -ne 1 -or $command.CommandType -ne [Management.Automation.CommandTypes]::Cmdlet -or "$($command.ModuleName)" -cne 'Appx') { return $false }
		if (-not "$($command.ImplementingType.Assembly.Location)".StartsWith($windows, [StringComparison]::OrdinalIgnoreCase)) { return $false }
	}
	return $true
}

function Import-SelfXAppxModule {
	# The module Appx of Windows, from the system folder only; the module path of this process holds no folder of the user.
	$systemModules = Join-Path ([Environment]::GetFolderPath([Environment+SpecialFolder]::System)) 'WindowsPowerShell\v1.0\Modules'
	[Environment]::SetEnvironmentVariable('PSModulePath', ((Join-Path $PSHOME 'Modules') + ';' + $systemModules), [EnvironmentVariableTarget]::Process)
	Import-Module -Name (Join-Path $systemModules 'Appx\Appx.psd1') -ErrorAction Stop
	if (-not (Test-SelfXAppxCommand -Names 'Get-AppxPackage', 'Add-AppxPackage')) { throw [InvalidOperationException]::new('A command of the module Appx is not the cmdlet of Windows.') }
}

function Test-SelfXBrokerPackage {
	# True when the sign-in package is registered for this user and Windows reports it as Ok.
	$packages = @(Get-AppxPackage -Name $script:SelfXBrokerName -ErrorAction Stop | Where-Object { "$($_.PackageFamilyName)" -ceq $script:SelfXBrokerFamily -and "$($_.Status)" -ceq 'Ok' })
	return ($packages.Count -gt 0)
}

function Get-SelfXBrokerManifest {
	# Full path of the manifest in SystemApps of Windows, or '' when it is missing or a link.
	$path = Join-Path ([Environment]::GetFolderPath([Environment+SpecialFolder]::Windows)) "SystemApps\$($script:SelfXBrokerFamily)\AppxManifest.xml"
	$item = Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
	if ($null -eq $item -or $item -isnot [IO.FileInfo] -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return '' }
	return $path
}

function Invoke-SelfXSignInRepair {
	param([datetime]$NowUtc = [datetime]::UtcNow)
	$status = ConvertFrom-SelfXDsregText (Get-SelfXDsregText)
	if ($null -eq $status.Joined) { Write-SelfXLog 'The state of the device registration could not be read; nothing is changed.' Error; return 1 }
	if (-not $status.Joined) { Write-SelfXLog 'The device is not joined to Microsoft Entra ID; nothing is changed.'; return 3 }
	$token = Get-SelfXTokenState -Status $status -NowUtc $NowUtc
	$age = $(if ($status.UpdatedUtc) { ", renewed $([Math]::Round(($NowUtc - $status.UpdatedUtc).TotalHours, 1).ToString([Globalization.CultureInfo]::InvariantCulture)) hours ago" } else { '' })
	Write-SelfXLog "Sign-in token: $token$age."

	Import-SelfXAppxModule
	$packageOk = Test-SelfXBrokerPackage
	Write-SelfXLog "Sign-in package: $(if ($packageOk) { 'in order' } else { 'missing or damaged' })."
	if ($token -cne 'Fresh' -and $packageOk) {
		$hint = Get-SelfXLockHint -NowUtc $NowUtc
		if ($hint -ceq 'New') { Write-SelfXLog 'The user was asked to lock and unlock the PC less than a minute ago; nothing is changed.'; return 10 }
		# Without the saved time the next start would ask the same again: then the repair runs now.
		if ($hint -ceq 'None' -and (Set-SelfXLockHint -NowUtc $NowUtc)) { Write-SelfXLog 'The user is asked to lock and unlock the PC first; nothing is changed.'; return 10 }
	}

	$manifest = Get-SelfXBrokerManifest
	if (-not $manifest) { Write-SelfXLog 'The manifest of the sign-in package is missing in the Windows folder; nothing is changed.' Error; return 1 }
	try {
		Add-AppxPackage -Register $manifest -DisableDevelopmentMode -ForceApplicationShutdown -ErrorAction Stop
		if (-not (Test-SelfXBrokerPackage)) { throw [InvalidOperationException]::new('The package is not in order after the registration.') }
	} catch {
		$cause = $_.Exception.GetBaseException()
		Write-SelfXLog ('The sign-in package could not be registered ({0}, 0x{1:X8}).' -f $cause.GetType().Name, $cause.HResult) Error
		return 1
	}
	[void](Set-SelfXLockHint -Clear)
	Write-SelfXLog 'The sign-in package is registered again.'
	if ($token -cne 'Fresh') { Write-SelfXLog 'Windows had no fresh sign-in token before the repair: if the prompts go on, the support has to check the account and the device in Microsoft Entra ID.' Warning; return 11 }
	return 0
}

$SelfXExitCode = Invoke-SelfXSignInRepair
Write-Output "Sign-in: exit $SelfXExitCode"
exit $SelfXExitCode
