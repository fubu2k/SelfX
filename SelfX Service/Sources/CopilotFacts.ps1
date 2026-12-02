<#
.SYNOPSIS
    Collects the facts for the optional hand-over to Copilot Chat from the device status that SelfX already shows
    (read only, no new queries of the device except the local values named below).

.DESCRIPTION
    Get-SelfXCopilotFacts returns the facts table that New-SelfXCopilotPrompt (CopilotPrompt.ps1) accepts. It reads
    only local, cheap values: the registry values of the Windows version, the boot time of the process clock, the
    fixed drives (name, size, free space) and the rows of the device status that the window has already collected.
    It starts no process, opens no network connection and writes nothing.

    From the device status only the technical check Id, the state (OK, Pending, Error, Unknown) and the detail text
    are taken. The detail text is cleaned by the prompt builder (placeholders for names, addresses and identifiers).
    Information items of the System information page (computer name, user name, addresses, serial numbers, ...)
    are never used.

.NOTES
    Name    : CopilotFacts.ps1
    Package : SelfX Service
    Context : GUI helper (signed-in user), functions only
    Version : 3.1.1

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-28  fubu2k               -TerminalServer (no kinds of connection) and -ServerFacts (Windows, uptime, drives, status rows of the server)
    3.1.1    2026-12-01  fubu2k               Empty catch blocks write one fixed line to the log (the type of the exception, never its text) when the log function exists.
    3.1.1    2026-12-02  fubu2k               The Windows name comes from the product type and the build (Get-SelfXCopilotWindowsName), never from ProductName, which
                                              still says "Windows 10" on Windows 11. A name that cannot be made is left out.
    3.1.1    2026-12-02  fubu2k               Status rows: "C::" (drive letter plus the colon of the detail format) becomes "C:".
#>

function Get-SelfXCopilotWindowsName {
	<#
	.SYNOPSIS
	    Name of Windows from the product type and the build number (pure function). The registry value ProductName is not used: Windows 11
	    keeps "Windows 10" in it. WinNT (workstation) from build 22000 is Windows 11, below it Windows 10; ServerNT and LanmanNT are named
	    by their build (20348 = 2022, 26100 = 2025), any other server build is "Windows Server" without a year. An empty name is returned
	    when the product type or the build cannot be read or is not a number.
	#>
	param([AllowNull()][AllowEmptyString()][string]$ProductType, [AllowNull()]$BuildNumber)
	$build = 0
	if (-not [int]::TryParse("$BuildNumber".Trim(), [ref]$build) -or $build -lt 10240) { return '' }
	$type = "$ProductType".Trim()
	if ($type -ieq 'WinNT') { if ($build -ge 22000) { return 'Windows 11' } else { return 'Windows 10' } }
	if ($type -ieq 'ServerNT' -or $type -ieq 'LanmanNT') {
		if ($build -eq 20348) { return 'Windows Server 2022' }
		if ($build -eq 26100) { return 'Windows Server 2025' }
		return 'Windows Server'
	}
	return ''
}

function ConvertTo-SelfXCopilotStatusRows {
	<#
	.SYNOPSIS
	    Turns the health items of the window (Status, HealthId, HealthName, Detail) into status rows.
	    Items without a technical check Id are skipped.
	#>
	param(
		[object[]]$HealthItems = @(),
		[bool]$IncludeAppNames = $true
	)
	$rows = New-Object System.Collections.Generic.List[object]
	foreach ($item in @($HealthItems)) {
		if ($null -eq $item) { continue }
		if (-not ($item.PSObject.Properties.Name -contains 'HealthId')) { continue }
		$id = "$($item.HealthId)"
		if ($id -notmatch '^[A-Za-z0-9_.-]{1,60}$') { continue }
		$state = switch ("$($item.Status)".ToLowerInvariant()) { 'ok' { 'OK' } 'pending' { 'Pending' } 'error' { 'Error' } default { 'Unknown' } }
		$name = $id
		if ($item.PSObject.Properties.Name -contains 'HealthName' -and "$($item.HealthName)" -match '^[A-Za-z0-9 _.():-]{1,60}$') { $name = "$id ($($item.HealthName))" }
		$detail = ''
		# The text stays as the window shows it (language of the window). Only a doubled colon after a drive letter is fixed: the detail
		# texts of the checks write "<drive>: " and the drive is already "C:" ("C:: 43.6% used").
		if ($item.PSObject.Properties.Name -contains 'Detail') { $detail = ("$($item.Detail)" -replace '(?<![A-Za-z0-9:])([A-Za-z]):{2}(?=\s|$)', '$1:') }
		# The details of the company apps row name the apps ("Teams (error 0x...)"): without app names only the state stays.
		if (-not $IncludeAppNames -and $id -eq 'Applications') { $detail = '' }
		$rows.Add(@{ Name = $name; State = $state; Detail = $detail })
		if ($rows.Count -ge 40) { break }
	}
	return $rows.ToArray()
}

