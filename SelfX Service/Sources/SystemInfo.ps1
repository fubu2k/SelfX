<#
.SYNOPSIS
    Collects read-only information about the device for the "System information" tab of SelfX.

.DESCRIPTION
    Gathers device, Windows, user/management and network details that the support desk usually asks for
    (computer name, serial number, OS build, Entra ID / Intune state, IP addresses, VPN, internet access, ...).
    The result is a list of objects with Category, Property and Value that the GUI shows grouped by category
    and that can be copied or exported as TXT, HTML, CSV or JSON.

    Labels are passed in with -Text (a hashtable built from the language file by Get-SelfXSystemInfoTexts).
    Missing labels fall back to the English defaults defined in this script, so the collector also works
    on its own.

    Based on the idea and data points of the "System Information Tool" by Jannik Reinhard
    (https://github.com/JayRHa/windows-system-information, MIT License, Copyright (c) 2026 Jannik Reinhard).

    This script only reads information. It does not change, restart or sign out anything.
    -IncludeHealth also requests the local service health report. Administrators may configure
    extension scripts for this report; they must be read-only. The built-in collector does not
    query Intune online. The built-in network access is the TCP internet test and the optional connection check
    (Network_Test_Config.xml), which can also open and close a TCP connection to the file servers of the network drives.

.NOTES
    Name    : SystemInfo.ps1
    Package : SelfX Service
    Context : User (dot-sourced by Self_X.ps1 and SelfX_Tray.ps1, run in a background runspace)
    Version : 3.1.16

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               Connection check with verdict: targets get Group (Local, Internet, Microsoft, Company) and Kind (Vpn, Intranet), up to 12 targets,
                                              four group rows and one result sentence (pure function Get-SelfXConnectionVerdict), 15 second limit, setting HostNames
    3.1.0    2026-11-27  fubu2k               Health rows carry UserRemediation (part of a repair that SelfX runs in the context of the user)
    3.1.0    2026-11-28  fubu2k               Get-SelfXSystemInfo -ServerRows (rows of the class Server) and -TerminalServer (no kinds of connection); what is
                                              not shown is not read. Status request answered UNAVAILABLE TerminalServer: no status rows
    3.1.0    2026-11-28  fubu2k               Row "Company apps": a known error code of an app gets a short explanation with a tip in the language of the
                                              user (texts AppError_<code>, Add-SelfXAppErrorText); unknown codes stay as they are
    3.1.0    2026-11-29  fubu2k               Health rows carry SettingsPage (repair that only opens a page of the Settings app)
    3.1.0    2026-11-28  fubu2k               Row "Company apps": a download stalled for a long time gets a short note (AppStalled_Note); the apps for the
                                              retry of one app (Apps: ID, name, problem) are passed on to the window
    3.1.0    2026-11-29  fubu2k               Row SearchIndex (Windows search): text in the language of the user from Reason (Health_SearchIndex_*);
                                              FixBlocked and FixBlockedUntil are passed on to the window
    3.1.1    2026-12-02  fubu2k               Windows name from Win32_OperatingSystem.Caption through ConvertTo-SelfXWindowsName (pure function, also used
                                              for the text for Copilot Chat): "Microsoft " removed, only a plain name that starts with Windows, else empty
    3.1.1    2026-12-02  fubu2k               Error text of the status job (Message): absolute paths replaced by <path>, control characters removed, 200
                                              characters at most (ConvertTo-SelfXStatusMessage, pure function)
    3.1.2    2026-12-03  fubu2k               B22: health rows carry DetailText, a sentence in the language of the user built from the technical detail
                                              (ConvertTo-SelfXHealthPlainText, texts HealthText_*); Detail and Value stay the technical text
    3.1.3    2026-12-03  fubu2k               B22-S: text of a script check of the company is shown only when the row carries DetailSource = 'Script' (set by HealthStatus.ps1);
                                              the list of SelfX messages that was used to guess it is removed
    3.1.4    2026-12-03  fubu2k               B23: the row Compliance carries Advice (Get-SelfXComplianceAdvice, texts HealthAdvice_Compliance_*): what to do for the
                                              causes that the repair "load virus signatures" cannot fix; row, Causes and Remediation are read only
    3.1.5    2026-12-03  fubu2k               B23 review: Get-SelfXComplianceAdvice gives a text for the status Pending only; with Error (check script crashed or timed out) nothing was checked
    3.1.6    2026-12-03  fubu2k               C13: control characters U+0080 to U+009F in the status message are replaced like the other control characters (ConvertTo-SelfXStatusMessage)
    3.1.7    2026-12-04  fubu2k               R4: Read-SelfXNetworkTestConfig: Network_Enabled and Network_Microsoft of the policy of SelfX come before the file
                                              (when SelfXPolicy.ps1 is loaded; the runspaces get its text)
    3.1.8    2026-12-04  fubu2k               R4-R2: Get-SelfXHealthSwitchedOff (IME, Defender, BitLocker switched off by the policy or Health_Config.xml);
                                              Get-SelfXStatusData -SwitchedOff drops their rows from the status cache, so a check switched off since the
                                              last full check is neither shown nor counted
    3.1.9    2026-12-05  fubu2k               V1: row "VLAN ID" in the Network category (VLAN tags 1 to 4094 of the adapters that are up, Get-SelfXVlanIds); no row
                                              without a tag or when the adapters cannot be read; a row of the class Server like the addresses
    3.1.10   2026-12-06  fubu2k               F10: Get-SelfXStatusData (Full, Single) and Get-SelfXHealthCheckInfo take -WaitForTurn and -WaitState and
                                              pass them to Get-SelfXServiceHealthReport only when given: the check waits for its turn in the queue of
                                              the service instead of ending with BUSY
    3.1.11   2026-12-07  fubu2k               F5: network drives with the letter (also remembered ones that are not connected), optionally with the network
                                              path (-DrivePaths); optional stage of the connection check (Drives): TCP 445 to the file server of each
                                              drive. Rows with a server name carry TicketValue (<server n>), which the ticket uses
    3.1.12   2026-12-07  fubu2k               F5: WebDAV drives without @ (\\server\DavWWWRoot) are listed but never contacted
                                              DFS path of the own domain: not contacted, shown as not checked (Latency_Dfs), no failure
                                              the stage of the drives keeps the time limit of the whole run (Get-SelfXProbeTimeout)
                                              Read-SelfXSystemInfoCache drops cached rows with a server name when their setting is off now
                                              a drive that is not connected is marked in the row "Network drives" (not when SelfX runs elevated)
    3.1.13   2026-12-08  fubu2k               F5: SSHFS-Win drives (\\sshfs\user@server): never contacted, only the letter in the ticket, server known to the Copilot
                                              filter; the cached row of the paths is known by its network path
    3.1.14   2026-12-25  fubu2k               Proxy address: everything before the last @ is hidden, whatever the password contains; CSV export: also a formula
                                              character after a separator inside a value is made plain text
    3.1.15   2026-12-28  fubu2k               Row Updates: an update that failed repeatedly is named with the number of attempts, the time of the last one
                                              and the error code (HealthText_Updates_Failed and _FailedHint)
    3.1.16   2026-12-28  fubu2k               Row SecureBoot (Secure Boot certificates): texts HealthText_SecureBoot_* and switch in Health_Config.xml
#>

# English default labels. Keys are identical to the <SystemInfo> section of Languages\en.xml.
$Script:SelfXInfoDefaultText = @{
	Category_Device = 'Device'; Category_Windows = 'Windows'; Category_User = 'User and management'
	Category_Network = 'Network'; Category_Report = 'Report'
	Computer_Name = 'Computer name'; Manufacturer = 'Manufacturer'; Model = 'Model'; Serial_Number = 'Serial number'
	BIOS_Version = 'BIOS version'; Processor = 'Processor'; Memory = 'Memory (RAM)'; Free_Space = 'Free space {0}'
	Free_Space_Value = '{0} of {1} ({2}%)'; Battery = 'Battery'
	Windows_Version = 'Windows version'; OS_Build = 'OS build'; Last_Boot = 'Last boot'; Uptime = 'Uptime'
	Uptime_Value = '{0} day(s) {1:D2}:{2:D2} h'; Uptime_Restart_Hint = 'restart recommended (not "Shut down")'; Last_Update = 'Last update installed'; Time_Zone = 'Time zone'
	Current_User = 'Current user'; User_Principal_Name = 'User principal name'; Domain = 'Domain / workgroup'
	Entra_Joined = 'Entra ID joined'; Domain_Joined = 'Domain joined'; Tenant = 'Tenant'; Entra_Device_Id = 'Entra device ID'
	Intune_User = 'Intune enrolled user'; Intune_Last_Sync = 'Last Intune sync'
	LAN_Connected = 'LAN connected'; WiFi_Connected = 'Wi-Fi connected'; WWAN_Connected = 'Mobile broadband connected'
	WiFi_SSID = 'Wi-Fi network (SSID)'; VPN_Connected = 'VPN connected'; Internet_Reachable = 'Internet reachable'
	IPv4 = 'IPv4 address(es)'; IPv6 = 'IPv6 address(es)'; Gateway = 'Default gateway'; DNS = 'DNS server(s)'; MAC = 'MAC address(es)'; VLAN_ID = 'VLAN ID'
	Proxy = 'Proxy (user setting)'; Proxy_None = 'No proxy'; Proxy_Manual = 'Manual proxy'; Proxy_Script = 'Automatic configuration script'
	Network_Drives = 'Network drives'; Network_Drives_None = 'None'; Network_Drives_Disconnected = '{0} (not connected)'
	Latency_Drive = 'File server of {0}'; Latency_Dfs = 'not checked (company path, the file server behind it is not known)'
	Latency_Gateway = 'Latency: default gateway'; Latency_Dns = 'DNS lookup: {0}'; Latency_Connection = 'Connection: {0}'
	Latency_Value = '{0} ms (min {1}, max {2}, {3} of {4} lost)'; Latency_Failed = 'not reachable ({0} of {1} failed)'
	Latency_Skipped = 'not measured (time limit reached)'
	Check_Local = 'Local network (Wi-Fi, router)'; Check_Internet = 'Internet'; Check_Microsoft = 'Microsoft services (Intune, Entra ID)'
	Check_Company = 'Company network'; Check_Drives = 'Network drives (file servers)'; Check_Result = 'Connection result'
	Check_State_Ok = 'reachable ({0} of {1})'; Check_State_Partial = 'partly reachable ({0} of {1})'; Check_State_Fail = 'not reachable ({0} of {1})'
	Check_State_None = 'not measured'
	Verdict_LocalDown = 'Your Wi-Fi or router does not answer.'; Verdict_InternetDown = 'The internet cannot be reached.'
	Verdict_MicrosoftDown = 'The internet works, but the Microsoft services for the management of this device cannot be reached.'
	Verdict_CompanyVpn = 'The internet works, but the company network cannot be reached: check the VPN.'
	Verdict_CompanyIntranet = 'The internet works, but the company network cannot be reached: check the network connection at your location.'
	Verdict_DrivesDown = 'The internet works, but the servers of your network drives cannot be reached. Check the VPN or the network connection at your location. If that does not help, contact the support.'
	Verdict_Partial = 'Most connections work, but some targets cannot be reached.'; Verdict_AllOk = 'Everything can be reached.'
	Verdict_NoData = 'Nothing could be measured.'
	Collected_At = 'Collected at'; Error = 'Error'; Yes = 'Yes'; No = 'No'; Not_Available = 'n/a'
	Not_Enrolled = 'Not enrolled / unknown'; No_WiFi = 'No Wi-Fi connection'
	Category_Health = 'Health status'; Health_IME = 'IME service'; Health_Defender = 'Microsoft Defender'
	Health_Compliance = 'Compliance'; Health_Applications = 'Company apps (Intune)'
	Health_Disk = 'Disk capacity'; Health_BitLocker = 'BitLocker'; Health_SecureBoot = 'Secure Boot certificates'; Health_PendingReboot = 'Pending reboot'
	Health_Updates = 'Updates to install'; Health_SearchIndex = 'Windows search'; Health_Service = 'Service'
	Health_Custom = 'Custom check'; Health_Collection = 'Health collection'
	Health_OK = 'OK'; Health_Pending = 'Pending'; Health_Error = 'Error'; Health_Unknown = 'Unknown'
	Health_Unavailable = 'Local health report unavailable: {0}'
	# Row "Windows search": HealthStatus.ps1 (SYSTEM) names the case (Reason); the text in the language of the user comes from here.
	# {0} = memory in GB. Only numbers and fixed texts, no paths.
	Health_SearchIndex_Normal = 'Windows search works normally.'
	Health_SearchIndex_Busy = 'The search is building its index at the moment.'
	Health_SearchIndex_High = 'Windows search uses an unusually large amount of memory ({0} GB). This can slow down Explorer in OneDrive folders.'
	Health_SearchIndex_NotRunning = 'Windows search is not running at the moment.'
	Health_SearchIndex_Unreadable = 'I could not check Windows search just now.'
	Health_SearchIndex_Invalid = 'The settings for the Windows search check are not valid. Contact the support.'
	# Error codes of app installations (Intune Management Extension), as HRESULT. Only codes with a source; the key is AppError_ and the
	# eight hex digits. Sources (Microsoft Learn): "Intune app installation error reference" (0x87D1041C, 0x8000FFFF); "MsiExec.exe and
	# InstMsi.exe error messages" (Windows Installer 1602, 1603, 1618, 1619, 1625, 1632, 1638, 3010 as 0x8007xxxx); "System error codes
	# (0-499)" (5 access denied, 112 disk full). The text says what happened and what the user can do; it never starts an action.
	AppError_87D1041C = 'The app was installed but is not found any more (for example, it was removed). Required apps are installed again at the next sync.'
	AppError_8000FFFF = 'An unexpected error occurred during the installation. Restart the device and try again. If it fails again, contact the support.'
	AppError_80070643 = 'A serious error occurred during the installation. Restart the device and try again. If it fails again, contact the support.'
	AppError_80070642 = 'The installation was cancelled. Start it again and do not cancel it.'
	AppError_80070652 = 'Another installation was running at the same time. Wait until it has finished, then try again.'
	AppError_80070653 = 'The installation file could not be opened. Try again later. If it fails again, contact the support.'
	AppError_80070659 = 'The installation is blocked by a rule of the device. Contact the support.'
	AppError_80070660 = 'The folder for temporary files is full or cannot be used. Free up disk space and try again.'
	AppError_80070666 = 'Another version of this app is already installed. Contact the support.'
	AppError_80070BC2 = 'The installation needs a restart. Restart the device.'
	AppError_80070070 = 'There is not enough space on the disk. Free up disk space and try again.'
	AppError_80070005 = 'Access was denied during the installation. Contact the support.'
	# Row "Company apps": HealthStatus.ps1 writes "download stalled since ..." for an app whose download has not continued for StalledMinutes.
	AppStalled_Note = 'A download has not continued for a long time. "Try again" starts it again for this app.'
	# B22: plain sentences of the device status in the window (ConvertTo-SelfXHealthPlainText). The service writes technical English details; these texts are shown instead.
	HealthText_OK = 'In order.'
	HealthText_Pending = 'Not finished yet.'
	HealthText_Error = 'There is a problem. The technical details are in the system information.'
	HealthText_Unknown = 'This could not be checked right now.'
	HealthText_Disk_Ok = 'Drive {0} is {1} % full, {2} GB are free.'
	HealthText_Disk_Full = 'Drive {0} is almost full ({1} % used, {2} GB free). Please free up space.'
	HealthText_Disk_Unreadable = 'The size of drive {0} could not be read.'
	HealthText_BitLocker_On = 'Drive {0} is encrypted.'
	HealthText_BitLocker_Off = 'Drive {0} is not encrypted.'
	HealthText_BitLocker_Suspended = 'The encryption of drive {0} is paused.'
	HealthText_BitLocker_Busy = 'Drive {0} is being encrypted or decrypted right now.'
	HealthText_SecureBoot_Updated = 'The Secure Boot certificates are up to date.'
	HealthText_SecureBoot_NotStarted = 'The Secure Boot certificates are out of date. Your device still works as usual. Please tell the support.'
	HealthText_SecureBoot_InProgress = 'Windows is renewing the Secure Boot certificates. A restart of your device may be needed to finish.'
	HealthText_SecureBoot_Failed = 'Windows could not renew the Secure Boot certificates. Please restart your device. If this message stays, please tell the support.'
	HealthText_Reboot_None = 'No restart needed.'
	HealthText_Reboot_Updates = 'Updates need a restart.'
	HealthText_Reboot_Rename = 'The new computer name needs a restart.'
	HealthText_Reboot_Servicing = 'A Windows change needs a restart.'
	HealthText_Reboot_LastRestart = 'Last restart: {0}.'
	HealthText_Updates_Pending = 'Updates waiting to be installed: {0}.'
	HealthText_Updates_Failed = '{0} could not be installed {1} times (last attempt: {2}, error code: {3}).'
	HealthText_Updates_FailedHint = 'Restart the device and open Windows Update. If the update fails again, contact the support.'
	HealthText_Updates_WaitRestart = 'Updates that are installed and wait for a restart: {0}.'
	HealthText_Updates_None = 'No updates are waiting (last check: {0}).'
	HealthText_Updates_Unknown = 'It is not known whether updates are waiting: the last check is too long ago.'
	HealthText_Defender_OK = 'Microsoft Defender is on and up to date (last update: {0}).'
	HealthText_Defender_NoRealTime = 'Real-time protection is off.'
	HealthText_Defender_Stale = 'The virus signatures are out of date.'
	HealthText_Defender_Off = 'Microsoft Defender is off.'
	HealthText_Service_Running = 'The service is running.'
	HealthText_Service_Stopped = 'The service is not running.'
	HealthText_Service_NotFound = 'The service is not installed.'
	HealthText_Compliance_Met = 'The device meets the company rules.'
	HealthText_Compliance_NotMet = 'The company rules are not met yet. {0}'
	HealthText_Compliance_Enrollment = 'The device is not enrolled in Intune.'
	HealthText_Compliance_BitLocker = 'The drive is not encrypted.'
	HealthText_Compliance_SecureBoot = 'Secure Boot is off.'
	HealthText_Compliance_Tpm = 'The security chip (TPM) is not ready.'
	HealthText_Compliance_Firewall = 'The firewall is off.'
	HealthText_Compliance_Defender = 'Microsoft Defender is off or out of date.'
	HealthText_Compliance_OsVersion = 'Windows is older than required.'
	HealthText_Compliance_Unreadable = 'Some company rules could not be checked.'
	HealthText_Compliance_NoCheck = 'The rules are checked in the cloud. The Company Portal shows the status.'
	HealthAdvice_Compliance_Enrollment = 'Open the Company Portal and sign this device in. If that does not work, contact support.'
	HealthAdvice_Compliance_Policy = 'Your IT sets this up through Intune. Open the Company Portal and check the status there. If it stays like this, contact support.'
	HealthAdvice_Compliance_Rest = 'I cannot fix the other points myself.'
	HealthText_Apps_None = 'No Intune apps on this device yet.'
	HealthText_Apps_AllOk = 'Installed apps: {0}. All are in order.'
	HealthText_Apps_Failed = 'Apps that could not be installed: {0} of {1}.'
	HealthText_Apps_Names = 'Affected: {0}.'
	HealthText_Apps_Stalled = 'Downloads that are stuck: {0}.'
	HealthText_Apps_Waiting = 'Apps that are not installed yet: {0}.'
}
# Labels used by the current collection (defaults overlaid with the -Text hashtable of Get-SelfXSystemInfo).
$Script:SelfXInfoText = $Script:SelfXInfoDefaultText.Clone()

function Get-SelfXInfoText {
	# Returns the label for Key; extra arguments are inserted into {0}, {1}, ... placeholders.
	param(
		[string]$Key,
		[Parameter(ValueFromRemainingArguments = $true)]
		[object[]]$Arguments
	)
	$value = $Script:SelfXInfoText[$Key]
	if ([string]::IsNullOrEmpty($value)) { $value = $Script:SelfXInfoDefaultText[$Key] }
	if ([string]::IsNullOrEmpty($value)) { $value = $Key }
	if ($Arguments -and $Arguments.Count) {
		try { return [string]::Format($value, $Arguments) }
		catch { return [string]::Format($Script:SelfXInfoDefaultText[$Key], $Arguments) }
	}
	return $value
}

# Proxy setting of the signed-in user as text: the kind of setting with its value (server and port, address of
# the configuration script). Credentials in an address (user:password@host) are hidden and long values are cut: a password can
# contain @ / ; = or a space, so everything before the last @ goes, except the scheme at the start. So a password never reaches the screen or an export. Settings: object with ProxyEnable, ProxyServer and
# AutoConfigURL (values of HKCU\...\Internet Settings); $null = not readable.
function Hide-SelfXAddressCredentials {
	param([string]$Text)
	$clean = "$Text".Trim()
	$at = $clean.LastIndexOf('@')
	if ($at -ge 0) { $clean = [regex]::Match($clean, '^([A-Za-z][A-Za-z0-9+.\-]*://)?').Value + '***' + $clean.Substring($at) }
	if ($clean.Length -gt 200) { $clean = $clean.Substring(0, 200) + '...' }
	return $clean
}

function ConvertTo-SelfXProxyText {
	param($Settings)
	if ($null -eq $Settings) { return '' }
	$kinds = New-Object System.Collections.Generic.List[string]
	if ([int]$Settings.ProxyEnable -eq 1 -and -not [string]::IsNullOrWhiteSpace("$($Settings.ProxyServer)")) {
		$kinds.Add(('{0}: {1}' -f (Get-SelfXInfoText 'Proxy_Manual'), (Hide-SelfXAddressCredentials "$($Settings.ProxyServer)")))
	}
	if (-not [string]::IsNullOrWhiteSpace("$($Settings.AutoConfigURL)")) {
		$kinds.Add(('{0}: {1}' -f (Get-SelfXInfoText 'Proxy_Script'), (Hide-SelfXAddressCredentials "$($Settings.AutoConfigURL)")))
	}
	if (-not $kinds.Count) { return (Get-SelfXInfoText 'Proxy_None') }
	return ($kinds -join '; ')
}

# Network drives of the signed-in user (F5). SelfX opens no file or folder of a drive here and makes no connection itself. Whether Windows
# uses the network for these two questions (drive type, WNetGetConnectionW) is not documented and was not measured. Sources: the drives of the logon session (also those that a group policy or a logon script
# connected) and the remembered drives of the user (HKCU\Network), which Windows does not list while they are not connected.

# Port of the file service (SMB over TCP). Fixed: neither the file nor a drive can choose another one.
$Script:SelfXSmbPort = 445
# At most this many different file servers are contacted in one run; the drives of further servers are shown as not measured.
$Script:SelfXMaxDriveServers = 8
# First part of the path of drives that other programs of this device or of the remote session provide (Remote Desktop, Citrix, VMware,
# VirtualBox, WSL, SSHFS-Win). They are no file servers in the network and are never contacted.
# SSHFS-Win: \\sshfs\[local user=]user@server[!port]\path, the real server is in the second part.
$Script:SelfXSshDriveHosts = @('sshfs', 'sshfs.r', 'sshfs.k', 'sshfs.kr')
$Script:SelfXLocalDriveHosts = @('tsclient', 'client', 'vmware-host', 'vboxsvr', 'vboxsrv', 'wsl.localhost', 'wsl$') + $Script:SelfXSshDriveHosts

function Get-SelfXDriveList {
	# Letter (H:) and Network (is it a network drive) of every drive of the logon session.
	return @([IO.DriveInfo]::GetDrives() | ForEach-Object { [pscustomobject]@{ Letter = $_.Name.TrimEnd('\'); Network = ($_.DriveType -eq [IO.DriveType]::Network) } })
}

function Get-SelfXRememberedDrives {
	# Letter and Path of the remembered network drives of the user. No key = no such drive.
	return @(Get-ChildItem -LiteralPath 'HKCU:\Network' -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^[A-Za-z]\z' } | ForEach-Object {
		[pscustomobject]@{ Letter = ($_.PSChildName.ToUpperInvariant() + ':'); Path = "$($_.GetValue('RemotePath', ''))" }
	})
}

function Get-SelfXDriveRemoteName {
	# State (1 connected, 2 remembered but not connected, 0 unknown) and Path of a drive from SelfXNative.dll (checked and loaded by the
	# window and the status icon); without the library 0 and no path.
	param([string]$Letter)
	$path = ''; $state = 0
	if ('SelfX.SelfXNative' -as [type]) { $state = [SelfX.SelfXNative]::GetDriveRemoteName($Letter, [ref]$path) }
	return [pscustomobject]@{ State = $state; Path = "$path" }
}

function Test-SelfXDriveStateHidden {
	# Windows keeps the drives per logon session. An elevated SelfX does not see the drives of the normal session, so a drive that works
	# there would look like "not connected": then the state is not shown.
	return [Environment]::IsPrivilegedProcess
}

function Get-SelfXDriveServer {
	# The file server of a network path when it can be checked (DNS or NetBIOS name, IPv4 address), otherwise ''. WebDAV (server@SSL, DavWWWRoot),
	# drives of a local program and every other form give '' and are never contacted.
	param([AllowNull()][AllowEmptyString()][string]$Path)
	if ("$Path" -notmatch '^\\\\([^\\/]+)(?:\\|\z)') { return '' }
	$name = $Matches[1]
	if ($Script:SelfXLocalDriveHosts -contains $name) { return '' }
	# WebDAV without a port in the name: the first folder is the fixed word DavWWWRoot.
	if ("$Path" -match '^\\\\[^\\/]+\\DavWWWRoot(?:\\|\z)') { return '' }
	# NetBIOS names may hold an underscore inside; the rest follows the rule of the targets.
	if (-not (Test-SelfXNetworkHostName ($name -replace '(?<=[A-Za-z0-9_])_(?=[A-Za-z0-9_])', 'a'))) { return '' }
	# A number that .NET would read as an address ("1234", "0x7f.1") is neither a name nor a dotted address.
	$address = $null
	if ([Net.IPAddress]::TryParse($name, [ref]$address) -and -not (Test-SelfXIPv4Literal $name)) { return '' }
	return $name
}

function Get-SelfXOwnDomainNames {
	# DNS and short name of the domain of the user. On a PC without a domain USERDOMAIN is the computer name: that is no domain.
	return @(@($env:USERDNSDOMAIN, $env:USERDOMAIN) | Where-Object { $_ -and $_ -ne $env:COMPUTERNAME })
}

function Get-SelfXNetworkDrives {
	# The network drives, sorted by letter: Letter, Path (only with -Paths, otherwise ''), Server (that can be checked, or ''), Dfs (the
	# path starts with the own domain: the name leads to a domain controller, the file server behind it is not known), Disconnected
	# (Windows says so, or the letter is only remembered; never when SelfX runs elevated), MaskedPath
	# and MaskedServer with <server n> instead of the first part of the path. The same server has the same number in one collection.
	# MaskedPath is '' when the rest of the path can name a server or an account (SSHFS-Win, or an @ after the first part).
	param([switch]$Paths)
	$session = @(Invoke-SelfXSafe { Get-SelfXDriveList } | Where-Object { $_ })
	$remembered = @{}
	foreach ($entry in @(Invoke-SelfXSafe { Get-SelfXRememberedDrives } | Where-Object { $_ })) { $remembered["$($entry.Letter)"] = "$($entry.Path)" }
	$letters = @($session | Where-Object { $_.Network } | ForEach-Object { "$($_.Letter)" })
	# A letter that a local drive uses now is not the remembered network drive any more.
	$local = @($session | Where-Object { -not $_.Network } | ForEach-Object { "$($_.Letter)" })
	$letters += @($remembered.Keys | Where-Object { $local -notcontains $_ })
	$numbers = @{}
	$domains = @(Get-SelfXOwnDomainNames)
	$sessionLetters = @($session | Where-Object { $_.Network } | ForEach-Object { "$($_.Letter)" })
	$hideState = [bool](Test-SelfXDriveStateHidden)
	foreach ($letter in @($letters | Where-Object { $_ -match '^[A-Za-z]:\z' } | Sort-Object -Unique)) {
		$path = ''
		$remote = $null
		if ($Paths -or -not $hideState) { $remote = Invoke-SelfXSafe { Get-SelfXDriveRemoteName $letter } }
		$disconnected = -not $hideState -and ($remote.State -eq 2 -or ($sessionLetters -notcontains $letter -and $remote.State -ne 1))
		if ($Paths) {
			$path = "$($remote.Path)"
			if (-not $path -and $remembered.ContainsKey($letter)) { $path = $remembered[$letter] }
			# Only a plain network path is shown: no control characters, at most 260 characters.
			if ($path -notmatch '^\\\\[^\\/\p{C}]+(?:\\[^\p{C}]*)?\z' -or $path.Length -gt 260) { $path = '' }
		}
		$maskedPath = ''; $maskedServer = ''
		if ($path) {
			$first = $path.Substring(2).Split('\')[0]
			$key = $first.ToLowerInvariant()
			if (-not $numbers.ContainsKey($key)) { $numbers[$key] = $numbers.Count + 1 }
			$maskedServer = '<server {0}>' -f $numbers[$key]
			$rest = $path.Substring(2 + $first.Length)
			if ($Script:SelfXSshDriveHosts -notcontains $first -and -not $rest.Contains('@')) { $maskedPath = '\\' + $maskedServer + $rest }
		}
		$server = Get-SelfXDriveServer $path
		[pscustomobject]@{ Letter = $letter; Path = $path; Server = $server; Dfs = [bool]($server -and $domains -contains $server); Disconnected = [bool]$disconnected; MaskedPath = $maskedPath; MaskedServer = $maskedServer }
	}
}

function Get-SelfXDriveHostNames {
	# The server names of the drives for the replacement in the text for Copilot Chat: also servers that are never contacted (WebDAV,
	# "server@SSL" without the part after @; SSHFS-Win, the server in the second part), but not the fixed names of local programs.
	param([object[]]$Drives = @())
	return @($Drives | Where-Object { $_ -and $_.Path } | ForEach-Object {
		$parts = $_.Path.Substring(2).Split('\')
		if ($Script:SelfXSshDriveHosts -contains $parts[0]) { "$($parts[1])" -replace '\A.*@', '' -replace '!.*\z', '' }
		else { $parts[0] -replace '@.*\z', '' }
	} |
		Where-Object { $_.Length -ge 2 -and $Script:SelfXLocalDriveHosts -notcontains $_ } | Select-Object -Unique)
}

function Get-SelfXDriveStateText {
	# Letter (with or without path) of a drive, marked when the drive is not connected.
	param($Drive, [string]$Text)
	if ($Drive.Disconnected) { return (Get-SelfXInfoText 'Network_Drives_Disconnected' $Text) }
	return $Text
}

function Get-SelfXNetworkDrivePathText {
	# Letters with their network path ("H: \\server\share; P: ..."); a drive without a readable path shows only its letter.
	param([object[]]$Drives = @(), [switch]$Masked)
	$rows = @($Drives | Where-Object { $_ } | ForEach-Object { Get-SelfXDriveStateText $_ ('{0} {1}' -f $_.Letter, $(if ($Masked) { $_.MaskedPath } else { $_.Path })).Trim() })
	if (-not $rows.Count) { return (Get-SelfXInfoText 'Network_Drives_None') }
	return ($rows -join '; ')
}

# Drive letters of the network drives as text, never the share paths.
function Get-SelfXNetworkDriveText {
	param([string[]]$Letters)
	$valid = @($Letters | Where-Object { $_ })
	if (-not $valid.Count) { return (Get-SelfXInfoText 'Network_Drives_None') }
	return (($valid | Sort-Object) -join ', ')
}

# Uptime text and status. From WarnDays days without a restart the row is a warning (Pending) with a hint.
# Read-only: SelfX never restarts Windows. Note: with fast startup "Shut down" does not reset the uptime.
function Get-SelfXUptimeInfo {
	param([timespan]$Uptime, [int]$WarnDays = 7)
	$text = Get-SelfXInfoText 'Uptime_Value' $Uptime.Days $Uptime.Hours $Uptime.Minutes
	if ($Uptime.TotalDays -ge $WarnDays) {
		return [pscustomobject]@{ Value = ('{0} ({1})' -f $text, (Get-SelfXInfoText 'Uptime_Restart_Hint')); Status = 'Pending' }
	}
	return [pscustomobject]@{ Value = $text; Status = '' }
}

function ConvertTo-SelfXCitrixWorkspaceText {
	# Version text of the Citrix Workspace app from the entries of the program list (objects with DisplayName and DisplayVersion),
	# for example "24.9.10.64 (Citrix Workspace 2409)". $null when the app is not installed. Other Citrix products whose name
	# starts with "Citrix Workspace" (Environment Management agent, browser) are ignored; the Receiver is not supported.
	param($Entries)
	$apps = @($Entries | Where-Object {
		$_ -and "$($_.DisplayName)" -match '^Citrix Workspace' -and "$($_.DisplayName)" -notmatch 'Environment Management|Browser|Session Recording|Web Extension'
	})
	if (-not $apps.Count) { return $null }
	$best = $apps | Sort-Object -Descending -Property @{ Expression = { $v = $null; if ([version]::TryParse("$($_.DisplayVersion)", [ref]$v)) { $v } else { [version]'0.0' } } } | Select-Object -First 1
	$name = ("$($best.DisplayName)" -replace '[\x00-\x1F]', '').Trim()
	$version = ("$($best.DisplayVersion)" -replace '[\x00-\x1F]', '').Trim()
	if ($name.Length -gt 60) { $name = $name.Substring(0, 60) }
	if ($version.Length -gt 30) { $version = $version.Substring(0, 30) }
	if ($version) { return "$version ($name)" }
	return $name
}

function Get-SelfXCitrixWorkspaceText {
	# Reads the program list of the machine (64 bit and 32 bit view; the Workspace app is installed per machine, for example
	# through Intune) and returns the version text, or $null when the app is not installed. Only reads.
	$entries = foreach ($root in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall') {
		Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue | ForEach-Object {
			Get-ItemProperty -LiteralPath $_.PSPath -ErrorAction SilentlyContinue | Select-Object DisplayName, DisplayVersion
		}
	}
	return (ConvertTo-SelfXCitrixWorkspaceText -Entries @($entries))
}

function New-SelfXInfoItem {
	param(
		[string]$Category,
		[string]$Property,
		$Value,
		[string]$Status = '',
		# Text for the ticket when the value names a file server (<server n> instead of the name); '' = the ticket uses Value.
		[string]$TicketValue = ''
	)
	# Empty values are shown as "n/a" (localized).
	if ($null -eq $Value -or "$Value" -eq '') { $Value = Get-SelfXInfoText 'Not_Available' }
	$item = [pscustomobject]@{
		Category = $Category
		Property = $Property
		Value    = ($Value -join ', ')
		Status   = $Status
	}
	if ($TicketValue) { $item | Add-Member -NotePropertyName TicketValue -NotePropertyValue $TicketValue }
	return $item
}

function Update-SelfXTimeZone {
    # .NET caches the time zone per process. SelfX and the tray icon run for a long time (for example
    # across the automatic time zone change after the OOBE), so the cache is cleared before times are shown.
    [TimeZoneInfo]::ClearCachedData()
}

function ConvertTo-SelfXUserTime {
    # Converts a time to the current time zone of the user. Utc and Local kinds are converted exactly;
    # Unspecified is treated as UTC (all times of the service are transported in UTC).
    param([datetime]$Time)
    Update-SelfXTimeZone
    if ($Time.Kind -eq [DateTimeKind]::Local) { $Time = $Time.ToUniversalTime() }
    return [TimeZoneInfo]::ConvertTimeFromUtc([datetime]::SpecifyKind($Time, [DateTimeKind]::Utc), [TimeZoneInfo]::Local)
}

function Format-SelfXUserTimeText {
    # Replaces the UTC markers {utc:yyyy-MM-ddTHH:mm:ssZ} that HealthStatus.ps1 (SYSTEM) writes into
    # the detail texts with the time in the time zone and date format of the user.
    param([string]$Text)
    if ($Text -notmatch '\{utc:') { return $Text }
    return [regex]::Replace($Text, '\{utc:(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ)\}', {
        param($match)
        try {
            $utc = [datetime]::ParseExact($match.Groups[1].Value, "yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture,
                [Globalization.DateTimeStyles]'AssumeUniversal,AdjustToUniversal')
            (ConvertTo-SelfXUserTime $utc).ToString('g')
        } catch { $match.Value }
    })
}

function Add-SelfXAppErrorText {
	# Row "Company apps": HealthStatus.ps1 (SYSTEM) writes the codes in English as "error 0x8XXXXXXX". For every known code (an
	# English default AppError_<8 hex digits> exists) the explanation in the language of the user is added once at the end. An exit
	# code of an installer written as 0x0000XXXX is looked up as the Windows error 0x8007XXXX. Unknown codes stay as they are.
	param([AllowEmptyString()][string]$Detail)
	$added = New-Object System.Collections.Generic.List[string]
	$notes = New-Object System.Collections.Generic.List[string]
	# A download without progress (HealthStatus.ps1: "download stalled since ..."): one note in the language of the user.
	if ($Detail -match 'download stalled since') { $notes.Add((Get-SelfXInfoText 'AppStalled_Note')) }
	if ($Detail -notmatch 'error 0x[0-9A-Fa-f]{8}') {
		if (-not $notes.Count) { return $Detail }
		return ($Detail + ' ' + ($notes -join ' '))
	}
	foreach ($match in [regex]::Matches($Detail, 'error 0x([0-9A-Fa-f]{8})')) {
		$hex = $match.Groups[1].Value.ToUpperInvariant()
		if ($hex -match '^0000([0-9A-F]{4})$') { $hex = '8007' + $Matches[1] }
		$key = "AppError_$hex"
		if ($added.Contains($key) -or -not $Script:SelfXInfoDefaultText.ContainsKey($key)) { continue }
		$added.Add($key)
		$notes.Add(('0x{0}: {1}' -f $hex, (Get-SelfXInfoText $key)))
	}
	if (-not $notes.Count) { return $Detail }
	return ($Detail + ' ' + ($notes -join ' '))
}

function ConvertTo-SelfXHealthNumber {
    # A number that the service wrote with the format N1 in its own culture ("1.234,5", "1,234.5", "1'234.5", Arabic separators U+066B/U+066C):
    # N1 always writes exactly one decimal digit, so the last separator is the decimal sign and every other one is a group separator
    # (groups of three digits). Anything else is not a number and returns $null.
    param([string]$Text)
    $clean = ("$Text" -replace '\s', '')
    if ($clean -notmatch '^([0-9]+|[0-9]{1,3}(?:[.,''\u2019\u066C][0-9]{3})+)[.,\u066B]([0-9])$') { return $null }
    $number = 0.0
    $whole = $Matches[1] -replace '[.,''\u2019\u066C]', ''
    if ([double]::TryParse("$whole.$($Matches[2])", [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$number)) { return $number }
    return $null
}

# The service keeps at most 400 characters of a health script (Get-SelfXHealthScriptText); the card shows as many.
$Script:SelfXCompanyTextLimit = 400
# An absolute drive path or a UNC path: defence in depth, a text with a path is never shown (it may come from an exception).
$Script:SelfXAbsolutePath = '(?<![A-Za-z0-9])[A-Za-z]:[\\/]|\\\\[^\\\s]|(?<![:\w])//[^/\s]|%[A-Za-z_]+%[\\/]'
# A card never shows more than this (the fixed sentences are short; the limit only guards the fallback to the raw detail).
$Script:SelfXCardTextLimit = 1000

function Limit-SelfXText {
    # Cuts a text to Length characters without splitting a surrogate pair; the suffix is added after the cut.
    param([string]$Text, [int]$Length, [string]$Suffix = '')
    if ($Text.Length -le $Length) { return $Text }
    $cut = [Math]::Max(0, $Length)
    if ($cut -gt 0 -and [char]::IsHighSurrogate($Text[$cut - 1])) { $cut-- }
    return ($Text.Substring(0, $cut) + $Suffix)
}

function ConvertTo-SelfXCompanyHealthText {
    # The text of a script check of the company, shown as written, only when the service marked the row (DetailSource = 'Script', FromScript):
    # a row without the mark (message of SelfX, exit code, error text, cache of an older version) gives the neutral sentence. A text with an absolute path is never shown.
    # The time markers are replaced first, then the text is cut at the limit and ends with an ellipsis.
    param([string]$Detail, [string]$Neutral, [bool]$FromScript = $false)
    if (-not $FromScript -or -not $Detail -or $Detail -match $Script:SelfXAbsolutePath) { return $Neutral }
    $text = (Format-SelfXUserTimeText $Detail) -creplace '\{utc:[^}]*$', ''
    $text = Limit-SelfXText $text $Script:SelfXCompanyTextLimit ([string][char]0x2026)
    if (-not $text.Trim()) { return $Neutral }
    return $text
}

function Get-SelfXStatusCardDetail {
    # The text on a status card: the sentence in the language of the user, else the technical detail, else the value.
    param([object]$Row)
    if ($null -eq $Row) { return '' }
    foreach ($name in @('DetailText', 'Detail', 'Value')) {
        if ($Row.PSObject.Properties[$name] -and "$($Row.$name)") { return (Limit-SelfXText "$($Row.$name)" $Script:SelfXCardTextLimit) }
    }
    return ''
}

function Get-SelfXTrayNoticeDetail {
    # The text of the notice of the tray: the sentence, else the technical detail, at most 180 characters.
    param([object]$Row, [int]$Limit = 180)
    if ($null -eq $Row) { return '' }
    $Limit = [Math]::Max(4, $Limit)
    $text = ''
    foreach ($name in @('DetailText', 'Detail')) {
        if ($Row.PSObject.Properties[$name] -and "$($Row.$name)") { $text = "$($Row.$name)"; break }
    }
    if ($text.Length -le $Limit) { return $text }
    return (Limit-SelfXText $text ($Limit - 3) '...')
}

function ConvertTo-SelfXHealthPlainText {
    # B22: the sentence in the language of the user for one health row. HealthStatus.ps1 (SYSTEM) writes the technical English
    # detail; it stays unchanged (cache, log, support page, Intune detection). This pure function only reads that detail with
    # fixed patterns and picks a text of the language files (HealthText_*): it reads nothing, starts nothing and writes nothing.
    # What it does not know (changed wording, unknown value, error message) gives a neutral sentence for the status, never the
    # raw text. Only the checks of the company (Id Custom, Compliance) keep the text of their script as written.
    param([object]$Result)
    $id = "$($Result.Id)"
    $detail = "$($Result.Detail)"
    $status = "$($Result.Status)"
    if ($status -cnotin @('OK', 'Pending', 'Error', 'Unknown')) { $status = 'Unknown' }
    $neutral = Get-SelfXInfoText "HealthText_$status"
    # Only the service marks the text of a health script; the check of the fields is in ConvertFrom-SelfXHealthJson (SelfXServiceClient.ps1).
    $fromScript = ($null -ne $Result.PSObject.Properties['DetailSource'] -and $Result.DetailSource -is [string] -and $Result.DetailSource -ceq 'Script')

    switch ($id) {
        'SearchIndex' {
            if ($Result.PSObject.Properties['Reason'] -and "$($Result.Reason)" -cmatch '^(Normal|Busy|High|NotRunning|Unreadable|Invalid)$') {
                $memory = 0.0
                if ($Result.PSObject.Properties['MemoryGB'] -and $null -ne $Result.MemoryGB) { $memory = [double]$Result.MemoryGB }
                return (Get-SelfXInfoText "Health_SearchIndex_$($Result.Reason)" $memory.ToString('N1'))
            }
            return $neutral
        }
        'Disk' {
            if ($detail -cmatch '^(\S+) ([\d.,\s''\u2019\u066B\u066C]+)% used; ([\d.,\s''\u2019\u066B\u066C]+) GB free$') {
                $drive = $Matches[1] -replace '::$', ':'
                $percent = ConvertTo-SelfXHealthNumber $Matches[2]
                $free = ConvertTo-SelfXHealthNumber $Matches[3]
                if ($null -ne $percent -and $null -ne $free -and $status -in @('OK', 'Error')) {
                    $key = $(if ($status -eq 'OK') { 'HealthText_Disk_Ok' } else { 'HealthText_Disk_Full' })
                    return (Get-SelfXInfoText $key $drive ([math]::Round($percent, 0, [MidpointRounding]::AwayFromZero)).ToString('N0') $free.ToString('N1'))
                }
            }
            elseif ($detail -cmatch '^Cannot read capacity: (\S+)$') { return (Get-SelfXInfoText 'HealthText_Disk_Unreadable' $Matches[1]) }
            return $neutral
        }
        'BitLocker' {
            if ($detail -cmatch '^(\S+) Protection=(\w+); Encryption=(\w+)$') {
                $drive = $Matches[1] -replace '::$', ':'
                $protection = $Matches[2]
                $encryption = $Matches[3]
                $key = ''
                if ($encryption -cmatch 'InProgress$|Paused$') { $key = 'HealthText_BitLocker_Busy' }
                elseif ($protection -ceq 'On' -and $encryption -ceq 'FullyEncrypted') { $key = 'HealthText_BitLocker_On' }
                elseif ($protection -ceq 'Off' -and $encryption -ceq 'FullyEncrypted') { $key = 'HealthText_BitLocker_Suspended' }
                elseif ($protection -ceq 'Off' -and $encryption -ceq 'FullyDecrypted') { $key = 'HealthText_BitLocker_Off' }
                if ($key) { return (Get-SelfXInfoText $key $drive) }
            }
            return $neutral
        }
        'SecureBoot' {
            if ($detail -cmatch '^Secure Boot certificates 2023: Status=(NotStarted|InProgress|Updated)(; Error=0x[0-9A-F]{8}; ErrorEvent=-?\d+)?$') {
                $renewal = $Matches[1]
                $failed = [bool]$Matches[2]
                if ($status -eq 'OK' -and $renewal -ceq 'Updated') { return (Get-SelfXInfoText 'HealthText_SecureBoot_Updated') }
                if ($status -eq 'Pending' -and $renewal -cne 'Updated') {
                    return (Get-SelfXInfoText $(if ($failed) { 'HealthText_SecureBoot_Failed' } else { "HealthText_SecureBoot_$renewal" }))
                }
            }
            return $neutral
        }
        'PendingReboot' {
            if ($status -eq 'OK' -and $detail -ceq 'No restart pending.') { return (Get-SelfXInfoText 'HealthText_Reboot_None') }
            if ($status -eq 'Error' -and $detail -cmatch '^Restart required: ') {
                # The titles of updates in brackets are left out before the reasons are looked for.
                $reasons = ($detail -creplace '\([^)]*\)', '') -creplace ' Last restart .*$', ''
                $parts = New-Object System.Collections.Generic.List[string]
                if ($reasons -cmatch 'Windows Update') { $parts.Add((Get-SelfXInfoText 'HealthText_Reboot_Updates')) }
                if ($reasons -cmatch 'Computer rename') { $parts.Add((Get-SelfXInfoText 'HealthText_Reboot_Rename')) }
                if ($reasons -cmatch 'Component Based Servicing') { $parts.Add((Get-SelfXInfoText 'HealthText_Reboot_Servicing')) }
                if ($parts.Count) {
                    if ($detail -cmatch ' Last restart (\{utc:\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ\})') {
                        $parts.Add((Get-SelfXInfoText 'HealthText_Reboot_LastRestart' (Format-SelfXUserTimeText $Matches[1])))
                    }
                    return ($parts -join ' ')
                }
            }
            return $neutral
        }
        'Updates' {
            $waiting = ''
            if ($detail -cmatch '(\d+) installed update\(s\) wait for the restart\.\s*$') { $waiting = ' ' + (Get-SelfXInfoText 'HealthText_Updates_WaitRestart' $Matches[1]) }
            $failed = ''
            if ($status -eq 'Pending' -and $detail -cmatch '^\d+ update\(s\) failed repeatedly: (.+?\))\. (?=\d+ update\(s\) to install)') {
                $rest = $detail.Substring($Matches[0].Length)
                $parts = @(foreach ($found in [regex]::Matches($Matches[1], '(?:^|; )([^;]{1,60}) (0x[0-9A-F]{8}) \((\d+) times, last (\{utc:[^}]+\})\)')) {
                    Get-SelfXInfoText 'HealthText_Updates_Failed' $found.Groups[1].Value $found.Groups[3].Value (Format-SelfXUserTimeText $found.Groups[4].Value) $found.Groups[2].Value
                })
                if ($parts.Count) { $failed = ($parts -join ' ') + ' ' + (Get-SelfXInfoText 'HealthText_Updates_FailedHint') + ' ' }
                $detail = $rest
            }
            if ($status -eq 'Pending' -and $detail -cmatch '^(\d+) update\(s\) to install') { return ($failed + (Get-SelfXInfoText 'HealthText_Updates_Pending' $Matches[1]) + $waiting) }
            if ($status -eq 'OK' -and $detail -cmatch '^No updates to install \(last scan (.+?)\)\.') {
                if ($Matches[1] -ceq 'unknown') { return ($neutral + $waiting) }
                return ((Get-SelfXInfoText 'HealthText_Updates_None' (Format-SelfXUserTimeText $Matches[1])) + $waiting)
            }
            if ($status -eq 'Unknown' -and $detail -cmatch '^No pending updates in the local cache, but the last successful scan') { return (Get-SelfXInfoText 'HealthText_Updates_Unknown') }
            return $neutral
        }
        'Defender' {
            if ($detail -cmatch '^Signature version .*?; last update (.+?); Product=.*?; Service=(\w+); Antivirus=(\w+); RealTime=(\w+); SignatureAgeDays=(\d+); Mode=') {
                $updated = $Matches[1]
                $serviceOn = ($Matches[2] -ceq 'True')
                $antivirusOn = ($Matches[3] -ceq 'True')
                $realTimeOn = ($Matches[4] -ceq 'True')
                $age = [int]$Matches[5]
                if ($status -eq 'OK') {
                    if ($updated -ceq 'unknown') { return $neutral }
                    return (Get-SelfXInfoText 'HealthText_Defender_OK' (Format-SelfXUserTimeText $updated))
                }
                if ($status -eq 'Error') {
                    $parts = New-Object System.Collections.Generic.List[string]
                    if (-not $serviceOn -or -not $antivirusOn) { $parts.Add((Get-SelfXInfoText 'HealthText_Defender_Off')) }
                    if (-not $realTimeOn) { $parts.Add((Get-SelfXInfoText 'HealthText_Defender_NoRealTime')) }
                    if ($age -gt 7 -or -not $parts.Count) { $parts.Add((Get-SelfXInfoText 'HealthText_Defender_Stale')) }
                    return ($parts -join ' ')
                }
            }
            return $neutral
        }
        { $_ -in @('IME', 'Service') } {
            if ($detail -cmatch '^(\S+) : (\w+) \(expected (\w+)\)$') {
                $state = $Matches[2]
                if ($status -eq 'OK' -and $state -ceq 'Running') { return (Get-SelfXInfoText 'HealthText_Service_Running') }
                if ($status -eq 'Error' -and $state -ceq 'Stopped') { return (Get-SelfXInfoText 'HealthText_Service_Stopped') }
            }
            elseif ($status -eq 'Error' -and $detail -match 'Cannot find any service|kein Dienst mit dem Dienstnamen') { return (Get-SelfXInfoText 'HealthText_Service_NotFound') }
            return $neutral
        }
        'Applications' {
            if ($status -eq 'Unknown' -and $detail -ceq 'No Intune app results in the local cache yet.') { return (Get-SelfXInfoText 'HealthText_Apps_None') }
            if ($status -eq 'OK' -and $detail -cmatch '^All (\d+) app\(s\) installed\.$') { return (Get-SelfXInfoText 'HealthText_Apps_AllOk' $Matches[1]) }
            $parts = New-Object System.Collections.Generic.List[string]
            $failed = 0
            if ($detail -cmatch '(\d+) of (\d+) app\(s\) could not be installed') { $failed = [int]$Matches[1]; $parts.Add((Get-SelfXInfoText 'HealthText_Apps_Failed' $Matches[1] $Matches[2])) }
            $stalled = 0
            if ($detail -cmatch '(\d+) app\(s\) stalled in the download') { $stalled = [int]$Matches[1]; $parts.Add((Get-SelfXInfoText 'HealthText_Apps_Stalled' $Matches[1])) }
            if ($detail -cmatch '(\d+) app\(s\) not installed yet or status unknown') { $parts.Add((Get-SelfXInfoText 'HealthText_Apps_Waiting' $Matches[1])) }
            if (-not $parts.Count) { return $neutral }
            $apps = @($(if ($Result.PSObject.Properties['Apps']) { @($Result.Apps) }) | Where-Object { $_ })
            if ($apps.Count) {
                $names = @($apps | Select-Object -First 5 | ForEach-Object { "$($_.Name)" })
                $nameText = $names -join ', '
                if ($apps.Count -gt 5 -or $apps.Count -lt ($failed + $stalled)) { $nameText += ', ' + [char]0x2026 }
                $parts.Add((Get-SelfXInfoText 'HealthText_Apps_Names' $nameText))
            }
            # A known error code of a failed app gets its explanation once (texts AppError_<code>); an unknown code adds nothing.
            $seen = New-Object System.Collections.Generic.List[string]
            foreach ($app in $apps) {
                $code = "$($app.Code)"
                if ($code -notmatch '^0x([0-9A-Fa-f]{8})$') { continue }
                $hex = $Matches[1].ToUpperInvariant()
                if ($hex -match '^0000([0-9A-F]{4})$') { $hex = '8007' + $Matches[1] }
                $key = "AppError_$hex"
                if ($seen.Contains($key) -or -not $Script:SelfXInfoDefaultText.ContainsKey($key)) { continue }
                $seen.Add($key)
                $parts.Add((Get-SelfXInfoText $key))
            }
            if ($stalled) { $parts.Add((Get-SelfXInfoText 'AppStalled_Note')) }
            return ($parts -join ' ')
        }
        'Compliance' {
            if ($detail -cmatch '^Local compliance criteria met: ') {
                if ($status -eq 'OK') { return (Get-SelfXInfoText 'HealthText_Compliance_Met') }
                return $neutral
            }
            if ($status -eq 'Unknown' -and $detail -cmatch '^Intune evaluates compliance in the cloud;') { return (Get-SelfXInfoText 'HealthText_Compliance_NoCheck') }
            if ($detail -cmatch '^Not met: (.*)$') {
                # Output of Check-Compliance.ps1. The service keeps only 400 characters of it, so the end may be missing: the criteria
                # are looked for by their names at the start of an item, never by the whole sentence. An unknown criterion is left out.
                $body = $Matches[1]
                if ($body.Length -gt 1000) { $body = $body.Substring(0, 1000) }
                $criteria = New-Object System.Collections.Generic.List[string]
                $unreadable = $false
                foreach ($found in [regex]::Matches($body, '(?:^|; )(Intune enrollment|BitLocker|Secure Boot|TPM|Firewall|Defender signatures|Defender|OS version) \((not readable)?')) {
                    # An item cut inside "(not readable" ("BitLocker (not rea") is unreadable, not "not met".
                    $tail = $body.Substring($found.Index + $found.Length)
                    if ($found.Groups[2].Success -or ($tail.Length -lt 12 -and 'not readable'.StartsWith($tail, [StringComparison]::Ordinal))) { $unreadable = $true; continue }
                    $key = switch -CaseSensitive ($found.Groups[1].Value) {
                        'Intune enrollment' { 'HealthText_Compliance_Enrollment' }
                        'BitLocker' { 'HealthText_Compliance_BitLocker' }
                        'Secure Boot' { 'HealthText_Compliance_SecureBoot' }
                        'TPM' { 'HealthText_Compliance_Tpm' }
                        'Firewall' { 'HealthText_Compliance_Firewall' }
                        'Defender' { 'HealthText_Compliance_Defender' }
                        'Defender signatures' { 'HealthText_Compliance_Defender' }
                        'OS version' { 'HealthText_Compliance_OsVersion' }
                    }
                    $text = Get-SelfXInfoText $key
                    if (-not $criteria.Contains($text)) { $criteria.Add($text) }
                }
                $result = ''
                if ($criteria.Count) { $result = Get-SelfXInfoText 'HealthText_Compliance_NotMet' ($criteria -join ' ') }
                if ($unreadable -or -not $criteria.Count) { $result = (($result + ' ' + (Get-SelfXInfoText 'HealthText_Compliance_Unreadable')).Trim()) }
                return $result
            }
            # A script of the company writes this text for the user: it is shown as written (ConvertTo-SelfXCompanyHealthText).
            return (ConvertTo-SelfXCompanyHealthText $detail $neutral $fromScript)
        }
        'Custom' {
            return (ConvertTo-SelfXCompanyHealthText $detail $neutral $fromScript)
        }
    }
    return $neutral
}

function Get-SelfXComplianceAdvice {
    # B23: the sentence under the card of the company rules: what the user can do about the causes that the repair "load virus
    # signatures" does not fix. A pure function: it reads the row (Id, Status, Remediation, Causes) and picks a text of the language files.
    # With the repair button and only the signatures (or a criterion that could not be read) as causes there is no text; without a button
    # (no cause of the signatures, or no list of causes at all) the text stands alone. Not enrolled comes first: the other settings
    # reach the device only after the enrollment. Status Error (the check script crashed or timed out) gives no text: nothing was checked.
    param([object]$Result)
    if ($null -eq $Result -or "$($Result.Id)" -cne 'Compliance' -or "$($Result.Status)" -cne 'Pending') { return '' }
    $causes = @()
    if ($Result.PSObject.Properties['Causes']) { $causes = @($Result.Causes | ForEach-Object { "$_" }) }
    $button = [bool]"$($Result.Remediation)"
    $other = @($causes | Where-Object { $_ -cne 'Signatures' -and $_ -cne 'Unreadable' })
    if ($button -and -not $other.Count) { return '' }
    $text = $(if ($other -ccontains 'Enrollment') { Get-SelfXInfoText 'HealthAdvice_Compliance_Enrollment' } else { Get-SelfXInfoText 'HealthAdvice_Compliance_Policy' })
    if ($button) { return ((Get-SelfXInfoText 'HealthAdvice_Compliance_Rest') + ' ' + $text) }
    return $text
}

function ConvertTo-SelfXHealthInfo {
    param([object[]]$Results)
    foreach ($result in $Results) {
        $property = Get-SelfXInfoText "Health_$($result.Id)"
        if ($result.Name) { $property += " ($($result.Name))" }
        $detailText = Format-SelfXUserTimeText "$($result.Detail)"
        if ("$($result.Id)" -eq 'Applications') { $detailText = Add-SelfXAppErrorText $detailText }
        # Row "Windows search": the case (Reason, a fixed list checked by ConvertFrom-SelfXHealthJson) selects the text in the language of the user.
        if ("$($result.Id)" -eq 'SearchIndex' -and $result.PSObject.Properties['Reason'] -and "$($result.Reason)" -cmatch '^(Normal|Busy|High|NotRunning|Unreadable|Invalid)$') {
            $detailText = Get-SelfXInfoText "Health_SearchIndex_$($result.Reason)" ([double]$result.MemoryGB).ToString('N1')
        }
        $value = (Get-SelfXInfoText "Health_$($result.Status)") + ' - ' + $detailText
        $item = New-SelfXInfoItem (Get-SelfXInfoText 'Category_Health') $property $value $result.Status
        $item | Add-Member -NotePropertyName Remediation -NotePropertyValue "$($result.Remediation)"
        # Optional first part of the repair in the context of the user (Health_Config.xml UserScript).
        $item | Add-Member -NotePropertyName UserRemediation -NotePropertyValue "$($result.UserRemediation)"
        # Repair that only opens a page of the Settings app in the window of the user (Health_Config.xml Settings).
        $item | Add-Member -NotePropertyName SettingsPage -NotePropertyValue "$($result.SettingsPage)"
        # The repair is assigned but not possible at the moment (HealthStatus.ps1, field FixBlocked; checked by ConvertFrom-SelfXHealthJson).
        $item | Add-Member -NotePropertyName FixBlocked -NotePropertyValue "$($result.FixBlocked)"
        $item | Add-Member -NotePropertyName FixBlockedUntil -NotePropertyValue "$($result.FixBlockedUntil)"
        # Technical identity of the check, used by the per-row recheck button.
        $item | Add-Member -NotePropertyName HealthId -NotePropertyValue "$($result.Id)"
        $item | Add-Member -NotePropertyName HealthName -NotePropertyValue "$($result.Name)"
        # Detail without the status prefix, shown on the status cards.
        $item | Add-Member -NotePropertyName Detail -NotePropertyValue $detailText
        # B22: the sentence in the language of the user (shown on the status cards and in the tray); Detail stays the technical text.
        $item | Add-Member -NotePropertyName DetailText -NotePropertyValue (ConvertTo-SelfXHealthPlainText $result)
        # Row "Company apps": the apps a retry of one app can help (checked by ConvertFrom-SelfXHealthJson; the service checks again).
        $item | Add-Member -NotePropertyName Apps -NotePropertyValue @($(if ("$($result.Id)" -eq 'Applications' -and $result.PSObject.Properties['Apps']) { @($result.Apps) }))
        # B23: row Compliance: what to do about the causes that the repair does not fix (empty for every other row).
        $item | Add-Member -NotePropertyName Advice -NotePropertyValue ([string](Get-SelfXComplianceAdvice -Result $result))
        $item
    }
}

function Set-SelfXInfoText {
    # Overlays the localized labels on the English defaults.
    param([hashtable]$Text = @{})
    $Script:SelfXInfoText = $Script:SelfXInfoDefaultText.Clone()
    foreach ($key in $Text.Keys) { if (-not [string]::IsNullOrEmpty($Text[$key])) { $Script:SelfXInfoText[$key] = $Text[$key] } }
}

function Get-SelfXHealthCheckInfo {
    # Re-runs one health check through the local service and returns its row(s).
    # A failure returns one Unknown row that keeps the check identity so it can be retried.
    # F10: -WaitForTurn (and -WaitState) are passed to the client only when given: the request then waits for its turn in the queue of the
    # service (Get-SelfXServiceHealthReport sends it again while the answer is BUSY).
    param([string]$Id, [string]$Name = '', [hashtable]$Text = @{}, [switch]$WaitForTurn, [System.Collections.IDictionary]$WaitState = $null)
    Set-SelfXInfoText $Text
    $turn = @{}
    if ($WaitForTurn) { $turn['WaitForTurn'] = $true; $turn['WaitState'] = $WaitState }
    try {
        ConvertTo-SelfXHealthInfo -Results @(Get-SelfXServiceHealthReport -Id $Id -Name $Name @turn)
    } catch {
        $property = Get-SelfXInfoText "Health_$Id"
        if ($Name) { $property += " ($Name)" }
        $item = New-SelfXInfoItem (Get-SelfXInfoText 'Category_Health') $property (Get-SelfXInfoText 'Health_Unavailable' $_.Exception.Message) 'Unknown'
        $item | Add-Member -NotePropertyName Remediation -NotePropertyValue ''
        $item | Add-Member -NotePropertyName UserRemediation -NotePropertyValue ''
        $item | Add-Member -NotePropertyName SettingsPage -NotePropertyValue ''
        $item | Add-Member -NotePropertyName FixBlocked -NotePropertyValue ''
        $item | Add-Member -NotePropertyName FixBlockedUntil -NotePropertyValue ''
        $item | Add-Member -NotePropertyName HealthId -NotePropertyValue $Id
        $item | Add-Member -NotePropertyName HealthName -NotePropertyValue $Name
        $item | Add-Member -NotePropertyName Detail -NotePropertyValue (Get-SelfXInfoText 'Health_Unavailable' $_.Exception.Message)
        $item | Add-Member -NotePropertyName Apps -NotePropertyValue @()
        $item | Add-Member -NotePropertyName Advice -NotePropertyValue ''
        $item
    }
}

function ConvertTo-SelfXStatusMessage {
    # Error text of the status job for the window banner and the logs. Absolute paths (drive and UNC) are replaced
    # by <path>, control characters by a space, and the text is shortened. The sentence stays readable.
    param([AllowNull()][string]$Text)
    $limit = 200
    $clean = [regex]::Replace("$Text", '[\x00-\x1F\x7F\u0080-\u009F\u2028\u2029]+', ' ')
    $clean = [regex]::Replace($clean, '\\\\[^\s\\"''<>|]+(?:\\[^"''<>|:*?]*)?', '<path>')
    $clean = [regex]::Replace($clean, '(?i)(?<![A-Za-z0-9])[A-Z]:\\[^"''<>|:*?]*', '<path>')
    $clean = $clean.Trim()
    if ($clean.Length -gt $limit) { $clean = $clean.Substring(0, $limit) }
    return $clean
}

function Get-SelfXStatusData {
    # Device status for the GUI and the tray icon (runs in a background runspace):
    #   Cached = status cache of the background checks (STATUS, immediate), Full = all checks now (HEALTH),
    #   Single = one check now. Returns Mode, Ok, Items (status rows), CollectedAt, IntervalMinutes,
    #   State, Id, Name and Message (error text when Ok is false).
    # SwitchedOff (Get-SelfXHealthSwitchedOff): checks that are switched off; their rows are dropped, also from an older status cache.
    # F10: -WaitForTurn (Full and Single): the request waits for its turn in the queue of the service; WaitState tells the window that it waits.
    param([ValidateSet('Cached', 'Full', 'Single')][string]$Mode, [string]$Id = '', [string]$Name = '', [hashtable]$Text = @{}, [string[]]$SwitchedOff = @(),
        [switch]$WaitForTurn, [System.Collections.IDictionary]$WaitState = $null)
    Set-SelfXInfoText $Text
    $turn = @{}
    if ($WaitForTurn) { $turn['WaitForTurn'] = $true; $turn['WaitState'] = $WaitState }
    $data = [pscustomobject]@{ Mode = $Mode; Ok = $true; Items = @(); CollectedAt = $null; IntervalMinutes = 0; State = ''; Id = $Id; Name = $Name; Message = '' }
    try {
        switch ($Mode) {
            'Cached' {
                $status = Get-SelfXServiceStatusCache
                $data.CollectedAt = $status.CollectedAt
                $data.IntervalMinutes = $status.IntervalMinutes
                $data.State = $status.State
                $cached = @(Remove-SelfXSwitchedOffHealthRows -Results @($status.Results) -SwitchedOff $SwitchedOff)
                if ($cached.Count) { $data.Items = @(ConvertTo-SelfXHealthInfo -Results $cached) }
            }
            'Full' {
                $data.Items = @(ConvertTo-SelfXHealthInfo -Results @(Get-SelfXServiceHealthReport @turn))
                $data.CollectedAt = [datetime]::UtcNow
            }
            'Single' {
                $data.Items = @(Get-SelfXHealthCheckInfo -Id $Id -Name $Name -Text $Text @turn)
                $data.CollectedAt = [datetime]::UtcNow
            }
        }
    } catch {
        $data.Ok = $false
        $data.Message = ConvertTo-SelfXStatusMessage $_.Exception.Message
    }
    return $data
}

function Get-SelfXHealthSwitchedOff {
    # The checks IME, Defender and BitLocker that are switched off: element <IME|Defender|BitLocker Enabled="false" /> of
    # Health_Config.xml, with the policy of SelfX before the file (Add-SelfXPolicyToConfig, when SelfXPolicy.ps1 is loaded). Same rule as
    # HealthStatus.ps1 (Test-SelfXHealthSwitchOn): only exactly one element with exactly "false" is off; a missing, doubled or other value
    # is on. A file that cannot be read gives an empty list (every row stays, as before). Read without DTD.
    param([Parameter(Mandatory = $true)][string]$Path, [object]$Policy = $null)
    $doc = New-Object Xml.XmlDocument
    $doc.XmlResolver = $null
    $reader = $null
    try {
        $settings = New-Object Xml.XmlReaderSettings
        $settings.DtdProcessing = [Xml.DtdProcessing]::Prohibit
        $settings.XmlResolver = $null
        $reader = [Xml.XmlReader]::Create($Path, $settings)
        $doc.Load($reader)
    } catch {
        return @()
    } finally {
        if ($reader) { $reader.Dispose() }
    }
    if ($null -eq $doc.DocumentElement -or $doc.DocumentElement.LocalName -ne 'HealthConfig') { return @() }
    if ($null -ne $Policy -and (Get-Command -Name Add-SelfXPolicyToConfig -CommandType Function -ErrorAction SilentlyContinue)) {
        $null = Add-SelfXPolicyToConfig -Document $doc -File 'Health_Config.xml' -Policy $Policy
    }
    $off = New-Object System.Collections.Generic.List[string]
    foreach ($id in 'IME', 'Defender', 'BitLocker', 'SecureBoot') {
        $nodes = @($doc.SelectNodes("/HealthConfig/$id"))
        if ($nodes.Count -eq 1 -and $nodes[0].GetAttribute('Enabled') -ceq 'false') { $off.Add($id) }
    }
    return $off.ToArray()
}

function Remove-SelfXSwitchedOffHealthRows {
    # Drops the rows of the switched-off checks (Id IME, Defender, BitLocker or SecureBoot) from status rows; every other row stays.
    param([object[]]$Results, [string[]]$SwitchedOff = @())
    $off = @($SwitchedOff | Where-Object { $_ -cin @('IME', 'Defender', 'BitLocker', 'SecureBoot') })
    return @(@($Results) | Where-Object { $_ -and -not ("$($_.Id)" -cin $off) })
}

function Get-SelfXSystemInfoCachePath {
    # Per-user cache of the last collected system information (no administrator data).
    return (Join-Path $env:LOCALAPPDATA 'SelfX\SystemInfo.json')
}

function Save-SelfXSystemInfoCache {
    # Stores the information rows (not the status rows) so the next start can show them immediately.
    param([object[]]$Items, [string]$Culture = '', [string]$Path = (Get-SelfXSystemInfoCachePath))
    $rows = @($Items | Where-Object { $_ -and -not "$($_.Status)" } | ForEach-Object {
        $row = [ordered]@{ Category = "$($_.Category)"; Property = "$($_.Property)"; Value = "$($_.Value)" }
        # The text for the ticket is kept, so a ticket made from the cache does not name a file server either.
        if ("$($_.TicketValue)") { $row['TicketValue'] = "$($_.TicketValue)" }
        [pscustomobject]$row })
    if (-not $rows.Count) { return }
    $folder = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
    $data = [pscustomobject]@{ CollectedAt = [datetime]::UtcNow.ToString('o'); Culture = $Culture; Items = $rows }
    $temp = "$Path.tmp"
    [IO.File]::WriteAllText($temp, (ConvertTo-Json -InputObject $data -Depth 4 -Compress), (New-Object Text.UTF8Encoding($false)))
    Move-Item -LiteralPath $temp -Destination $Path -Force
}

function Test-SelfXCachedRowAllowed {
	# May a cached row be shown with the settings of now? Only rows with a server name can be refused: they carry a TicketValue that differs
	# from the value. The row of the paths is known by a network path ("\\") in its value, every other one is a row of the check.
	param($Row, [bool]$DrivePaths, [bool]$DriveCheckNames)
	if (-not "$($Row.TicketValue)" -or "$($Row.Value)" -ceq "$($Row.TicketValue)") { return $true }
	if ("$($Row.Value)".Contains('\\')) { return $DrivePaths }
	return $DriveCheckNames
}

function Read-SelfXSystemInfoCache {
    # Returns CollectedAt and Items of the cache, or $null when it is missing, invalid or in another language. A row with the name of a file
    # server is dropped unless its setting is on now: DrivePaths (SystemInfo_Drive_Paths) or DriveCheckNames (check of the drives with
    # host names). The cache can be older than a change of the package or of the policy.
    param([string]$Culture = '', [string]$Path = (Get-SelfXSystemInfoCachePath), [bool]$DrivePaths = $false, [bool]$DriveCheckNames = $false)
    try {
        if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }
        $data = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($Path)) -ErrorAction Stop
        if ("$($data.Culture)" -ne $Culture) { return $null }
        $items = @($data.Items | Where-Object { $_.Category -and $_.Property -and (Test-SelfXCachedRowAllowed $_ $DrivePaths $DriveCheckNames) } | ForEach-Object {
            New-SelfXInfoItem "$($_.Category)" "$($_.Property)" "$($_.Value)" -TicketValue "$($_.TicketValue)" })
        if (-not $items.Count) { return $null }
        # Windows PowerShell 5.1 returns the time as text, PowerShell 7 already as [datetime] (kind lost when converted back to text).
        $collected = $data.CollectedAt
        if ($collected -is [datetime]) { $collected = $collected.ToUniversalTime() }
        else { $collected = [datetime]::Parse("$collected", [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::RoundtripKind) }
        return [pscustomobject]@{ CollectedAt = $collected; Items = $items }
    } catch { return $null }
}

# Runs a script block and returns $null instead of throwing, so one failing source does not stop the report.
function Invoke-SelfXSafe {
	param([scriptblock]$ScriptBlock)
	try { & $ScriptBlock } catch { $null }
}

# Display name of Windows from Win32_OperatingSystem.Caption (pure function), shared by the row "Windows version" and the text for
# Copilot Chat. The registry value ProductName is never used: Windows 11 keeps "Windows 10" in it. "Microsoft " at the start is
# removed and spaces are joined. A caption with a control character, other characters than letters, digits, spaces and ( ) . _ + -,
# more than 80 characters or without "Windows" at the start gives an empty name (the caller then leaves the name out).
function ConvertTo-SelfXWindowsName {
	param([AllowNull()][AllowEmptyString()][string]$Caption)
	if ([string]::IsNullOrWhiteSpace($Caption)) { return '' }
	if ($Caption -match '\p{C}') { return '' }
	$name = ($Caption.Trim() -replace '\s+', ' ') -replace '^(?i:Microsoft )', ''
	if ($name.Length -gt 80) { return '' }
	if ($name -cnotmatch '^Windows(?: [\p{L}\p{N}()._+-]+)+$') { return '' }
	return $name
}

function Format-SelfXBytes {
	param([double]$Bytes)
	if ($Bytes -ge 1TB) { return '{0:N1} TB' -f ($Bytes / 1TB) }
	return '{0:N1} GB' -f ($Bytes / 1GB)
}

# Parses "dsregcmd /status" into a hashtable (for example AzureAdJoined = YES).
function Get-SelfXDsregStatus {
	$result = @{}
	$output = Invoke-SelfXSafe { & "$env:SystemRoot\System32\dsregcmd.exe" /status 2>$null }
	foreach ($line in $output) {
		if ($line -match '^\s*([A-Za-z]+)\s*:\s*(.+?)\s*$') {
			if (-not $result.ContainsKey($Matches[1])) { $result[$Matches[1]] = $Matches[2] }
		}
	}
	return $result
}

# Returns the most recent Intune (OMA-DM) server contact of all MDM accounts.
# ServerLastAccessTime of the OMA-DM account (ConnInfo) is written in the local time of the device, although
# the value ends with "Z" (for example 20261106T123322Z at 12:33 CET = 11:33 UTC). Converting it from UTC would
# show a time in the future, so it is read as local time.
function ConvertFrom-SelfXOmaDmTime {
	param([string]$Value)
	$parsed = [datetime]::MinValue
	if ([datetime]::TryParseExact("$Value".Trim(), "yyyyMMdd'T'HHmmss'Z'", [Globalization.CultureInfo]::InvariantCulture,
		[Globalization.DateTimeStyles]::AssumeLocal, [ref]$parsed)) { return $parsed }
	return $null
}

function Get-SelfXIntuneLastSync {
	$accountsPath = 'HKLM:\SOFTWARE\Microsoft\Provisioning\OMADM\Accounts'
	$dates = foreach ($account in (Get-ChildItem -Path $accountsPath -ErrorAction SilentlyContinue)) {
		$time = (Get-ItemProperty -Path "$($account.PSPath)\Protected\ConnInfo" -ErrorAction SilentlyContinue).ServerLastAccessTime
		if ($time) { ConvertFrom-SelfXOmaDmTime $time }
	}
	$last = $dates | Sort-Object -Descending | Select-Object -First 1
	if ($last) { return $last.ToString('yyyy-MM-dd HH:mm:ss') }
	return Get-SelfXInfoText 'Not_Enrolled'
}

# Returns the UPN of the user that enrolled the device in Intune.
function Get-SelfXMdmEnrollmentUpn {
	foreach ($enrollment in (Get-ChildItem -Path 'HKLM:\SOFTWARE\Microsoft\Enrollments' -ErrorAction SilentlyContinue)) {
		$props = Get-ItemProperty -Path $enrollment.PSPath -ErrorAction SilentlyContinue
		if ($props.ProviderID -eq 'MS DM Server' -and $props.UPN) { return $props.UPN }
	}
	return $null
}

# Returns the SSID of the connected Wi-Fi network (netsh), or $null.
function Get-SelfXWifiSsid {
	$output = Invoke-SelfXSafe { & "$env:SystemRoot\System32\netsh.exe" wlan show interfaces 2>$null }
	foreach ($line in $output) {
		if ($line -match '^\s*SSID\s*:\s*(.+?)\s*$') { return $Matches[1] }
	}
	return $null
}

# Tests a TCP connection with a timeout. Used for the "Internet reachable" line.
function Test-SelfXTcpConnection {
	param(
		[string]$HostName,
		[int]$Port = 80,
		[int]$TimeoutMs = 3000
	)
	if (-not $HostName) { return $false }
	$client = New-Object System.Net.Sockets.TcpClient
	try {
		$async = $client.BeginConnect($HostName, $Port, $null, $null)
		if ($async.AsyncWaitHandle.WaitOne($TimeoutMs, $false) -and $client.Connected) {
			$client.EndConnect($async)
			return $true
		}
		return $false
	}
	catch { return $false }
	finally { $client.Close() }
}

# Adapters of common VPN clients (also used to keep VPN tunnels out of the LAN detection).
$Script:SelfXVpnAdapterPattern = 'VPN|AnyConnect|GlobalProtect|Fortinet|WireGuard|Pulse|Zscaler|PANGP|TAP-Windows'

# Detects an active VPN: Windows VPN profiles first, then adapters of common VPN clients.
function Test-SelfXVpnConnection {
	$vpn = @(Invoke-SelfXSafe { Get-VpnConnection -ErrorAction Stop }) + @(Invoke-SelfXSafe { Get-VpnConnection -AllUserConnection -ErrorAction Stop })
	if ($vpn | Where-Object { $_.ConnectionStatus -eq 'Connected' }) { return $true }
	$vpnAdapters = Invoke-SelfXSafe {
		Get-SelfXNetAdapters | Where-Object {
			$_.Status -eq 'Up' -and $_.InterfaceDescription -match $Script:SelfXVpnAdapterPattern
		}
	}
	return [bool]$vpnAdapters
}

# Classifies the connected adapters (objects of Get-SelfXNetAdapters, SelfXNetwork.ps1) into LAN, Wi-Fi and mobile broadband.
# An adapter counts when it is Up and either a hardware adapter or carries a default route (GatewayIndexes).
# Virtual network adapters of virtual machines (Hyper-V, VMware, VirtualBox guests) report the physical
# medium "Unspecified" and are no hardware adapters, so the default route identifies them as LAN connection.
# The virtual switch adapters of a Hyper-V host (vEthernet), VPN tunnels and Bluetooth never count as LAN.
function Get-SelfXConnectionTypes {
	param(
		[object[]]$Adapters = @(),
		[int[]]$GatewayIndexes = @()
	)
	$result = [pscustomobject]@{ Lan = $false; WiFi = $false; Wwan = $false }
	foreach ($adapter in @($Adapters | Where-Object { $_ -and "$($_.Status)" -eq 'Up' })) {
		$physicalMedium = "$($adapter.PhysicalMediaType)"
		$ndisMedium = "$($adapter.NdisPhysicalMedium)"
		$hardware = ($adapter.HardwareInterface -eq $true) -or ($adapter.ConnectorPresent -eq $true)
		$routed = $GatewayIndexes -contains [int]$adapter.ifIndex
		if (-not ($hardware -or $routed)) { continue }
		if ($physicalMedium -match '802\.11' -or $ndisMedium -eq '9') { $result.WiFi = $true; continue }
		if ($physicalMedium -eq 'Wireless WAN' -or $ndisMedium -eq '8') { $result.Wwan = $true; continue }
		if ($physicalMedium -match 'Bluetooth' -or $ndisMedium -eq '10') { continue }
		if ("$($adapter.InterfaceDescription)" -match $Script:SelfXVpnAdapterPattern -or "$($adapter.InterfaceDescription)" -match 'Hyper-V Virtual Ethernet Adapter') { continue }
		if (("$($adapter.MediaType)" -eq '802.3') -and (($hardware -and $physicalMedium -eq '802.3') -or $routed)) { $result.Lan = $true }
	}
	return $result
}

# Interface indexes with a default route (IPv4 or IPv6), i.e. adapters that connect to other networks.
function Get-SelfXGatewayInterfaceIndexes {
	return @(Invoke-SelfXSafe { Get-SelfXDefaultRouteInterfaceIndexes })
}

# Network measurements (optional, off by default). Targets come only from Network_Test_Config.xml
# (writable by administrators only), never from the user. Everything runs in the user context and only reads.

# True for a DNS name (letters, digits, hyphen, dots; labels up to 63 characters, total up to 253) or an IPv4 address.
function Test-SelfXNetworkHostName {
	param([string]$Name)
	if ([string]::IsNullOrEmpty($Name) -or $Name.Length -gt 253) { return $false }
	return ($Name -match '^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?(\.[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?)*\z')
}

# True for an IPv4 address in dotted notation (no DNS lookup is measured for it).
function Test-SelfXIPv4Literal {
	param([string]$Name)
	if ($Name -notmatch '^\d{1,3}(\.\d{1,3}){3}\z') { return $false }
	$address = $null
	return [Net.IPAddress]::TryParse($Name, [ref]$address)
}

# Groups and kinds of targets. The file selects from these fixed lists; it cannot add to them.
$Script:SelfXNetworkGroups = @('Local', 'Internet', 'Microsoft', 'Company')
$Script:SelfXNetworkKinds = @('Vpn', 'Intranet')

# Reads Network_Test_Config.xml. Entries that are not valid are skipped and named in Errors; a file that cannot
# be read switches the measurements off. Limits: up to MaxTargets targets, 1-5 samples, 200-5000 ms timeout.
# A target may name a Group (Local, Internet, Microsoft, Company; without Group it is measured but not part of the
# verdict) and, for Company only, a Kind (Vpn, Intranet).
function Read-SelfXNetworkTestConfig {
	param([Parameter(Mandatory = $true)][string]$Path, [int]$MaxTargets = 12)
	$errors = New-Object System.Collections.Generic.List[string]
	$targets = New-Object System.Collections.Generic.List[object]
	$result = [pscustomobject]@{ Enabled = $false; Gateway = $true; Microsoft = $true; HostNames = $true; Drives = $false; Samples = 3; TimeoutMs = 2000; Targets = @(); Errors = @() }
	$doc = New-Object Xml.XmlDocument
	$doc.XmlResolver = $null
	$reader = $null
	try {
		$settings = New-Object Xml.XmlReaderSettings
		$settings.DtdProcessing = [Xml.DtdProcessing]::Prohibit
		$settings.XmlResolver = $null
		$reader = [Xml.XmlReader]::Create($Path, $settings)
		$doc.Load($reader)
	} catch {
		$result.Errors = @("The file cannot be read: $($_.Exception.Message)")
		return $result
	} finally {
		if ($reader) { $reader.Dispose() }
	}
	# R4: the policy of SelfX comes before the file (Network_Enabled, Network_Microsoft, Network_Drives; in memory only). Its text is part of the runspace.
	if (Get-Command -Name Get-SelfXPolicy -CommandType Function -ErrorAction SilentlyContinue) {
		$null = Add-SelfXPolicyToConfig -Document $doc -File 'Network_Test_Config.xml' -Policy (Get-SelfXPolicy)
	}
	$node = $doc.SelectSingleNode('/Network_Test_Config/Settings')
	if (-not $node) { $result.Errors = @('Settings element is missing.'); return $result }
	$result.Enabled = ($node.GetAttribute('Enabled').Trim() -eq 'True')
	$result.Gateway = ($node.GetAttribute('Gateway').Trim() -ne 'False')
	$result.Microsoft = ($node.GetAttribute('Microsoft').Trim() -ne 'False')
	$result.HostNames = ($node.GetAttribute('HostNames').Trim() -ne 'False')
	# Off unless the file says exactly True: the check opens connections to the file servers of the network drives.
	$result.Drives = ($node.GetAttribute('Drives').Trim() -eq 'True')
	$value = 0
	$text = $node.GetAttribute('Samples').Trim()
	if ($text) {
		if ([int]::TryParse($text, [ref]$value) -and $value -ge 1 -and $value -le 5) { $result.Samples = $value }
		else { $errors.Add('Samples must be a number from 1 to 5: 3 is used.') }
	}
	$text = $node.GetAttribute('TimeoutMs').Trim()
	if ($text) {
		if ([int]::TryParse($text, [ref]$value) -and $value -ge 200 -and $value -le 5000) { $result.TimeoutMs = $value }
		else { $errors.Add('TimeoutMs must be a number from 200 to 5000: 2000 is used.') }
	}
	$count = 0
	foreach ($target in @($doc.SelectNodes('/Network_Test_Config/Targets/Target'))) {
		$count++
		if ($count -gt $MaxTargets) { $errors.Add("More than $MaxTargets targets: the rest is ignored."); break }
		$label = $target.GetAttribute('Label').Trim()
		$name = $target.GetAttribute('Host').Trim()
		$portText = $target.GetAttribute('Port').Trim()
		$group = $target.GetAttribute('Group').Trim()
		$kind = $target.GetAttribute('Kind').Trim()
		if ($label -notmatch '^[A-Za-z0-9._ -]{1,40}\z') { $errors.Add("Target $count has no valid Label (letters, digits . _ - and space, up to 40)."); continue }
		if (-not (Test-SelfXNetworkHostName $name)) { $errors.Add("Target '$label' has no valid Host (DNS name or IPv4 address): skipped."); continue }
		$port = 0
		if ($portText) {
			if (-not ([int]::TryParse($portText, [ref]$port) -and $port -ge 1 -and $port -le 65535)) { $errors.Add("Target '$label' has no valid Port (1-65535): skipped."); continue }
		}
		if ($group -and ($Script:SelfXNetworkGroups -cnotcontains $group)) { $errors.Add("Target '$label' has no valid Group (Local, Internet, Microsoft, Company): skipped."); continue }
		if ($kind) {
			if ($Script:SelfXNetworkKinds -cnotcontains $kind) { $errors.Add("Target '$label' has no valid Kind (Vpn, Intranet): skipped."); continue }
			if ($group -cne 'Company') { $errors.Add("Target '$label': Kind is only valid with Group Company: skipped."); continue }
		}
		if (@($targets | Where-Object { $_.Label -eq $label }).Count) { $errors.Add("Target '$label' is listed twice: the first entry is used."); continue }
		$targets.Add([pscustomobject]@{ Label = $label; Host = $name; Port = $port; Group = $group; Kind = $kind })
	}
	$result.Targets = $targets.ToArray()
	$result.Errors = $errors.ToArray()
	return $result
}

# Minimum, average and maximum (whole milliseconds) of the samples; $null in Samples = lost or failed.
function Get-SelfXLatencyStats {
	param([object[]]$Samples = @())
	$values = @($Samples | Where-Object { $null -ne $_ } | ForEach-Object { [double]$_ })
	$sent = @($Samples).Count
	$stats = [pscustomobject]@{ Sent = $sent; Lost = ($sent - $values.Count); Min = $null; Avg = $null; Max = $null }
	if ($values.Count) {
		$measure = $values | Measure-Object -Minimum -Maximum -Average
		$stats.Min = [int][math]::Round($measure.Minimum)
		$stats.Avg = [int][math]::Round($measure.Average)
		$stats.Max = [int][math]::Round($measure.Maximum)
	}
	return $stats
}

# Time of a name resolution through the Windows resolver (its cache applies, so repeated samples can be faster).
# Returns Stats, Address (first IPv4 address, otherwise the first address; $null if it did not resolve) and Skipped
# (the Deadline was reached before all samples were taken).
function Measure-SelfXDnsLatency {
	param([string]$HostName, [int]$Samples = 3, [int]$TimeoutMs = 2000, [datetime]$Deadline = [datetime]::MaxValue)
	$times = New-Object System.Collections.Generic.List[object]
	$address = $null
	for ($i = 0; $i -lt $Samples; $i++) {
		if ([datetime]::UtcNow -gt $Deadline) { break }
		$elapsed = $null
		try {
			$stopwatch = [Diagnostics.Stopwatch]::StartNew()
			$task = [Net.Dns]::GetHostAddressesAsync($HostName)
			if ($task.Wait($TimeoutMs)) {
				$stopwatch.Stop()
				$found = @($task.Result)
				if ($found.Count) {
					$elapsed = $stopwatch.Elapsed.TotalMilliseconds
					if (-not $address) {
						$ipv4 = @($found | Where-Object { $_.AddressFamily -eq [Net.Sockets.AddressFamily]::InterNetwork })
						$address = "$(if ($ipv4.Count) { $ipv4[0] } else { $found[0] })"
					}
				}
			}
		} catch { $elapsed = $null }
		$times.Add($elapsed)
	}
	return [pscustomobject]@{ Stats = (Get-SelfXLatencyStats $times.ToArray()); Address = $address; Skipped = ($times.Count -lt $Samples) }
}

# Time to open a TCP connection to Address:Port (the connection is closed at once, no data is sent).
function Measure-SelfXTcpLatency {
	param([string]$Address, [int]$Port, [int]$Samples = 3, [int]$TimeoutMs = 2000, [datetime]$Deadline = [datetime]::MaxValue)
	$times = New-Object System.Collections.Generic.List[object]
	for ($i = 0; $i -lt $Samples; $i++) {
		if ([datetime]::UtcNow -gt $Deadline) { break }
		$elapsed = $null
		$client = New-Object System.Net.Sockets.TcpClient
		try {
			$stopwatch = [Diagnostics.Stopwatch]::StartNew()
			$async = $client.BeginConnect($Address, $Port, $null, $null)
			if ($async.AsyncWaitHandle.WaitOne($TimeoutMs, $false) -and $client.Connected) {
				$client.EndConnect($async)
				$stopwatch.Stop()
				$elapsed = $stopwatch.Elapsed.TotalMilliseconds
			}
		} catch { $elapsed = $null }
		finally { $client.Close() }
		$times.Add($elapsed)
	}
	return [pscustomobject]@{ Stats = (Get-SelfXLatencyStats $times.ToArray()); Skipped = ($times.Count -lt $Samples) }
}

# Round-trip time of ICMP echo requests to Address (used for the default gateway).
function Measure-SelfXPingLatency {
	param([string]$Address, [int]$Samples = 3, [int]$TimeoutMs = 2000, [datetime]$Deadline = [datetime]::MaxValue)
	$times = New-Object System.Collections.Generic.List[object]
	$ping = New-Object System.Net.NetworkInformation.Ping
	try {
		for ($i = 0; $i -lt $Samples; $i++) {
			if ([datetime]::UtcNow -gt $Deadline) { break }
			$elapsed = $null
			try {
				$reply = $ping.Send($Address, $TimeoutMs)
				if ($reply.Status -eq [Net.NetworkInformation.IPStatus]::Success) { $elapsed = [double]$reply.RoundtripTime }
			} catch { $elapsed = $null }
			$times.Add($elapsed)
		}
	} finally { $ping.Dispose() }
	return [pscustomobject]@{ Stats = (Get-SelfXLatencyStats $times.ToArray()); Skipped = ($times.Count -lt $Samples) }
}

# Text and status of one measurement: all lost = Error, some lost = Pending (warning), otherwise no status.
function ConvertTo-SelfXLatencyInfo {
	param($Measurement)
	if ($Measurement.Skipped -and -not $Measurement.Stats.Sent) {
		return [pscustomobject]@{ Value = (Get-SelfXInfoText 'Latency_Skipped'); Status = '' }
	}
	$stats = $Measurement.Stats
	if ($stats.Lost -ge $stats.Sent) {
		return [pscustomobject]@{ Value = (Get-SelfXInfoText 'Latency_Failed' $stats.Lost $stats.Sent); Status = 'Error' }
	}
	$status = $(if ($stats.Lost) { 'Pending' } else { '' })
	return [pscustomobject]@{ Value = (Get-SelfXInfoText 'Latency_Value' $stats.Avg $stats.Min $stats.Max $stats.Lost $stats.Sent); Status = $status }
}

# Outcome of one measurement series: NotMeasured (no sample taken), Failed (all samples lost) or Reached.
function Get-SelfXMeasurementOutcome {
	param($Measurement)
	if (-not $Measurement.Stats.Sent) { return 'NotMeasured' }
	if ($Measurement.Stats.Lost -ge $Measurement.Stats.Sent) { return 'Failed' }
	return 'Reached'
}

# State of a group from the number of reached and failed targets: None (nothing measured), Ok, Partial or Fail.
function Get-SelfXGroupState {
	param([int]$Reached = 0, [int]$Failed = 0)
	if (($Reached + $Failed) -le 0) { return 'None' }
	if ($Failed -le 0) { return 'Ok' }
	if ($Reached -le 0) { return 'Fail' }
	return 'Partial'
}

# The verdict as an Id (Verdict_<Id> is the text). Pure function: only the group states (Drives is the optional stage) and the question whether
# the failing company targets are expected to need a VPN go in. A gateway that does not answer ping does not count as
# "router down" while the internet works (many firewalls drop ICMP): it only makes the result "Partial".
function Get-SelfXConnectionVerdict {
	param(
		[ValidateSet('Ok', 'Partial', 'Fail', 'None')][string]$Local = 'None',
		[ValidateSet('Ok', 'Partial', 'Fail', 'None')][string]$Internet = 'None',
		[ValidateSet('Ok', 'Partial', 'Fail', 'None')][string]$Microsoft = 'None',
		[ValidateSet('Ok', 'Partial', 'Fail', 'None')][string]$Company = 'None',
		[ValidateSet('Ok', 'Partial', 'Fail', 'None')][string]$Drives = 'None',
		[bool]$CompanyVpnExpected = $true
	)
	$internetUp = ($Internet -eq 'Ok' -or $Internet -eq 'Partial')
	if ($Local -eq 'Fail' -and -not $internetUp) { return 'LocalDown' }
	if ($Internet -eq 'Fail') { return 'InternetDown' }
	if ($internetUp) {
		if ($Microsoft -eq 'Fail') { return 'MicrosoftDown' }
		if ($Company -eq 'Fail') { return $(if ($CompanyVpnExpected) { 'CompanyVpn' } else { 'CompanyIntranet' }) }
		if ($Drives -eq 'Fail') { return 'DrivesDown' }
	}
	$states = @($Local, $Internet, $Microsoft, $Company, $Drives)
	if ($states -contains 'Fail' -or $states -contains 'Partial') { return 'Partial' }
	if ($states -contains 'Ok') { return 'AllOk' }
	return 'NoData'
}

# Status of an info row for a group state (OK, Pending, Error or none) and for a verdict.
function Get-SelfXCheckStatus {
	param([string]$State)
	switch ($State) { 'Ok' { return 'OK' } 'Partial' { return 'Pending' } 'Fail' { return 'Error' } default { return '' } }
}
function Get-SelfXVerdictStatus {
	param([string]$Verdict)
	switch ($Verdict) { 'AllOk' { return 'OK' } 'Partial' { return 'Pending' } 'NoData' { return '' } default { return 'Error' } }
}

# Value of a measurement row: with HostNames = False only the result, without the name and port of the target.
function Format-SelfXMeasureValue {
	param([string]$HostText, [string]$Result, [bool]$ShowHost = $true)
	if ($ShowHost) { return ('{0}: {1}' -f $HostText, $Result) }
	return $Result
}

# Waiting time of one probe of the drives: TimeoutMs, at most the rest of the time limit. 0 = too little time is left for a fair probe.
$Script:SelfXMinProbeMs = 200
function Get-SelfXProbeTimeout {
	param([int]$TimeoutMs, [datetime]$Deadline, [datetime]$Now = [datetime]::UtcNow)
	$rest = ($Deadline - $Now).TotalMilliseconds
	if ($rest -lt $Script:SelfXMinProbeMs) { return 0 }
	return [int][Math]::Min([double]$TimeoutMs, $rest)
}

# Optional stage of the connection check (F5): for each network drive, can its file server be reached on TCP 445? One name lookup and one
# connection per server, opened and closed at once. Nothing is sent: no SMB session, no sign-in (so no Kerberos and no NTLM), no access
# to a share or a file. Drives are objects of Get-SelfXNetworkDrives; a drive without a server that can be checked is left out. Returns
# Reached and Failed (number of drives), Checked (drives with a server) and Items (one row per drive).
function Get-SelfXDriveMeasure {
	param([string]$Category, [object[]]$Drives = @(), [int]$TimeoutMs = 2000, [datetime]$Deadline = [datetime]::MaxValue, [bool]$ShowHosts = $true)
	$result = [pscustomobject]@{ Reached = 0; Failed = 0; Checked = 0; Items = @() }
	$servers = @{}
	$rows = New-Object System.Collections.Generic.List[object]
	foreach ($drive in @($Drives | Where-Object { $_ -and $_.Server })) {
		$result.Checked++
		if ($drive.Dfs) {
			# Not contacted and not counted: an answer would come from a domain controller, not from the file server of the drive.
			$text = Get-SelfXInfoText 'Latency_Dfs'
			$rows.Add((New-SelfXInfoItem $Category (Get-SelfXInfoText 'Latency_Drive' $drive.Letter) (Format-SelfXMeasureValue $drive.Server $text $ShowHosts) '' -TicketValue (Format-SelfXMeasureValue $drive.MaskedServer $text $ShowHosts)))
			continue
		}
		$key = "$($drive.Server)".ToLowerInvariant()
		if (-not $servers.ContainsKey($key)) {
			$limit = $TimeoutMs
			$notMeasured = [pscustomobject]@{ Stats = (Get-SelfXLatencyStats @()); Skipped = $true }
			$measure = $notMeasured
			if ($servers.Count -lt $Script:SelfXMaxDriveServers) {
				$address = $drive.Server
				if (-not (Test-SelfXIPv4Literal $address)) {
					$limit = Get-SelfXProbeTimeout -TimeoutMs $TimeoutMs -Deadline $Deadline
					$address = $null
					if ($limit) {
						$measure = Measure-SelfXDnsLatency -HostName $drive.Server -Samples 1 -TimeoutMs $limit -Deadline $Deadline
						$address = $measure.Address
					}
				}
				if ($address) {
					$limit = Get-SelfXProbeTimeout -TimeoutMs $TimeoutMs -Deadline $Deadline
					$measure = $notMeasured
					if ($limit) { $measure = Measure-SelfXTcpLatency -Address $address -Port $Script:SelfXSmbPort -Samples 1 -TimeoutMs $limit -Deadline $Deadline }
				}
				# A probe that the time limit of the run cut short says nothing about the server: not measured, not a failure.
				if ($limit -lt $TimeoutMs -and (Get-SelfXMeasurementOutcome $measure) -eq 'Failed' -and -not (Get-SelfXProbeTimeout -TimeoutMs $TimeoutMs -Deadline $Deadline)) { $measure = $notMeasured }
			}
			$servers[$key] = $measure
		}
		$info = ConvertTo-SelfXLatencyInfo $servers[$key]
		$outcome = Get-SelfXMeasurementOutcome $servers[$key]
		if ($outcome -eq 'Reached') { $result.Reached++ } elseif ($outcome -eq 'Failed') { $result.Failed++ }
		$shown = Format-SelfXMeasureValue ('{0}:{1}' -f $drive.Server, $Script:SelfXSmbPort) $info.Value $ShowHosts
		$ticket = Format-SelfXMeasureValue ('{0}:{1}' -f $drive.MaskedServer, $Script:SelfXSmbPort) $info.Value $ShowHosts
		$rows.Add((New-SelfXInfoItem $Category (Get-SelfXInfoText 'Latency_Drive' $drive.Letter) $shown $info.Status -TicketValue $ticket))
	}
	$result.Items = $rows.ToArray()
	return $result
}

# Info items for the network measurements: first the four group rows and the result sentence, then the details:
# default gateway (ping), per target the DNS lookup and, with a Port, the connection time. Targets are measured
# in the order Local, Internet, Microsoft, Company, others. The whole run stops after DeadlineSeconds; targets not
# reached are shown as not measured and do not count. InternetTestReachable is the result of the "Internet reachable"
# test of the system information (counts as one Internet target); $null = no result. Drives: the network drives for the optional stage
# (Config.Drives); it is measured last and has no row when it is off or no drive has a file server that can be checked.
function Get-SelfXNetworkMeasureItems {
	param(
		[string]$Category,
		$Config,
		[string[]]$Gateways = @(),
		[object]$InternetTestReachable = $null,
		[int]$DeadlineSeconds = 15,
		[object[]]$Drives = @()
	)
	if (-not $Config -or -not $Config.Enabled) { return @() }
	$details = New-Object System.Collections.Generic.List[object]
	$deadline = [datetime]::UtcNow.AddSeconds($DeadlineSeconds)
	$showHosts = ($null -eq $Config.HostNames) -or [bool]$Config.HostNames
	$useMicrosoft = ($null -eq $Config.Microsoft) -or [bool]$Config.Microsoft
	$reached = @{ Local = 0; Internet = 0; Microsoft = 0; Company = 0 }
	$failed = @{ Local = 0; Internet = 0; Microsoft = 0; Company = 0 }
	$companyFailedKinds = New-Object System.Collections.Generic.List[string]
	if ($null -ne $InternetTestReachable) {
		if ([bool]$InternetTestReachable) { $reached['Internet']++ } else { $failed['Internet']++ }
	}
	if ($Config.Gateway) {
		$gateway = @($Gateways | Where-Object { Test-SelfXIPv4Literal $_ } | Select-Object -First 1)
		if ($gateway.Count) {
			$ping = Measure-SelfXPingLatency -Address $gateway[0] -Samples $Config.Samples -TimeoutMs $Config.TimeoutMs -Deadline $deadline
			$info = ConvertTo-SelfXLatencyInfo $ping
			$details.Add((New-SelfXInfoItem $Category (Get-SelfXInfoText 'Latency_Gateway') $info.Value $info.Status))
			$outcome = Get-SelfXMeasurementOutcome $ping
			if ($outcome -eq 'Reached') { $reached['Local']++ } elseif ($outcome -eq 'Failed') { $failed['Local']++ }
		}
	}
	$rank = @{ Local = 0; Internet = 1; Microsoft = 2; Company = 3 }
	$index = 0
	$ordered = @(@($Config.Targets) | Where-Object { $_ } | ForEach-Object {
		$groupName = "$($_.Group)"
		[pscustomobject]@{ Target = $_; Rank = $(if ($rank.ContainsKey($groupName)) { $rank[$groupName] } else { 9 }); Index = $index++ }
	} | Sort-Object Rank, Index | ForEach-Object { $_.Target })
	foreach ($target in $ordered) {
		$group = "$($target.Group)"
		if ($group -eq 'Microsoft' -and -not $useMicrosoft) { continue }
		$address = $target.Host
		$dnsSkipped = $false
		$outcome = 'NotMeasured'
		if (-not (Test-SelfXIPv4Literal $target.Host)) {
			$dns = Measure-SelfXDnsLatency -HostName $target.Host -Samples $Config.Samples -TimeoutMs $Config.TimeoutMs -Deadline $deadline
			$info = ConvertTo-SelfXLatencyInfo $dns
			$details.Add((New-SelfXInfoItem $Category (Get-SelfXInfoText 'Latency_Dns' $target.Label) (Format-SelfXMeasureValue $target.Host $info.Value $showHosts) $info.Status))
			$address = $dns.Address
			$dnsSkipped = ($dns.Skipped -and -not $dns.Stats.Sent)
			$outcome = Get-SelfXMeasurementOutcome $dns
		}
		if ($target.Port -gt 0) {
			if ($address) {
				$tcp = Measure-SelfXTcpLatency -Address $address -Port $target.Port -Samples $Config.Samples -TimeoutMs $Config.TimeoutMs -Deadline $deadline
				$info = ConvertTo-SelfXLatencyInfo $tcp
				$outcome = Get-SelfXMeasurementOutcome $tcp
			} elseif ($dnsSkipped) {
				$info = [pscustomobject]@{ Value = (Get-SelfXInfoText 'Latency_Skipped'); Status = '' }
				$outcome = 'NotMeasured'
			} else {
				$info = [pscustomobject]@{ Value = (Get-SelfXInfoText 'Latency_Failed' $Config.Samples $Config.Samples); Status = 'Error' }
				$outcome = 'Failed'
			}
			$details.Add((New-SelfXInfoItem $Category (Get-SelfXInfoText 'Latency_Connection' $target.Label) (Format-SelfXMeasureValue ('{0}:{1}' -f $target.Host, $target.Port) $info.Value $showHosts) $info.Status))
		}
		if ($reached.ContainsKey($group)) {
			if ($outcome -eq 'Reached') { $reached[$group]++ }
			elseif ($outcome -eq 'Failed') {
				$failed[$group]++
				if ($group -eq 'Company') { $companyFailedKinds.Add("$($target.Kind)") }
			}
		}
	}
	$driveMeasure = $null
	if ($Config.Drives -eq $true) { $driveMeasure = Get-SelfXDriveMeasure -Category $Category -Drives $Drives -TimeoutMs $Config.TimeoutMs -Deadline $deadline -ShowHosts $showHosts }
	$summary = New-Object System.Collections.Generic.List[object]
	$states = @{}
	foreach ($group in $Script:SelfXNetworkGroups) {
		if ($group -eq 'Microsoft' -and -not $useMicrosoft) { $states[$group] = 'None'; continue }
		$state = Get-SelfXGroupState -Reached $reached[$group] -Failed $failed[$group]
		$states[$group] = $state
		$total = $reached[$group] + $failed[$group]
		$text = $(if ($state -eq 'None') { Get-SelfXInfoText 'Check_State_None' } else { Get-SelfXInfoText "Check_State_$state" $reached[$group] $total })
		$summary.Add((New-SelfXInfoItem $Category (Get-SelfXInfoText "Check_$group") $text (Get-SelfXCheckStatus $state)))
	}
	$driveState = 'None'
	if ($driveMeasure -and $driveMeasure.Checked) {
		$driveState = Get-SelfXGroupState -Reached $driveMeasure.Reached -Failed $driveMeasure.Failed
		$text = $(if ($driveState -eq 'None') { Get-SelfXInfoText 'Check_State_None' } else { Get-SelfXInfoText "Check_State_$driveState" $driveMeasure.Reached ($driveMeasure.Reached + $driveMeasure.Failed) })
		$summary.Add((New-SelfXInfoItem $Category (Get-SelfXInfoText 'Check_Drives') $text (Get-SelfXCheckStatus $driveState)))
		foreach ($row in $driveMeasure.Items) { $details.Add($row) }
	}
	$vpnExpected = ($companyFailedKinds.Count -eq 0) -or (@($companyFailedKinds | Where-Object { $_ -ne 'Intranet' }).Count -gt 0)
	$verdict = Get-SelfXConnectionVerdict -Local $states['Local'] -Internet $states['Internet'] -Microsoft $states['Microsoft'] -Company $states['Company'] -Drives $driveState -CompanyVpnExpected $vpnExpected
	$summary.Add((New-SelfXInfoItem $Category (Get-SelfXInfoText 'Check_Result') (Get-SelfXInfoText "Verdict_$verdict") (Get-SelfXVerdictStatus $verdict)))
	return (@($summary.ToArray()) + @($details.ToArray()))
}

# Collects all information and returns a list of Category/Property/Value objects.
function Get-SelfXSystemInfo {
	param(
		[string]$InternetTestHost = 'www.msftconnecttest.com',
		[int]$InternetTestPort = 80,
		[string]$NetworkTestConfigPath = '',
		[hashtable]$Text = @{},
		[switch]$IncludeHealth,
		# Environment_Mode TerminalServer (SelfXEnvironment.ps1, Get-SelfXViewScope): no rows of LAN, Wi-Fi, mobile and VPN.
		[switch]$TerminalServer,
		# Rows of the class Server (device, Windows, management, addresses, connection check). False for a normal user on a terminal server.
		[bool]$ServerRows = $true,
		# SystemInfo_Drive_Paths: the row "Network drives" shows the network path of each drive (only with ServerRows).
		[bool]$DrivePaths = $false
	)

	# Overlay the localized labels on the English defaults.
	Set-SelfXInfoText $Text
	$L = { param($k) Get-SelfXInfoText $k }
	# All local times below (boot, Intune sync, collected at) use the current time zone of the user.
	Update-SelfXTimeZone

	$items = New-Object System.Collections.Generic.List[object]
	$yesNo = { param($v) if ($v) { Get-SelfXInfoText 'Yes' } else { Get-SelfXInfoText 'No' } }
	# dsregcmd reports YES/NO in English; show them in the UI language.
	$dsregYesNo = { param($v) switch ("$v") { 'YES' { Get-SelfXInfoText 'Yes' } 'NO' { Get-SelfXInfoText 'No' } default { $v } } }

	$catDevice = Get-SelfXInfoText 'Category_Device'
	$catWindows = Get-SelfXInfoText 'Category_Windows'
	$catUser = Get-SelfXInfoText 'Category_User'
	$catNetwork = Get-SelfXInfoText 'Category_Network'
	$catReport = Get-SelfXInfoText 'Category_Report'

	# CIM and registry sources; each one may fail on its own without stopping the report. Environment_Mode TerminalServer: rows of the
	# class Server (the device, Windows, the management and the addresses of the server) only with ServerRows (elevated administrators),
	# and the kinds of connection (LAN, Wi-Fi, mobile, VPN) not at all. What is not shown is not read (no dsregcmd, no internet test).
	if ($ServerRows) {
		$cs   = Invoke-SelfXSafe { Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop }
		$os   = Invoke-SelfXSafe { Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop }
		$bios = Invoke-SelfXSafe { Get-CimInstance -ClassName Win32_BIOS -ErrorAction Stop }
		$cpu  = Invoke-SelfXSafe { Get-CimInstance -ClassName Win32_Processor -ErrorAction Stop | Select-Object -First 1 }
		$cv   = Invoke-SelfXSafe { Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop }

		# Device
		$items.Add((New-SelfXInfoItem $catDevice (& $L 'Computer_Name') $env:COMPUTERNAME))
		$items.Add((New-SelfXInfoItem $catDevice (& $L 'Manufacturer') $cs.Manufacturer))
		$items.Add((New-SelfXInfoItem $catDevice (& $L 'Model') $cs.Model))
		$items.Add((New-SelfXInfoItem $catDevice (& $L 'Serial_Number') $bios.SerialNumber))
		$items.Add((New-SelfXInfoItem $catDevice (& $L 'BIOS_Version') $bios.SMBIOSBIOSVersion))
		$items.Add((New-SelfXInfoItem $catDevice (& $L 'Processor') ("$($cpu.Name)".Trim())))
		if ($cs.TotalPhysicalMemory) {
			$items.Add((New-SelfXInfoItem $catDevice (& $L 'Memory') (Format-SelfXBytes $cs.TotalPhysicalMemory)))
		}
		$systemDrive = Invoke-SelfXSafe { Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'" -ErrorAction Stop }
		if ($systemDrive.Size) {
			$freePercent = [math]::Round(($systemDrive.FreeSpace / $systemDrive.Size) * 100)
			$items.Add((New-SelfXInfoItem $catDevice (Get-SelfXInfoText 'Free_Space' $env:SystemDrive) (Get-SelfXInfoText 'Free_Space_Value' (Format-SelfXBytes $systemDrive.FreeSpace) (Format-SelfXBytes $systemDrive.Size) $freePercent)))
		}
		$battery = Invoke-SelfXSafe { Get-CimInstance -ClassName Win32_Battery -ErrorAction Stop | Select-Object -First 1 }
		if ($battery) {
			$items.Add((New-SelfXInfoItem $catDevice (& $L 'Battery') ("$($battery.EstimatedChargeRemaining)%")))
		}
	}
	# Citrix Workspace app (only when installed); the row also goes into the support ticket (device information).
	$citrixText = Invoke-SelfXSafe { Get-SelfXCitrixWorkspaceText }
	if ($citrixText) { $items.Add((New-SelfXInfoItem $catDevice 'Citrix Workspace' $citrixText)) }

	# Windows
	if ($ServerRows) {
		$osName = ConvertTo-SelfXWindowsName -Caption $os.Caption
		$items.Add((New-SelfXInfoItem $catWindows (& $L 'Windows_Version') ("$osName $($cv.DisplayVersion)".Trim())))
		if ($cv.CurrentBuild) {
			$build = $cv.CurrentBuild
			if ($null -ne $cv.UBR) { $build = "$build.$($cv.UBR)" }
			$items.Add((New-SelfXInfoItem $catWindows (& $L 'OS_Build') $build))
		}
		if ($os.LastBootUpTime) {
			$uptime = (Get-Date) - $os.LastBootUpTime
			$items.Add((New-SelfXInfoItem $catWindows (& $L 'Last_Boot') $os.LastBootUpTime.ToString('yyyy-MM-dd HH:mm:ss')))
			$uptimeInfo = Get-SelfXUptimeInfo -Uptime $uptime
			$items.Add((New-SelfXInfoItem $catWindows (& $L 'Uptime') $uptimeInfo.Value $uptimeInfo.Status))
		}
		$lastUpdate = Invoke-SelfXSafe { Get-HotFix -ErrorAction Stop | Where-Object { $_.InstalledOn } | Sort-Object InstalledOn -Descending | Select-Object -First 1 }
		if ($lastUpdate) {
			$items.Add((New-SelfXInfoItem $catWindows (& $L 'Last_Update') ('{0} ({1})' -f $lastUpdate.InstalledOn.ToString('yyyy-MM-dd'), $lastUpdate.HotFixID)))
		}
	}
	$items.Add((New-SelfXInfoItem $catWindows (& $L 'Time_Zone') (Invoke-SelfXSafe { (Get-TimeZone).DisplayName })))

	# User and management
	$upn = Invoke-SelfXSafe { & "$env:SystemRoot\System32\whoami.exe" /upn 2>$null }
	$items.Add((New-SelfXInfoItem $catUser (& $L 'Current_User') "$env:USERDOMAIN\$env:USERNAME"))
	if ("$upn" -match '@') { $items.Add((New-SelfXInfoItem $catUser (& $L 'User_Principal_Name') "$upn".Trim())) }
	if ($ServerRows) {
		$dsreg = Get-SelfXDsregStatus
		$items.Add((New-SelfXInfoItem $catUser (& $L 'Domain') $cs.Domain))
		$items.Add((New-SelfXInfoItem $catUser (& $L 'Entra_Joined') (& $dsregYesNo $dsreg['AzureAdJoined'])))
		$items.Add((New-SelfXInfoItem $catUser (& $L 'Domain_Joined') (& $dsregYesNo $dsreg['DomainJoined'])))
		if ($dsreg['TenantName']) { $items.Add((New-SelfXInfoItem $catUser (& $L 'Tenant') $dsreg['TenantName'])) }
		if ($dsreg['DeviceId']) { $items.Add((New-SelfXInfoItem $catUser (& $L 'Entra_Device_Id') $dsreg['DeviceId'])) }
		$mdmUpn = Get-SelfXMdmEnrollmentUpn
		if ($mdmUpn) { $items.Add((New-SelfXInfoItem $catUser (& $L 'Intune_User') $mdmUpn)) }
		$items.Add((New-SelfXInfoItem $catUser (& $L 'Intune_Last_Sync') (Get-SelfXIntuneLastSync)))
	}

	# Network: connection types, VPN, internet test and addresses of all IP-enabled adapters
	$netAdapters = $null
	if (-not $TerminalServer) {
		$netAdapters = @(Invoke-SelfXSafe { Get-SelfXNetAdapters })
		$connections = Get-SelfXConnectionTypes -Adapters $netAdapters -GatewayIndexes (Get-SelfXGatewayInterfaceIndexes)
		$lanUp  = $connections.Lan
		$wifiUp = $connections.WiFi
		$wwanUp = $connections.Wwan
		$ssid = Get-SelfXWifiSsid
		$items.Add((New-SelfXInfoItem $catNetwork (& $L 'LAN_Connected') (& $yesNo $lanUp)))
		$items.Add((New-SelfXInfoItem $catNetwork (& $L 'WiFi_Connected') (& $yesNo $wifiUp)))
		$items.Add((New-SelfXInfoItem $catNetwork (& $L 'WWAN_Connected') (& $yesNo $wwanUp)))
		$items.Add((New-SelfXInfoItem $catNetwork (& $L 'WiFi_SSID') $(if ($ssid) { $ssid } else { Get-SelfXInfoText 'No_WiFi' })))
		$items.Add((New-SelfXInfoItem $catNetwork (& $L 'VPN_Connected') (& $yesNo (Test-SelfXVpnConnection))))
	}
	if ($ServerRows) {
		$internetReachable = [bool](Test-SelfXTcpConnection -HostName $InternetTestHost -Port $InternetTestPort)
		$items.Add((New-SelfXInfoItem $catNetwork (& $L 'Internet_Reachable') (& $yesNo $internetReachable)))

		$nics = @(Invoke-SelfXSafe { Get-CimInstance -ClassName Win32_NetworkAdapterConfiguration -Filter 'IPEnabled = True' -ErrorAction Stop })
		$ipv4 = @($nics | ForEach-Object { $_.IPAddress } | Where-Object { $_ -match '^\d{1,3}(\.\d{1,3}){3}$' } | Sort-Object -Unique)
		$ipv6 = @($nics | ForEach-Object { $_.IPAddress } | Where-Object { $_ -match ':' -and $_ -notmatch '^fe80' } | Sort-Object -Unique)
		$gateways = @($nics | ForEach-Object { $_.DefaultIPGateway } | Where-Object { $_ } | Sort-Object -Unique)
		$dns = @($nics | ForEach-Object { $_.DNSServerSearchOrder } | Where-Object { $_ } | Select-Object -Unique)
		$items.Add((New-SelfXInfoItem $catNetwork (& $L 'IPv4') $ipv4))
		if ($ipv6.Count) { $items.Add((New-SelfXInfoItem $catNetwork (& $L 'IPv6') $ipv6)) }
		$items.Add((New-SelfXInfoItem $catNetwork (& $L 'Gateway') $gateways))
		$items.Add((New-SelfXInfoItem $catNetwork (& $L 'DNS') $dns))
		$items.Add((New-SelfXInfoItem $catNetwork (& $L 'MAC') (@($nics | ForEach-Object { $_.MACAddress } | Where-Object { $_ } | Sort-Object -Unique))))
		# VLAN tag of an adapter that is up (V1): only when one is set; a row of the class Server like the addresses above. The adapters
		# are read once (above, or here on a terminal server); an unreadable class gives no row.
		if ($null -eq $netAdapters) { $netAdapters = @(Invoke-SelfXSafe { Get-SelfXNetAdapters }) }
		$vlanIds = @(Get-SelfXVlanIds -Adapters $netAdapters)
		if ($vlanIds.Count) { $items.Add((New-SelfXInfoItem $catNetwork (& $L 'VLAN_ID') ($vlanIds -join ', '))) }
	}
	$proxySettings = Invoke-SelfXSafe { Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction Stop }
	$items.Add((New-SelfXInfoItem $catNetwork (& $L 'Proxy') (ConvertTo-SelfXProxyText $proxySettings)))
	# Optional connection check and latency measurements (only with an enabled Network_Test_Config.xml; rows of the class Server).
	$measureConfig = $null
	if ($ServerRows -and $NetworkTestConfigPath -and (Test-Path -LiteralPath $NetworkTestConfigPath -PathType Leaf)) {
		$measureConfig = Invoke-SelfXSafe { Read-SelfXNetworkTestConfig -Path $NetworkTestConfigPath }
	}
	# Network drives: the letters for everyone. The paths name servers, so they are of the class Server like the addresses, and they are
	# read only when the row or the check needs them.
	$showPaths = $ServerRows -and $DrivePaths
	$checkDrives = [bool]($measureConfig -and $measureConfig.Enabled -and $measureConfig.Drives)
	$drives = @(Invoke-SelfXSafe { Get-SelfXNetworkDrives -Paths:($showPaths -or $checkDrives) } | Where-Object { $_ })
	if ($showPaths) { $items.Add((New-SelfXInfoItem $catNetwork (& $L 'Network_Drives') (Get-SelfXNetworkDrivePathText $drives) -TicketValue (Get-SelfXNetworkDrivePathText $drives -Masked))) }
	else { $items.Add((New-SelfXInfoItem $catNetwork (& $L 'Network_Drives') (Get-SelfXNetworkDriveText @($drives | ForEach-Object { Get-SelfXDriveStateText $_ $_.Letter })))) }
	if ($measureConfig) {
		foreach ($measureItem in @(Invoke-SelfXSafe { Get-SelfXNetworkMeasureItems -Category $catNetwork -Config $measureConfig -Gateways $gateways -InternetTestReachable $internetReachable -Drives $drives })) {
			if ($measureItem) { $items.Add($measureItem) }
		}
	}

	$items.Add((New-SelfXInfoItem $catReport (& $L 'Collected_At') (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')))
	if ($IncludeHealth) {
		try {
			foreach ($health in (ConvertTo-SelfXHealthInfo -Results @(Get-SelfXServiceHealthReport))) { $items.Add($health) }
		} catch {
			$detail = Get-SelfXInfoText 'Health_Unavailable' $_.Exception.Message
			$items.Add((New-SelfXInfoItem (Get-SelfXInfoText 'Category_Health') (Get-SelfXInfoText 'Health_Collection') $detail 'Unknown'))
		}
	}
	return $items
}

# Formats the items as plain text with one [Category] block per group (used for copy, TXT export and the ticket). ForTicket: a row with a
# TicketValue is written with it, so the ticket names no file server of a network drive.
function ConvertTo-SelfXSystemInfoText {
	param([object[]]$Items, [switch]$ForTicket)
	$lines = New-Object System.Collections.Generic.List[string]
	foreach ($group in ($Items | Group-Object Category)) {
		$lines.Add("[$($group.Name)]")
		foreach ($item in $group.Group) {
			$value = $(if ($ForTicket -and "$($item.TicketValue)") { $item.TicketValue } else { $item.Value })
			$lines.Add(('{0,-28}: {1}' -f $item.Property, $value))
		}
		$lines.Add('')
	}
	return ($lines -join [Environment]::NewLine)
}

# Neutralizes CSV/formula injection (OWASP "CSV Injection"): a text cell that starts with = + - @ or a tab, CR or LF can be
# run as a formula when the file is opened in Excel (values such as the Wi-Fi SSID come from outside). Such a value gets a
# leading apostrophe. A program with another list separator can split a value at ; , or a tab, so a formula character after a separator
# (spaces and quotation marks between them count too) gets one as well; spreadsheet programs then show it as plain text. Only the CSV export uses this (HTML is encoded by
# ConvertTo-Html, JSON and TXT are not evaluated). Non-text values and all other text stay unchanged.
function ConvertTo-SelfXCsvSafeValue {
	param($Value)
	if ($Value -isnot [string]) { return $Value }
	$Value = [regex]::Replace($Value, '([;,\t\r\n][\s"]*)([=+\-@])', "`$1'`$2")
	if ($Value.Length -gt 0 -and "=+-@`t`r`n".IndexOf($Value[0]) -ge 0) { return ("'" + $Value) }
	return $Value
}

# Returns copies of the items with every text property made safe for CSV (see ConvertTo-SelfXCsvSafeValue).
# The original items (shown in the window, used for copy and the other formats) are not changed.
function ConvertTo-SelfXCsvSafeItems {
	param([object[]]$Items)
	foreach ($item in $Items) {
		$copy = [ordered]@{}
		foreach ($property in $item.PSObject.Properties) { $copy[$property.Name] = ConvertTo-SelfXCsvSafeValue $property.Value }
		[pscustomobject]$copy
	}
}

# Saves the items to Path. The format follows the file extension: .csv, .json, .html, anything else = text.
function Export-SelfXSystemInfo {
	param(
		[object[]]$Items,
		[string]$Path,
		[string]$Title = 'System information'
	)
	switch ([IO.Path]::GetExtension($Path).ToLowerInvariant()) {
		'.csv'  { ConvertTo-SelfXCsvSafeItems -Items $Items | Export-Csv -LiteralPath $Path -NoTypeInformation -Encoding UTF8 }
		'.json' { $Items | Select-Object -Property * -ExcludeProperty TicketValue | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath $Path -Encoding UTF8 }
		'.html' {
			$Items | ConvertTo-Html -Title "$Title - $env:COMPUTERNAME" -PreContent ("<h2>{0} - {1}</h2>" -f [System.Net.WebUtility]::HtmlEncode($Title), $env:COMPUTERNAME) |
				Set-Content -LiteralPath $Path -Encoding UTF8
		}
		default { ConvertTo-SelfXSystemInfoText -Items $Items | Set-Content -LiteralPath $Path -Encoding UTF8 }
	}
}
