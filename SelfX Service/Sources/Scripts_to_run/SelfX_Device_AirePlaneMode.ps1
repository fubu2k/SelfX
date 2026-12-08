<#
.SYNOPSIS
    Restart the network adapters that connect the device, to refresh connectivity.

.DESCRIPTION
    Runs non-interactively as LOCAL SYSTEM through the local SelfX service and named pipe
    "SelfX.Service". Restarts the physical network adapters (cable and Wi-Fi) that are up or
    disconnected, without confirmation: adapters that are disabled or hidden stay untouched,
    and so do virtual adapters (Hyper-V switches, VPN and other tunnel drivers, Bluetooth).
    In a virtual machine the network adapters are no physical adapters; then the adapters that
    are up and carry a default route are restarted instead (never Hyper-V host switches, VPN or
    Bluetooth adapters). Does not toggle the Windows airplane-mode setting. Active network
    traffic and remote connections are interrupted for a few seconds.
    The restart needs SeLoadDriverPrivilege; the service keeps it for this script only.
    After the restarts the script waits a limited time (SelfXNetwork.ps1) until the adapters
    that were up are up again; when none was up, until the first one is up. An adapter that was
    disconnected and stays disconnected gets an information line, no error. Logs one line per
    adapter (name and description; no IP or MAC address) and the number of adapters that are
    up again to ProgramData\SelfXService\Logs (SelfXLog.ps1).
    Exit 0 = at least one adapter was restarted and is up again; exit 1 = no adapter to
    restart, or none was restarted, or none is up again in time.

.NOTES
    Name    : SelfX_Device_AirePlaneMode.ps1
    Package : SelfX Service
    Context : System
    Version : 3.1.2

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    1.0.0    2022-10-04  Damien Van Robaeys   Initial version (SelfX Standard / SelfX Admin)
    3.1.1    2026-12-02  fubu2k               B47: only physical adapters with status Up; wait until they are up again;
                                              exit 0 only when at least one is up again; a refused restart is logged as
                                              access denied
    3.1.1    2026-12-02  fubu2k               B47: also physical adapters that are disconnected; the wait ends when those that were up
                                              are up again; an adapter that stays disconnected gets an information line, no error
    3.1.2    2026-12-08  fubu2k               Comments only: folders ProgramFiles\SelfXService and ProgramData\SelfXService
#>

# Logging to ProgramData\SelfXService\Logs (SelfXLog.ps1 in the install folder); the action also works without it.
$SelfXLogScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'SelfXLog.ps1'
if (Test-Path -LiteralPath $SelfXLogScript) { . $SelfXLogScript; Initialize-SelfXLog -Component ([IO.Path]::GetFileNameWithoutExtension($PSCommandPath)) }
else { function Write-SelfXLog { param($Message, $Level) } }
trap { Write-SelfXLog "Failed: $($_.Exception.Message)" Error; break }

# Selects the adapters to restart from the objects of Get-SelfXNetAdapters (SelfXNetwork.ps1) and the interface indexes with a default route.
function Select-SelfXRestartAdapters {
	param([object[]]$Adapters = @(), [int[]]$GatewayIndexes = @())
	# Physical adapters (hardware interface, not virtual) that are up or disconnected: cable and Wi-Fi of the device, also a Wi-Fi that
	# hangs or a cable without link. Disabled and hidden adapters stay as they are.
	$physical = @($Adapters | Where-Object { $_ -and "$($_.Status)" -in @('Up', 'Disconnected') -and $_.HardwareInterface -eq $true -and $_.Virtual -ne $true })
	if ($physical.Count) { return $physical }
	# Virtual machine: its network adapters are no hardware interfaces. Restart those that are up and connect the device.
	$up = @($Adapters | Where-Object { $_ -and "$($_.Status)" -eq 'Up' })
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
		Write-SelfXLog 'No network adapter to restart was found (no physical adapter is up or disconnected).' Warning
		Write-Output 'No network adapter to restart was found.'
		exit 1
	}
	$restarted = @()
	foreach ($adapter in $adapters) {
		try {
			Restart-SelfXNetAdapter -Adapter $adapter
			$restarted += $adapter
			$before = if ("$($adapter.Status)" -eq 'Up') { 'up' } else { 'disconnected' }
			Write-SelfXLog "Restarted '$($adapter.Name)' ($($adapter.InterfaceDescription)), was $before."
		} catch {
			$reason = if (Test-SelfXAccessDenied $_.Exception) { 'access denied (the right to restart network adapters is missing)' } else { $_.Exception.Message }
			Write-SelfXLog "Could not restart '$($adapter.Name)': $reason" Error
		}
	}
	$upAgain = @()
	if ($restarted.Count) {
		# Wait for the adapters that were up; when none was up, until the first one is up.
		$wasUp = @($restarted | Where-Object { "$($_.Status)" -eq 'Up' } | ForEach-Object { "$($_.Name)" })
		$upAgain = @(Wait-SelfXNetAdapterUp -Names @($restarted | ForEach-Object { "$($_.Name)" }) -RequiredNames $wasUp)
	}
	foreach ($adapter in $restarted) {
		if ($upAgain -contains "$($adapter.Name)") { continue }
		if ("$($adapter.Status)" -eq 'Up') {
			Write-SelfXLog "'$($adapter.Name)' was up before, but is not up again after $Script:SelfXNetAdapterUpTimeoutSeconds s." Error
		} else {
			Write-SelfXLog "'$($adapter.Name)' was disconnected before and is still not connected."
		}
	}
	Write-Output "$($upAgain.Count) of $($adapters.Count) network adapter(s) restarted and up again."
	Write-SelfXLog "Finished: $($upAgain.Count) of $($adapters.Count) adapter(s) restarted and up again ($($restarted.Count) restarted)."
	if ($upAgain.Count -ge 1) { exit 0 }
	exit 1
}