function Get-SelfXCopilotDiskFacts {
	# Fixed drives only: drive letter, percent used, free space in GB (no labels, no paths).
	$disks = New-Object System.Collections.Generic.List[object]
	try {
		foreach ($drive in [System.IO.DriveInfo]::GetDrives()) {
			if ($drive.DriveType -ne [System.IO.DriveType]::Fixed -or -not $drive.IsReady) { continue }
			$letter = "$($drive.Name)".Substring(0, 2)
			if ($letter -notmatch '^[A-Za-z]:$' -or $drive.TotalSize -le 0) { continue }
			$used = [int][math]::Round(100 * ($drive.TotalSize - $drive.TotalFreeSpace) / $drive.TotalSize)
			$disks.Add(@{ Drive = $letter; UsedPercent = [math]::Min([math]::Max($used, 0), 100); FreeGB = [int][math]::Floor($drive.TotalFreeSpace / 1GB) })
			if ($disks.Count -ge 6) { break }
		}
	}
	catch { if (Get-Command -Name Write-SelfXLog -ErrorAction SilentlyContinue) { Write-SelfXLog (('Copilot facts: the fixed drives could not be read ({0}).') -f $_.Exception.GetType().Name) 'Warning' } }
	return $disks.ToArray()
}

function ConvertTo-SelfXCopilotNetworkFacts {
	<#
	.SYNOPSIS
	    Network facts from already read local values (pure function): connection types (object with Lan, WiFi, Wwan),
	    VPN (bool) and the proxy settings of the user (object with ProxyEnable, ProxyServer, AutoConfigURL).
	    No address, name or proxy server reaches the result, only the kinds.
	#>
	param($Connections, [bool]$Vpn = $false, $ProxySettings)
	$result = @{}
	$kinds = New-Object System.Collections.Generic.List[string]
	if ($Connections) {
		if ($Connections.Lan -eq $true) { $kinds.Add('LAN') }
		if ($Connections.WiFi -eq $true) { $kinds.Add('Wi-Fi') }
		if ($Connections.Wwan -eq $true) { $kinds.Add('Mobile') }
	}
	if ($Vpn) { $kinds.Add('VPN') }
	if ($kinds.Count) { $result.Connection = $kinds.ToArray() }
	if ($null -ne $ProxySettings) {
		$manual = $false
		$enable = 0
		if ([int]::TryParse("$($ProxySettings.ProxyEnable)", [ref]$enable) -and $enable -eq 1 -and -not [string]::IsNullOrWhiteSpace("$($ProxySettings.ProxyServer)")) { $manual = $true }
		if ($manual) { $result.Proxy = 'Manual' }
		elseif (-not [string]::IsNullOrWhiteSpace("$($ProxySettings.AutoConfigURL)")) { $result.Proxy = 'Script' }
		else { $result.Proxy = 'None' }
	}
	return $result
}

