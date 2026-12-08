<#
.SYNOPSIS
    Local check of the Intune compliance criteria for the SelfX "Compliance" row.
.DESCRIPTION
    Intune evaluates device compliance in the cloud; Windows stores no local compliance state
    that SelfX could read. This script checks the same device criteria that a typical Intune
    Windows compliance policy requires, so the user sees which local setting would make the
    device non-compliant. The authoritative status remains the one in the Company Portal.

    Runs read-only as SYSTEM through the SelfX service (HealthStatus.ps1, <Compliance> element in
    Health_Config.xml). It changes nothing, does not prompt and starts no other process.
    Align the $Require settings below with the Intune compliance policy of the organization.

    Output : the last line is shown as detail on the status card. When a criterion is not met, one line "SELFX-CAUSES: <ids>" comes
             before it (ids separated by commas, in a fixed order: Enrollment, BitLocker, SecureBoot, Tpm, Firewall, Defender,
             Signatures, OsVersion, Unreadable; Unreadable = a criterion could not be read). HealthStatus.ps1 reads it, only for the row
             Compliance and only with these ids, so that the window offers the repair "load virus signatures" only when the signatures
             are a cause (Health_Config.xml, Remediation Causes). It grants nothing. Keep the line when you adapt this script.
    Exit   : 0 = all criteria met (OK); 1 = at least one criterion not met (shown as a warning).
    Logs the result to ProgramData\SelfXService\Logs (SelfXLog.ps1 in the install folder).
.NOTES
    Name    : Check-Compliance.ps1
    Package : SelfX Service
    Context : SYSTEM (SelfX service, health check)
    Version : 2.7.1
    Author  : Wolfgang Baeck (Swisscom)

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    2.7.0    2026-12-03  fubu2k               B23: line SELFX-CAUSES with the causes of the criteria that are not met (machine readable).
    2.7.1    2026-12-08  fubu2k               Comments only: folders ProgramFiles\SelfXService and ProgramData\SelfXService
#>

$ErrorActionPreference = 'Stop'

# Logging to ProgramData\SelfXService\Logs (writes no output, so the result line stays the last line of stdout).
$SelfXLogScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXLog.ps1'
if (Test-Path -LiteralPath $SelfXLogScript) { . $SelfXLogScript; Initialize-SelfXLog -Component 'Check-Compliance' }
else { function Write-SelfXLog { param($Message, $Level) } }

# Criteria of the Intune compliance policy. $false = not checked.
$Require = @{
    Enrollment = $true    # Device is enrolled in Intune (MDM)
    BitLocker  = $true    # Device Health: BitLocker (system drive protected)
    SecureBoot = $true    # Device Health: Secure Boot enabled
    Tpm        = $true    # System Security: Trusted Platform Module
    Firewall   = $true    # System Security: Firewall (all profiles)
    Defender   = $true    # System Security: Antivirus, Antispyware, Defender, real-time protection
    Signatures = $true    # System Security: Defender security intelligence up to date
}
# Minimum OS version, for example '10.0.22631'; empty = not checked.
$MinimumOSVersion = ''

$Failed = New-Object System.Collections.Generic.List[string]
$Passed = New-Object System.Collections.Generic.List[string]
# Causes of the criteria that are not met (id of the criterion; Unreadable for a criterion that could not be read).
$Causes = New-Object System.Collections.Generic.HashSet[string]
$CauseOrder = @('Enrollment', 'BitLocker', 'SecureBoot', 'Tpm', 'Firewall', 'Defender', 'Signatures', 'OsVersion', 'Unreadable')

function Test-Criterion {
    param([string]$Name, [string]$Cause, [scriptblock]$Test)
    try {
        $problem = & $Test
        if ($problem) { $Failed.Add("$Name ($problem)"); [void]$Causes.Add($Cause) } else { $Passed.Add($Name) }
    } catch { $Failed.Add("$Name (not readable: $($_.Exception.Message))"); [void]$Causes.Add('Unreadable') }
}

