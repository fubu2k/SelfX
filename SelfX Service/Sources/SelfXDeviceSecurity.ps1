<#
.SYNOPSIS
    Reads device security state (Secure Boot, BitLocker, TPM) without the SecureBoot, BitLocker and TrustedPlatformModule modules.

.DESCRIPTION
    Dot-sourced by HealthStatus.ps1 and HealthChecks\Check-Compliance.ps1. Everything here only reads. Confirm-SecureBootUEFI runs in PowerShell 7 only through the Windows
    PowerShell 5.1 compatibility layer and needs administrator rights. The value UEFISecureBootEnabled in
    HKLM\SYSTEM\CurrentControlSet\Control\SecureBoot\State is what Windows itself publishes (checked on Windows 11 build 26300: 1 = on,
    readable without administrator rights, same result as Confirm-SecureBootUEFI run as administrator).
    BitLocker: CIM Win32_EncryptableVolume (root\CIMV2\Security\MicrosoftVolumeEncryption), TPM: CIM Win32_Tpm
    (root\CIMV2\Security\MicrosoftTpm). Both were readable without administrator rights on Windows 11 build 26300 and gave the same
    values as Get-BitLockerVolume and Get-Tpm. The service runs them as SYSTEM.

.NOTES
    Name    : SelfXDeviceSecurity.ps1
    Package : SelfX Service
    Context : User and System, dot-sourced
    Version : 3.1.7

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.7    2026-12-28  fubu2k               Get-SelfXSecureBootCertificateState: state of the Secure Boot certificates of 2023 (read only)
#>

# $true / $false. Throws [System.PlatformNotSupportedException] when the value does not exist (legacy BIOS, as Confirm-SecureBootUEFI).
function Get-SelfXSecureBootEnabled {
	param([string]$Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State')
	$item = $null
	if (Test-Path -LiteralPath $Path) { $item = Get-ItemProperty -LiteralPath $Path -ErrorAction Stop }
	if ($null -eq $item -or $null -eq $item.PSObject.Properties['UEFISecureBootEnabled']) {
		throw [System.PlatformNotSupportedException]::new('Secure Boot state is not available (legacy BIOS).')
	}
	return ([int]$item.UEFISecureBootEnabled -eq 1)
}

# State of the change from the Secure Boot certificates of 2011 to those of 2023, as Windows publishes it in
# HKLM\SYSTEM\CurrentControlSet\Control\SecureBoot\Servicing (Microsoft Support, "Registry key updates for Secure Boot"):
# UEFICA2023Status (REG_SZ: NotStarted, InProgress, Updated), UEFICA2023Error (REG_DWORD, 0 or missing = no error) and
# UEFICA2023ErrorEvent (REG_DWORD, ID of the event in the System log). Only administrators can write there.
# Status is '' when the value is missing or not one of the three; Error and ErrorEvent are 0 when missing.
function Get-SelfXSecureBootCertificateState {
	param([string]$Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\Servicing')
	$item = $null
	if (Test-Path -LiteralPath $Path) { $item = Get-ItemProperty -LiteralPath $Path -ErrorAction Stop }
	$status = ''
	$numbers = @{ UEFICA2023Error = 0; UEFICA2023ErrorEvent = 0 }
	if ($null -ne $item) {
		if ($null -ne $item.PSObject.Properties['UEFICA2023Status']) {
			# The fixed spelling of the list is returned, never the text of the registry.
			$status = "$(@('NotStarted', 'InProgress', 'Updated') | Where-Object { $_ -eq "$($item.UEFICA2023Status)" } | Select-Object -First 1)"
		}
		foreach ($name in @($numbers.Keys)) {
			# PowerShell 7 returns a REG_DWORD as UInt32 (an HRESULT has the highest bit set).
			if ($null -ne $item.PSObject.Properties[$name] -and ($item.$name -is [uint32] -or $item.$name -is [int])) { $numbers[$name] = $item.$name }
		}
	}
	return [pscustomobject]@{ Status = $status; Error = $numbers.UEFICA2023Error; ErrorEvent = $numbers.UEFICA2023ErrorEvent }
}

# BitLocker volumes (one object per Win32_EncryptableVolume): MountPoint, VolumeType (OperatingSystem, FixedData, Removable),
# ProtectionStatus (On, Off, Unknown) and VolumeStatus (as Get-BitLockerVolume). Throws when the class cannot be read.
function Get-SelfXBitLockerVolumes {
	$types = @{ 0 = 'OperatingSystem'; 1 = 'FixedData'; 2 = 'Removable' }
	$protection = @{ 0 = 'Off'; 1 = 'On'; 2 = 'Unknown' }
	$conversion = @{ 0 = 'FullyDecrypted'; 1 = 'FullyEncrypted'; 2 = 'EncryptionInProgress'; 3 = 'DecryptionInProgress'; 4 = 'EncryptionPaused'; 5 = 'DecryptionPaused' }
	foreach ($volume in @(Get-CimInstance -Namespace 'root\CIMV2\Security\MicrosoftVolumeEncryption' -ClassName Win32_EncryptableVolume -ErrorAction Stop)) {
		[pscustomobject]@{
			MountPoint       = "$($volume.DriveLetter)"
			VolumeType       = if ($null -ne $volume.VolumeType -and $types.ContainsKey([int]$volume.VolumeType)) { $types[[int]$volume.VolumeType] } else { 'Unknown' }
			ProtectionStatus = if ($null -ne $volume.ProtectionStatus -and $protection.ContainsKey([int]$volume.ProtectionStatus)) { $protection[[int]$volume.ProtectionStatus] } else { $null }
			VolumeStatus     = if ($null -ne $volume.ConversionStatus -and $conversion.ContainsKey([int]$volume.ConversionStatus)) { $conversion[[int]$volume.ConversionStatus] } else { $null }
		}
	}
}

# TPM: TpmPresent (a Win32_Tpm instance exists) and TpmReady (enabled, activated and owned). Throws when the class cannot be read.
function Get-SelfXTpmStatus {
	$tpm = @(Get-CimInstance -Namespace 'root\CIMV2\Security\MicrosoftTpm' -ClassName Win32_Tpm -ErrorAction Stop) | Select-Object -First 1
	if ($null -eq $tpm) { return [pscustomobject]@{ TpmPresent = $false; TpmReady = $false } }
	[pscustomobject]@{
		TpmPresent = $true
		TpmReady   = [bool]($tpm.IsEnabled_InitialValue -and $tpm.IsActivated_InitialValue -and $tpm.IsOwned_InitialValue)
	}
}
