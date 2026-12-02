<#
.SYNOPSIS
    Restart the network adapters that connect the device, to refresh connectivity.

.DESCRIPTION
    Runs non-interactively as LOCAL SYSTEM through the local SelfX service and named pipe
    "SelfX.Service". Restarts the physical network adapters (cable and Wi-Fi) that are up,
    without confirmation: adapters that are disconnected, disabled or hidden stay untouched,
    and so do virtual adapters (Hyper-V switches, VPN and other tunnel drivers, Bluetooth).
    In a virtual machine the network adapters are no physical adapters; then the adapters that
    are up and carry a default route are restarted instead (never Hyper-V host switches, VPN or
    Bluetooth adapters). Does not toggle the Windows airplane-mode setting. Active network
    traffic and remote connections are interrupted for a few seconds.
    The restart needs SeLoadDriverPrivilege; the service keeps it for this script only.
    After the restarts the script waits a limited time (SelfXNetwork.ps1) until the adapters
    are up again. Logs one line per adapter (name and description; no IP or MAC address) and
    the number of adapters that are up again to ProgramData\SelfX\Logs (SelfXLog.ps1).
    Exit 0 = at least one adapter was restarted and is up again; exit 1 = no adapter to
    restart, or none was restarted, or none is up again in time.

.NOTES
    Name    : SelfX_Device_AirePlaneMode.ps1
    Package : SelfX Service
    Context : System
    Version : 2.6.1

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    1.0.0    2022-10-04  Damien Van Robaeys   Initial version (SelfX Standard / SelfX Admin)
    2.6.1    2026-12-02  fubu2k               B47: only physical adapters with status Up; wait until they are up again;
                                              exit 0 only when at least one is up again; a refused restart is logged as
                                              access denied
#>

# Logging to ProgramData\SelfX\Logs (SelfXLog.ps1 in the install folder); the action also works without it.
$SelfXLogScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXLog.ps1'
if (Test-Path -LiteralPath $SelfXLogScript) { . $SelfXLogScript; Initialize-SelfXLog -Component ([IO.Path]::GetFileNameWithoutExtension($PSCommandPath)) }
else { function Write-SelfXLog { param($Message, $Level) } }
trap { Write-SelfXLog "Failed: $($_.Exception.Message)" Error; break }

# Selects the adapters to restart from the objects of Get-SelfXNetAdapters (SelfXNetwork.ps1) and the interface indexes with a default route.
function Select-SelfXRestartAdapters {
	param([object[]]$Adapters = @(), [int[]]$GatewayIndexes = @())
	# Only adapters that are up: a disconnected Wi-Fi or a cable without link gains nothing; disabled and hidden adapters stay as they are.
	$up = @($Adapters | Where-Object { $_ -and "$($_.Status)" -eq 'Up' })
	# Physical adapters (hardware interface, not virtual): cable and Wi-Fi of the device.
	$physical = @($up | Where-Object { $_.HardwareInterface -eq $true -and $_.Virtual -ne $true })
	if ($physical.Count) { return $physical }
	# Virtual machine: its network adapters are no hardware interfaces. Restart those that connect the device.
	return @($up | Where-Object {
		$_.Virtual -ne $true -and ($GatewayIndexes -contains [int]$_.ifIndex) -and
		"$($_.InterfaceDescription)" -notmatch 'Hyper-V Virtual Ethernet Adapter|VPN|AnyConnect|GlobalProtect|Fortinet|WireGuard|Pulse|Zscaler|PANGP|TAP-Windows|Bluetooth'
	})
}

# Dot-sourcing (tests) only defines the function.
if ($MyInvocation.InvocationName -ne '.') {
	. (Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXNetwork.ps1')
	$gateways = @()
	try { $gateways = @(Get-SelfXDefaultRouteInterfaceIndexes) } catch { Write-SelfXLog "Default routes not readable: $($_.Exception.Message)" Warning }
	$adapters = @(Select-SelfXRestartAdapters -Adapters @(Get-SelfXNetAdapters) -GatewayIndexes $gateways)
	if (-not $adapters.Count) {
		Write-SelfXLog 'No network adapter to restart was found (no physical adapter is up).' Warning
		Write-Output 'No network adapter to restart was found.'
		exit 1
	}
	$restarted = @()
	foreach ($adapter in $adapters) {
		try {
			Restart-SelfXNetAdapter -Adapter $adapter
			$restarted += $adapter
			Write-SelfXLog "Restarted '$($adapter.Name)' ($($adapter.InterfaceDescription))."
		} catch {
			$reason = if (Test-SelfXAccessDenied $_.Exception) { 'access denied (the right to restart network adapters is missing)' } else { $_.Exception.Message }
			Write-SelfXLog "Could not restart '$($adapter.Name)': $reason" Error
		}
	}
	$upAgain = @()
	if ($restarted.Count) { $upAgain = @(Wait-SelfXNetAdapterUp -InterfaceIndexes @($restarted | ForEach-Object { [int]$_.ifIndex })) }
	foreach ($adapter in $restarted) {
		if ($upAgain -notcontains [int]$adapter.ifIndex) {
			Write-SelfXLog "'$($adapter.Name)' was restarted but is not up again after $Script:SelfXNetAdapterUpTimeoutSeconds s." Error
		}
	}
	Write-Output "$($upAgain.Count) of $($adapters.Count) network adapter(s) restarted and up again."
	Write-SelfXLog "Finished: $($upAgain.Count) of $($adapters.Count) adapter(s) restarted and up again ($($restarted.Count) restarted)."
	if ($upAgain.Count -ge 1) { exit 0 }
	exit 1
}