function Get-SelfXCopilotNetworkFacts {
	# Reads the local values (adapters, VPN profiles, proxy settings of the user). No network access, no
	# internet test. Needs the functions of SystemInfo.ps1 and SelfXNetwork.ps1; without them nothing is returned.
	if (-not (Get-Command Get-SelfXConnectionTypes -ErrorAction SilentlyContinue)) { return @{} }
	try {
		$adapters = @(Invoke-SelfXSafe { Get-SelfXNetAdapters })
		$connections = Get-SelfXConnectionTypes -Adapters $adapters -GatewayIndexes @(Get-SelfXGatewayInterfaceIndexes)
		$vpn = [bool](Test-SelfXVpnConnection)
		$proxy = Invoke-SelfXSafe { Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction Stop }
		return (ConvertTo-SelfXCopilotNetworkFacts -Connections $connections -Vpn $vpn -ProxySettings $proxy)
	}
	catch { return @{} }
}

function Get-SelfXCopilotFacts {
	<#
	.SYNOPSIS
	    Facts table for New-SelfXCopilotPrompt: Windows version, SelfX version and language, uptime, disks and the
	    device status rows. Every part is optional; a part that cannot be read is left out.
	#>
	param(
		[object[]]$HealthItems = @(),
		[string]$SelfXVersion = '',
		[string]$Language = '',
		[bool]$IncludeAppNames = $true,
		# Environment_Mode TerminalServer: no kinds of connection (LAN, Wi-Fi, mobile, VPN).
		[bool]$TerminalServer = $false,
		# Facts of the class Server (Windows, uptime, drives, status rows); false for a normal user on a terminal server.
		[bool]$ServerFacts = $true
	)
	$facts = @{}
	if ($SelfXVersion) { $facts.SelfXVersion = $SelfXVersion }
	if ($Language) { $facts.Language = $Language }
	if ($ServerFacts) { Add-SelfXCopilotServerFacts -Facts $facts -HealthItems $HealthItems -IncludeAppNames $IncludeAppNames }
	$network = Get-SelfXCopilotNetworkFacts
	if ($TerminalServer) { $network.Remove('Connection') }
	foreach ($key in @($network.Keys)) { $facts[$key] = $network[$key] }
	return $facts
}

function Add-SelfXCopilotServerFacts {
	# Facts of the class Server: Windows version, uptime, fixed drives and the device status rows.
	param([hashtable]$Facts, [object[]]$HealthItems = @(), [bool]$IncludeAppNames = $true)
	$facts = $Facts
	try {
		$cv = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop
		# The name comes from the product type and the build, not from ProductName ("Windows 10 Pro" on Windows 11).
		$productType = ''
		if (Get-Command -Name Get-SelfXWindowsProductType -ErrorAction SilentlyContinue) { $productType = Get-SelfXWindowsProductType }
		$windowsName = Get-SelfXCopilotWindowsName -ProductType $productType -BuildNumber $cv.CurrentBuildNumber
		if ($windowsName) { $facts.WindowsEdition = $windowsName }
		if ($cv.DisplayVersion) { $facts.WindowsVersion = "$($cv.DisplayVersion)" }
		if ($cv.CurrentBuildNumber) { $facts.WindowsBuild = ('{0}.{1}' -f $cv.CurrentBuildNumber, [int]$cv.UBR) }
	}
	catch { if (Get-Command -Name Write-SelfXLog -ErrorAction SilentlyContinue) { Write-SelfXLog (('Copilot facts: the Windows version could not be read ({0}).') -f $_.Exception.GetType().Name) 'Warning' } }
	try { $facts.UptimeDays = [math]::Floor([Environment]::TickCount64 / 86400000) } catch { if (Get-Command -Name Write-SelfXLog -ErrorAction SilentlyContinue) { Write-SelfXLog (('Copilot facts: the uptime could not be read ({0}).') -f $_.Exception.GetType().Name) 'Warning' } }
	$disks = @(Get-SelfXCopilotDiskFacts)
	if ($disks.Count) { $facts.Disks = $disks }
	$status = @(ConvertTo-SelfXCopilotStatusRows -HealthItems $HealthItems -IncludeAppNames $IncludeAppNames)
	if ($status.Count) { $facts.Status = $status }
}
