<#
.SYNOPSIS
    Reads network adapters and default routes through CIM and restarts an adapter (no NetAdapter module).

.DESCRIPTION
    Dot-sourced by SystemInfo.ps1 users (SelfX window, status icon, health checks) and by SelfX_Device_AirePlaneMode.ps1 (System).
    The NetAdapter and NetTCPIP modules (Get-NetAdapter, Get-NetRoute, Restart-NetAdapter) run in PowerShell 7 only through the
    Windows PowerShell 5.1 compatibility layer. These functions use the CIM classes of namespace root\StandardCimv2 directly
    (MSFT_NetAdapter, MSFT_NetRoute), which the cmdlets wrap, so no second PowerShell is started.

    The raw CIM class has no Status, ifIndex or media texts. Get-SelfXNetAdapters converts it to objects with the properties that
    the rest of SelfX uses (checked against the output of Get-NetAdapter on Windows 11 build 26300):
      - ifIndex             = InterfaceIndex
      - Status              = Disabled (InterfaceAdminStatus 2), Up (InterfaceOperationalStatus 1),
                              Disconnected (OperationalStatusDownMediaDisconnected), otherwise Down
      - PhysicalMediaType   = text of NdisPhysicalMedium (0 Unspecified, 1 Wireless LAN, 8 Wireless WAN, 9 Native 802.11,
                              10 BlueTooth, 14 802.3)
      - MediaType           = text of NdisMedium (0 802.3, 16 Native 802.11, 19 IP)
      - VlanID              = VLAN tag of the adapter (MSFT_NetAdapter.VlanID, uint16, "the Virtual LAN Identifier set on the
                              network adapter"): a number from 1 to 4094, otherwise $null (0 = no tag, null or a value outside the
                              range = not usable). Measured on Windows 11 build 26300: the class and this field are read by a normal
                              user without an access error; an adapter without a tag gives null. How a tag that a driver keeps in an
                              advanced property of its own reaches this field is not documented and was not measured: such a tag can
                              give no row. A VLAN that the switch port, 802.1X or a Wi-Fi network assigns is not visible on the PC.
    Hidden adapters (removed hardware) are left out, as Get-NetAdapter does by default.
    Reading needs no administrator rights. Restart-SelfXNetAdapter needs them and SeLoadDriverPrivilege: the CIM method disables and
    enables the device through Plug and Play, which refuses the caller without that privilege ("access denied"). The service keeps
    the privilege only for SelfX_Device_AirePlaneMode.ps1 (System). Wait-SelfXNetAdapterUp waits until restarted adapters are up again
    (by name: the interface index may change when an adapter is disabled and enabled).

.NOTES
    Name    : SelfXNetwork.ps1
    Package : SelfX Service
    Context : User (read) and System (restart), dot-sourced
    Version : 3.1.3

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.1    2026-12-02  fubu2k               B47: Wait-SelfXNetAdapterUp (bounded wait until restarted adapters are up again),
                                              Test-SelfXAccessDenied (a refused restart is named as such in the log)
    3.1.1    2026-12-02  fubu2k               B47: Wait-SelfXNetAdapterUp matches adapters by name and ends when the required adapters are up
                                              again, or, without required adapters, when the first one is up
    3.1.2    2026-12-05  fubu2k               V1: ConvertTo-SelfXNetAdapter carries VlanID (MSFT_NetAdapter, read without administrator rights); Get-SelfXVlanIds
                                              returns the VLAN IDs 1 to 4094 of the adapters that are up (pure function)
    3.1.3    2026-12-05  fubu2k               V1: the header names what was measured for VlanID and its limits (comment only)
#>

$Script:SelfXNetworkNamespace = 'root\StandardCimv2'

# VLAN ID of an adapter as a number from 1 to 4094, otherwise $null: 0 means "no tag", an empty, unreadable or out of range value
# (the field is a uint16, a VLAN ID has 12 bits and 0 and 4095 are reserved) is not shown and never guessed.
function ConvertTo-SelfXVlanId {
	param([AllowNull()]$Value)
	$id = 0
	if ($null -eq $Value -or -not [int]::TryParse("$Value", [Globalization.NumberStyles]::None, [Globalization.CultureInfo]::InvariantCulture, [ref]$id)) { return $null }
	if ($id -lt 1 -or $id -gt 4094) { return $null }
	return $id
}

# Converts one MSFT_NetAdapter instance to the object that SelfX uses. The CIM instance stays in the property CimInstance.
function ConvertTo-SelfXNetAdapter {
	param([Parameter(Mandatory = $true)]$CimAdapter)
	$status = 'Down'
	if ([int]$CimAdapter.InterfaceAdminStatus -eq 2) { $status = 'Disabled' }
	elseif ([int]$CimAdapter.InterfaceOperationalStatus -eq 1) { $status = 'Up' }
	elseif ($CimAdapter.OperationalStatusDownMediaDisconnected -eq $true) { $status = 'Disconnected' }
	$physical = [int]$CimAdapter.NdisPhysicalMedium
	$physicalText = switch ($physical) { 0 { 'Unspecified' } 1 { 'Wireless LAN' } 8 { 'Wireless WAN' } 9 { 'Native 802.11' } 10 { 'BlueTooth' } 14 { '802.3' } default { "Ndis$physical" } }
	$medium = [int]$CimAdapter.NdisMedium
	$mediaText = switch ($medium) { 0 { '802.3' } 16 { 'Native 802.11' } 19 { 'IP' } default { "Ndis$medium" } }
	[pscustomobject]@{
		Name               = "$($CimAdapter.Name)"
		InterfaceDescription = "$($CimAdapter.InterfaceDescription)"
		ifIndex            = [int]$CimAdapter.InterfaceIndex
		Status             = $status
		PhysicalMediaType  = $physicalText
		NdisPhysicalMedium = $physical
		MediaType          = $mediaText
		HardwareInterface  = ($CimAdapter.HardwareInterface -eq $true)
		ConnectorPresent   = ($CimAdapter.ConnectorPresent -eq $true)
		Virtual            = ($CimAdapter.Virtual -eq $true)
		VlanID             = ConvertTo-SelfXVlanId $CimAdapter.VlanID
		CimInstance        = $CimAdapter
	}
}