if ($Require.Enrollment) {
    Test-Criterion 'Intune enrollment' 'Enrollment' {
        $enrolled = @(Get-ChildItem -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Enrollments' -ErrorAction Stop | ForEach-Object {
            $values = Get-ItemProperty -LiteralPath $_.PSPath -ErrorAction SilentlyContinue
            if ($values.ProviderID -eq 'MS DM Server' -and "$($values.EnrollmentState)" -eq '1') { $_ }
        })
        if (-not $enrolled.Count) { 'not enrolled' }
    }
}

if ($Require.BitLocker) {
    Test-Criterion 'BitLocker' 'BitLocker' {
        . (Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXDeviceSecurity.ps1')
        $volume = @(Get-SelfXBitLockerVolumes | Where-Object { $_.MountPoint -eq $env:SystemDrive }) | Select-Object -First 1
        if (-not $volume) { throw "$env:SystemDrive not found" }
        if ("$($volume.ProtectionStatus)" -ne 'On') { "$env:SystemDrive protection $($volume.ProtectionStatus)" }
    }
}

if ($Require.SecureBoot) {
    Test-Criterion 'Secure Boot' 'SecureBoot' {
        . (Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXDeviceSecurity.ps1')
        $secureBoot = $false
        try { $secureBoot = Get-SelfXSecureBootEnabled }
        catch [System.PlatformNotSupportedException] { return 'not supported (legacy BIOS)' }
        if (-not $secureBoot) { 'off' }
    }
}

if ($Require.Tpm) {
    Test-Criterion 'TPM' 'Tpm' {
        . (Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXDeviceSecurity.ps1')
        $tpm = Get-SelfXTpmStatus
        if (-not $tpm.TpmPresent) { 'not present' } elseif (-not $tpm.TpmReady) { 'not ready' }
    }
}

if ($Require.Firewall) {
    Test-Criterion 'Firewall' 'Firewall' {
        $off = @(Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop | Where-Object { "$($_.Enabled)" -ne 'True' })
        if ($off.Count) { 'off: ' + (($off | ForEach-Object { $_.Name }) -join ', ') }
    }
}

if ($Require.Defender -or $Require.Signatures) {
    $mp = $null
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXDefender.ps1')
    try { $mp = Get-SelfXDefenderStatus } catch { $Failed.Add("Defender (not readable: $($_.Exception.Message))"); [void]$Causes.Add('Unreadable') }
    if ($mp -and $Require.Defender) {
        Test-Criterion 'Defender' 'Defender' {
            $off = @()
            if (-not $mp.AMServiceEnabled) { $off += 'service' }
            if (-not $mp.AntivirusEnabled) { $off += 'antivirus' }
            if (-not $mp.AntispywareEnabled) { $off += 'antispyware' }
            if (-not $mp.RealTimeProtectionEnabled) { $off += 'real-time protection' }
            if ($off.Count) { 'off: ' + ($off -join ', ') }
        }
    }
    if ($mp -and $Require.Signatures) {
        Test-Criterion 'Defender signatures' 'Signatures' {
            if ($mp.DefenderSignaturesOutOfDate) { "out of date, $($mp.AntivirusSignatureAge) day(s) old" }
        }
    }
}

if ($MinimumOSVersion) {
    Test-Criterion 'OS version' 'OsVersion' {
        $current = [Environment]::OSVersion.Version
        $build = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name CurrentBuildNumber -ErrorAction Stop).CurrentBuildNumber
        $os = [version]('{0}.{1}.{2}' -f $current.Major, $current.Minor, $build)
        if ($os -lt [version]$MinimumOSVersion) { "$os is lower than $MinimumOSVersion" }
    }
}

if ($Failed.Count) {
    $text = 'Not met: ' + ($Failed -join '; ') + '. Status in Intune: see Company Portal.'
    Write-SelfXLog $text Warning
    # Machine readable causes first, the sentence last (the last line is the detail of the card).
    $causeLine = 'SELFX-CAUSES: ' + (@($CauseOrder | Where-Object { $Causes.Contains($_) }) -join ',')
    Write-Output $causeLine
    Write-Output $text
    exit 1
}
$text = 'Local compliance criteria met: ' + ($Passed -join ', ') + '. Authoritative status: Company Portal.'
Write-SelfXLog $text
Write-Output $text
exit 0