# All visible network adapters. Throws when the CIM class cannot be read (callers decide: SelfX status shows "unknown").
function Get-SelfXNetAdapters {
	$adapters = @(Get-CimInstance -Namespace $Script:SelfXNetworkNamespace -ClassName MSFT_NetAdapter -ErrorAction Stop)
	@($adapters | Where-Object { $_ -and $_.Hidden -ne $true } | ForEach-Object { ConvertTo-SelfXNetAdapter $_ })
}

# VLAN IDs (sorted, without duplicates) of the adapters that are up. Objects of Get-SelfXNetAdapters: only Status Up counts (an adapter
# that is down or disabled keeps its tag but does not carry traffic), only a usable VlanID. No adapter with a tag gives an empty array.
function Get-SelfXVlanIds {
	param([object[]]$Adapters = @())
	$ids = @(foreach ($adapter in @($Adapters)) {
		if ($null -eq $adapter -or "$($adapter.Status)" -ne 'Up') { continue }
		$id = ConvertTo-SelfXVlanId $adapter.VlanID
		if ($null -ne $id) { $id }
	})
	return @($ids | Sort-Object -Unique)
}

# Interface indexes with a default route (IPv4 or IPv6) and a real next hop, i.e. adapters that connect to other networks.
function Get-SelfXDefaultRouteInterfaceIndexes {
	$routes = @(Get-CimInstance -Namespace $Script:SelfXNetworkNamespace -ClassName MSFT_NetRoute -ErrorAction Stop |
		Where-Object { $_.DestinationPrefix -in @('0.0.0.0/0', '::/0') })
	@($routes | Where-Object { "$($_.NextHop)" -notin @('0.0.0.0', '::', '') } | ForEach-Object { [int]$_.InterfaceIndex } | Sort-Object -Unique)
}

# Restarts an adapter that Get-SelfXNetAdapters returned (CIM method Restart of MSFT_NetAdapter, what Restart-NetAdapter calls).
# Only the CIM instance of such an object is used: no name or other text is passed on.
function Restart-SelfXNetAdapter {
	param([Parameter(Mandatory = $true)]$Adapter)
	if (-not $Adapter.CimInstance) { throw 'The adapter has no CIM instance.' }
	[void](Invoke-CimMethod -InputObject $Adapter.CimInstance -MethodName Restart -ErrorAction Stop)
}

# Longest wait for restarted adapters to be up again (a cable link needs about 10 s, a Wi-Fi reconnect longer), and the poll interval.
$Script:SelfXNetAdapterUpTimeoutSeconds = 60
$Script:SelfXNetAdapterUpPollSeconds = 2

# Names (of the given ones) of the adapters that are up within TimeoutSeconds. The wait ends when every name of RequiredNames is up;
# without RequiredNames it ends when the first adapter is up. Adapters are matched by name, because the interface index may change
# when an adapter is disabled and enabled. Polls the CIM class; the number of polls is fixed, so the wait ends also when the clock
# is changed. An unreadable class counts as "not up" for this poll.
function Wait-SelfXNetAdapterUp {
	param([string[]]$Names = @(), [string[]]$RequiredNames = @(), [int]$TimeoutSeconds = $Script:SelfXNetAdapterUpTimeoutSeconds, [int]$PollSeconds = $Script:SelfXNetAdapterUpPollSeconds)
	$watched = @($Names | Where-Object { $_ } | Sort-Object -Unique)
	$required = @($RequiredNames | Where-Object { $watched -contains $_ } | Sort-Object -Unique)
	$up = [Collections.Generic.List[string]]::new()
	$polls = [Math]::Max(1, [int][Math]::Ceiling($TimeoutSeconds / [Math]::Max(1, $PollSeconds)))
	for ($i = 0; $i -lt $polls -and $watched.Count; $i++) {
		# The first look comes after one interval: right after the call the link is still being negotiated.
		Start-Sleep -Seconds $PollSeconds
		$current = @()
		try { $current = @(Get-SelfXNetAdapters) } catch { continue }
		foreach ($adapter in $current) {
			if ($watched -contains "$($adapter.Name)" -and $adapter.Status -eq 'Up' -and -not $up.Contains("$($adapter.Name)")) { $up.Add("$($adapter.Name)") }
		}
		if ($required.Count) { if (@($required | Where-Object { -not $up.Contains($_) }).Count -eq 0) { break } }
		elseif ($up.Count) { break }
	}
	return @($up)
}

# True when an error of Restart-SelfXNetAdapter is a refusal for missing rights (CIM AccessDenied, Win32 or WMI access denied).
function Test-SelfXAccessDenied {
	param($Exception)
	for ($e = $Exception; $e; $e = $e.InnerException) {
		if ($e -is [UnauthorizedAccessException]) { return $true }
		if ("$($e.PSObject.Properties['NativeErrorCode'].Value)" -eq 'AccessDenied') { return $true }
		if ($e.HResult -in @(0x80070005, 0x80041003)) { return $true }
	}
	return $false
}
