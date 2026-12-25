<#
.SYNOPSIS
    SelfX status icon in the notification area (tray) of the signed-in user.

.DESCRIPTION
    Started at sign-in for every user (HKLM Run entry "SelfXTray", created by Install.ps1 when Show_Tray_Icon
    is True in Tool_Config.xml). The icon shows the device status of the background checks of the local SelfX
    service: a wrench in the accent Pink or Blue (choice of the user in SelfX > Settings, else Ui_Accent of Tool_Config.xml) with a
    ring of the state, different in color and in shape: closed (OK), open at the top (to do soon), with a dot that stands free in a gap
    of the ring (error), dashed (not available yet). The tone of the wrench follows the theme of the taskbar (checked every 10 seconds).
    Company colors and Brand_Icon never change the icon: its
    shapes and colors come only from SelfX_Styles.xaml (code). A terminal server without the device status shows the wrench without a
    ring. The tooltip names the state and the number of problems.
    When a check changes to Error (for example "Disk capacity" when the disk is almost full), a Windows
    notification is shown once; clicking it opens SelfX on the Device status page.

    The icon only reads the status cache of the service (STATUS request) and runs no check by itself, so it
    needs no administrator rights and hardly uses resources. "Check status now" asks the service for a full
    check (HEALTH), the same as the button in SelfX. Shortly after the start it also collects the system
    information of the user in the background (SystemInfo.ps1, read-only) and stores it in the user cache,
    so SelfX shows it immediately.

    Started by SelfX.exe /tray, the icon belongs to the hidden window of SelfX.exe (environment variable SELFX_TRAY_HOST, checked
    by SelfXNative.dll): Windows names it "SelfX Service" in Settings > Personalization > Taskbar and keeps the choice of the user
    for it (fixed GUID). Otherwise the icon belongs to PowerShell as before.
    The user can hide the icon (menu "Hide this icon" or SelfX > Settings). This is stored per user in
    HKCU\Software\SelfX\TrayIcon = 0; SelfX > Settings shows it again. Only one icon runs per user session.
    After an update of SelfX the icon restarts itself with the new version; after an uninstall it closes.
    The update ends an open SelfX window (Install.ps1) and does not open it again. The new icon therefore shows one short notification
    ("SelfX Service was updated. Open it again if you need it.") when its version differs from the one this user saw last
    (HKCU\Software\SelfX\LastSeenVersion). Not on the first start after a new installation, and not when notifications are switched off.
    The texts use the same language as SelfX (choice of the user in SelfX > Settings, otherwise
    Tool_Language or the Windows display language); after a change of the language the icon restarts.
    Nothing is changed on the device, nothing is sent and Windows is never restarted.

.NOTES
    Name    : SelfX_Tray.ps1
    Package : SelfX Service
    Context : User (started at sign-in, HKLM Run entry)
    Version : 3.1.19

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               Code and configuration in two folders (App, Config): Tool_Config.xml, the catalog, the icon and own
                                              language files are resolved by SelfXPaths.ps1
    3.1.0    2026-11-27  fubu2k               Text overrides: Config\Texts\<culture>.xml replaces single texts of the language file (Localization.ps1)
    3.1.0    2026-11-27  fubu2k               Environment_Mode TerminalServer: the menu item to send the device logs only when that action is classified Show
    3.1.0    2026-11-28  fubu2k               TerminalServer_Health: without the device status for this user no status request, no status entries and no
                                              notifications; the icon stays a launcher of SelfX. System information without the rows of the
                                              class Server for normal users and without the kinds of connection
    3.1.0    2026-11-28  fubu2k               The mode comes from Windows (Get-SelfXEnvironmentMode), not from Environment_Mode of Tool_Config.xml
    3.1.0    2026-11-28  fubu2k               DestroyIcon through the built SelfXNative.dll (SelfXNative.ps1, hash check before loading); no Add-Type
                                              with source text any more
    3.1.0    2026-11-29  fubu2k               Product name SelfX Service: default of Tool_Name (fallback when the setting is missing) is SelfX Service
    3.1.0    2026-11-30  fubu2k               The UI thread is Per Monitor v2 aware (Initialize-SelfXDpi before the first menu): sharp menu
    3.1.0    2026-11-30  fubu2k               Wrench in the accent Pink or Blue with a ring of the state in color and shape (SelfX_Styles.xaml, drawn
                                              as vectors for the size of the notification area); Brand_Icon no longer changes the icon; tone of
                                              the wrench after the theme of the taskbar; no ring without the device status; tooltip for "to do
                                              soon"; a change of the accent in SelfX is shown at once. Without SelfX_Styles.xaml: the former icon
                                              with a dot and a warning in the log
    3.1.0    2026-11-30  fubu2k               Review: the error state draws the dot free in a gap of the ring; a change of the theme of the taskbar
                                              draws the icon again within 10 seconds (Update-TrayTaskbarTheme, also without the device status); a
                                              failed drawing is logged once per message
    3.1.1    2026-12-02  fubu2k               B33: after a click the open SelfX window may come to the front (AllowForeground of SelfXNative.dll for
                                              exactly one process of this session: the window of WindowProcessId, else the started process)
    3.1.1    2026-12-02  fubu2k               B33, review: an open window gets the request directly (value ShowPage and its event, no second start
                                              of PowerShell, so the right to come to the front is still valid); WindowProcessId counts only
                                              with the start time of that process (WindowProcessStart), never for the icon itself
    3.1.1    2026-12-02  fubu2k               B30: "Status not available" always names a reason: "no data yet" (information, right after the start),
                                              the type of the exception (never its text) when the status job breaks off, "no result from the status job",
                                              or "unknown error". A change from "no data yet" to a real reason logs a warning once
    3.1.2    2026-12-02  fubu2k               B31: Set-TrayText sets a new tooltip while the icon is hidden and shows it again (Windows keeps the first tooltip as the name
                                              of the icon otherwise, so a screen reader read the old and the new text); the same text is not set again
    3.1.3    2026-12-02  fubu2k               A7 review: B31 without hiding the icon (the keyboard focus moved to the next icon): Show-TrayIcon shows
                                              the icon once with an empty tooltip, Set-TrayText only sets a new text
    3.1.4    2026-12-03  fubu2k               B32: started by SelfX.exe /tray, the icon is added on the hidden window of SelfX.exe with a fixed
                                              GUID (SelfXTrayIcon of SelfXNative.dll): Windows shows it as "SelfX Service" with a setting of its
                                              own that stays after updates. Without the host (or when it is refused or ends) the former
                                              NotifyIcon of PowerShell is used and logged. Restarts after an update or a change of the language
                                              go through SelfX.exe /tray; IsPromoted is set for the entry with the GUID. When IsPromoted was
                                              just set, the icon is added again once (Reset-TrayIcon), so a screen reader reads only the current text
    3.1.5    2026-12-03  fubu2k               B32 review: Enter, Space and a click on the icon of SelfX.exe open the device status (event Select,
                                              once per double click); every handler of that icon logs its errors; Tray_Pin_Icon also finds an entry
                                              stored with a known folder GUID (ConvertTo-TrayEntryPath) and logs once when it found none (Update-TrayPin)
    3.1.6    2026-12-03  fubu2k               B55: after an update the icon shows one notification "SelfX Service was updated" when its version differs from
                                              HKCU LastSeenVersion (Get-TrayToolVersion, Get-TrayUpdateNotice, Invoke-TrayUpdateNotice, tick 25); none on a
                                              new installation or with notifications switched off; the window is not opened
    3.1.6    2026-12-03  fubu2k               B55 review: the version reader keeps the rules of Get-SelfXToolVersion (comment, test)
    3.1.7    2026-12-03  fubu2k               B22: the notice about a changed status shows DetailText (sentence in the language of the user), not the technical detail
    3.1.8    2026-12-03  fubu2k               B57: the right to come to the front goes to a new window process as soon as it is ready (Invoke-SelfXForegroundGrant,
                                              at most 10 tries 100 ms apart, the same process only); the log line names the error code when it was not passed on.
                                              B58: a move of the icon by the user between the overflow and the place next to the clock (IsPromoted of the own
                                              entry, read every 10 ticks) adds the icon again once (Update-TrayPromotedWatch). B59: after the fallback to the icon
                                              of PowerShell Tray_Pin_Icon tries again for 20 ticks from the fallback
    3.1.9    2026-12-03  fubu2k               R1 user switch: the runspaces of the status (Tray_Job_Script) load SelfXLog.ps1, so their requests to the
                                              service write lines of the level Debug into the log of the status icon while the switch is on
    3.1.10   2026-12-03  fubu2k               R3: no notice "updated" when the version is older than LastSeenVersion (new installation of an older package,
                                              or the version of before put back after a failed update); the version is remembered (Reason Older)
    3.1.11   2026-12-04  fubu2k               R8b: the menu item "Send logs" on a terminal server opens the session report of the own account (entry with Environment TerminalServer and Post_Action MailSessionReport)
    3.1.12   2026-12-04  fubu2k               R5b: on a terminal server the icon exits at the start unless TerminalServer_Tray = On (Test-SelfXTrayAllowedInMode)
    3.1.13   2026-12-04  fubu2k               R5b-R: SelfXEnvironment.ps1 is loaded once, before the check of the mode
    3.1.14   2026-12-04  fubu2k               R4: policy of SelfX (HKLM\SOFTWARE\Policies\SelfX, SelfXPolicy.ps1) before Tool_Config.xml, read once at the start;
                                              blocked actions are removed from the catalog in memory; the background job gets SelfXPolicy.ps1 too
    3.1.15   2026-12-04  fubu2k               R4-R2: Show_Status_Page = False acts like no device status (Test-SelfXStatusPageShown, the rule of the
                                              window): neutral icon, no status lines, no status query, no notification about problems; a click opens
                                              the start page (Get-SelfXStatusOpenPage); the notice after an update stays. With Show_Theme_Button = False
                                              only Ui_Accent counts, the accent of the user is not read; rows of switched-off checks are dropped from the
                                              status cache (Get-SelfXHealthSwitchedOff)
    3.1.16   2026-12-06  fubu2k               F10: "Check now" waits for its turn at the service (Get-SelfXStatusData -WaitForTurn: asks again every 5 s while
                                              the answer is BUSY) and says once that it waits (Tray_Waiting_Text: the text of the window without "keep this
                                              window open", the status icon has no window); the cached status takes no turn
    3.1.17   2026-12-07  fubu2k               F5: the system information cache follows SystemInfo_Drive_Paths (network path of the network drives)
    3.1.18   2026-12-08  fubu2k               New GUID of the icon: Windows binds a GUID to the path of SelfX.exe, and the path changed (SelfXService)
    3.1.19   2026-12-25  fubu2k               The icon ends at its start when it runs with administrator rights that the desktop of the user does not have; modules
                                              load only from folders of administrators in an elevated process
#>

# Elevated process: only module folders that administrators can change. PowerShell puts the folder Documents\PowerShell\Modules of the user first,
# and a command that is not loaded yet would be taken from there with administrator rights. No cmdlet before this line. Every new runspace
# adds the folder of the user again, so the background scripts start with the same lines.
$Global:Tray_ModulePath = {
	If([Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.SecurityIdentifier]::new('S-1-5-32-544')))
		{
			[Environment]::SetEnvironmentVariable('PSModulePath', [string]::Join(';', [string[]]@([IO.Path]::Combine($PSHOME, 'Modules'),
				[IO.Path]::Combine([Environment]::GetFolderPath('ProgramFiles'), 'PowerShell\Modules'), [IO.Path]::Combine([Environment]::GetFolderPath('ProgramFiles'), 'WindowsPowerShell\Modules'),
				[IO.Path]::Combine([Environment]::SystemDirectory, 'WindowsPowerShell\v1.0\Modules'))), [EnvironmentVariableTarget]::Process)
		}
}
. $Global:Tray_ModulePath

$Global:Tray_Folder = Split-Path $MyInvocation.MyCommand.Path
$Global:Tray_Script = $MyInvocation.MyCommand.Path
$Global:Tray_UserKey = 'HKCU:\Software\SelfX'
# The icon runs for the whole session: it must not use the install folder as working directory, otherwise
# Windows refuses to replace or delete the folder during an update or uninstallation (all paths are absolute).
Set-Location -LiteralPath $env:SystemRoot
[Environment]::CurrentDirectory = $env:SystemRoot
# Paths of the configuration (folder Config next to App) and of the images
. (Join-Path $Global:Tray_Folder 'SelfXPaths.ps1')
# R4: policies of SelfX (HKLM\SOFTWARE\Policies\SelfX); nothing runs when the file is loaded
. (Join-Path $Global:Tray_Folder 'SelfXPolicy.ps1')
$Global:Tray_Config_File = Get-SelfXConfigPath -Name 'Tool_Config.xml' -CodeRoot $Global:Tray_Folder

Function Get-TrayUserSetting
	{
		param([string]$Name, $Default = $null)
		Try { $Value = (Get-ItemProperty -LiteralPath $Global:Tray_UserKey -Name $Name -ErrorAction Stop).$Name; If($null -ne $Value) { return $Value } } Catch {}
		return $Default
	}

Function Set-TrayUserSetting
	{
		param([string]$Name, $Value)
		Try
			{
				If(-not (Test-Path -LiteralPath $Global:Tray_UserKey)) { New-Item -Path $Global:Tray_UserKey -Force | Out-Null }
				Set-ItemProperty -LiteralPath $Global:Tray_UserKey -Name $Name -Value $Value
			}
		Catch {}
	}

# Settings of the administrator (Tool_Config.xml) and the user (HKCU)
$Config = New-Object System.Xml.XmlDocument
$Config.XmlResolver = $null
$XmlSettings = New-Object System.Xml.XmlReaderSettings
$XmlSettings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
$XmlSettings.XmlResolver = $null
$XmlReader = [System.Xml.XmlReader]::Create($Global:Tray_Config_File, $XmlSettings)
Try { $Config.Load($XmlReader) } Finally { $XmlReader.Dispose() }
# R4: the policy of SelfX comes before Tool_Config.xml (written into the loaded document in memory only). Read once at the start of the icon.
$Global:Tray_Policy = Get-SelfXPolicy
$null = Add-SelfXPolicyToConfig -Document $Config -File 'Tool_Config.xml' -Policy $Global:Tray_Policy
$GUI_Config = $Config.GUI_Config
Function Get-TrayConfig($Name, $Default)
	{
		$Value = $GUI_Config.$Name
		If([string]::IsNullOrWhiteSpace($Value)) { return $Default }
		return "$Value".Trim()
	}
If((Get-TrayConfig 'Show_Tray_Icon' 'True') -ne 'True') { exit }
# R5b (T2): on a terminal server the icon runs only with TerminalServer_Tray = On (the Run entry is not set otherwise; this also stops a start by hand).
# SelfXEnvironment.ps1 is loaded here once; the rest of the script uses it too.
. (Join-Path $Global:Tray_Folder 'SelfXEnvironment.ps1')
If(-not (Test-SelfXTrayAllowedInMode (Get-SelfXEnvironmentMode).Mode (Get-TrayConfig 'TerminalServer_Tray' ''))) { exit }
If([int](Get-TrayUserSetting 'TrayIcon' 1) -eq 0) { exit }

# Only one icon per user session
$Global:Tray_Mutex = New-Object System.Threading.Mutex($false, 'Local\SelfX.Tray')
$Owned = $false
Try { $Owned = $Global:Tray_Mutex.WaitOne(0) } Catch [System.Threading.AbandonedMutexException] { $Owned = $true }
If(-not $Owned) { exit }
# SelfX > Settings signals this event after the user switched the icon off.
$Global:Tray_Command = New-Object System.Threading.EventWaitHandle($false, [System.Threading.EventResetMode]::AutoReset, 'Local\SelfX.Tray.Command')

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
# WPF draws the vector shapes of the icon (SelfX_Styles.xaml through Branding.ps1); no window of WPF is shown.
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
# Native calls (DestroyIcon, check of the pipe server) from SelfXNative.dll, checked against SelfX.Code.json before it is loaded; the
# background runspaces use the same library. Nothing is compiled on the device.
. (Join-Path $Global:Tray_Folder 'SelfXNative.ps1')
$Global:Tray_Native = Initialize-SelfXNative -InstallFolder $Global:Tray_Folder
# Per Monitor v2 for this UI thread before the first menu or icon: the menu is drawn sharp at the scaling of the monitor.
$Global:Tray_Dpi = Initialize-SelfXDpi

. (Join-Path $Global:Tray_Folder 'SelfXServiceClient.ps1')
# The icon opens windows with its own rights and stays for the whole session, so it never runs with rights that the desktop does not have
# (started from an elevated window, also of another account). Not checkable = the icon ends.
If(Test-SelfXElevatedOverDesktop) { exit }
. (Join-Path $Global:Tray_Folder 'Localization.ps1')
. (Join-Path $Global:Tray_Folder 'SelfXNetwork.ps1')
. (Join-Path $Global:Tray_Folder 'SystemInfo.ps1')
# Accents and the shapes of the icon (SelfX_Styles.xaml next to Branding.ps1, never a path from the configuration)
. (Join-Path $Global:Tray_Folder 'Branding.ps1')
# Logging of the user (SelfXLog.ps1; the place depends on the mode, Get-SelfXUserLogOrder)
. (Join-Path $Global:Tray_Folder 'SelfXLog.ps1')
Initialize-SelfXLog -Component 'SelfX_Tray'
If(-not $Global:Tray_Native) { Write-SelfXLog 'SelfXNative.dll was not loaded (missing, changed or blocked): icon handles are kept until the end, and actions through the service cannot be sent.' Warning }
# B32: SelfX.exe /tray passes the handle of its hidden window. The icon is added on that window, so Windows names it after SelfX.exe
# ("SelfX Service") and keeps one setting for it. The GUID never changes: Windows keeps the choice of the user ("show the icon") as
# long as path and GUID stay the same (NOTIFYICONDATA, guidItem). The value is only a number; SelfXNative.dll checks that the window
# belongs to SelfX.exe next to this script in the same session and that it accepts this process. It is removed from the environment
# so that the SelfX window and other processes started by the icon do not get it.
$Global:Tray_Icon_Guid = '7b7b30be-56b0-40e1-a37d-449e68944dc9'
Function Get-TrayHostHandle
	{
		param([string]$Value)
		$Handle = [long]0
		If(($Value -match '^[1-9][0-9]{0,18}$') -and [long]::TryParse($Value, [ref]$Handle)) { return $Handle }
		return [long]0
	}
$Global:Tray_Host_Handle = Get-TrayHostHandle "$env:SELFX_TRAY_HOST"
If("$env:SELFX_TRAY_HOST" -and ($Global:Tray_Host_Handle -eq 0)) { Write-SelfXLog 'SELFX_TRAY_HOST is not a window handle: the icon belongs to PowerShell.' Warning }
$env:SELFX_TRAY_HOST = $null
Write-SelfXLog "DPI awareness of the status icon thread: $($Global:Tray_Dpi.Before) -> $($Global:Tray_Dpi.After) ($($Global:Tray_Dpi.Result))." $(If($Global:Tray_Dpi.Result -eq 'PerMonitorV2') { 'Info' } Else { 'Warning' })
# Same language as SelfX: choice of the user (SelfX > Settings) or Tool_Language / Windows display language.
Function Get-TrayLanguageSetting
	{
		return (Resolve-SelfXLanguageSetting -ConfigLanguage (Get-TrayConfig 'Tool_Language' 'Auto') -UserLanguage ([string](Get-TrayUserSetting 'Language' '')) `
			-AllowUserChoice ((Get-TrayConfig 'Show_Language_Setting' 'True') -eq 'True') -LanguageFolder (Get-SelfXLanguageFolders -CodeRoot $Global:Tray_Folder))
	}
$Global:Tray_Language_Setting = Get-TrayLanguageSetting
$Language = Initialize-SelfXLanguage -LanguageFolder (Get-SelfXLanguageFolders -CodeRoot $Global:Tray_Folder) -Language $Global:Tray_Language_Setting -TextOverrideFolder (Get-SelfXTextOverrideFolder -CodeRoot $Global:Tray_Folder)
$Global:Tray_Texts = Get-SelfXSystemInfoTexts
# The logger comes first: the lines of the level Debug of the requests go into the log of the status icon (R1 user switch).
$Global:Tray_Job_Script = (Get-Content -LiteralPath (Join-Path $Global:Tray_Folder 'SelfXPolicy.ps1') -Raw) + "`r`n" + (Get-Content -LiteralPath (Join-Path $Global:Tray_Folder 'SelfXLog.ps1') -Raw) + "`r`n" + (Get-Content -LiteralPath (Join-Path $Global:Tray_Folder 'SelfXServiceClient.ps1') -Raw) + "`r`n" + (Get-Content -LiteralPath (Join-Path $Global:Tray_Folder 'SelfXNetwork.ps1') -Raw) + "`r`n" + (Get-Content -LiteralPath (Join-Path $Global:Tray_Folder 'SystemInfo.ps1') -Raw)
$Global:Tray_Job_Script = $Global:Tray_ModulePath.ToString() + "`r`n" + $Global:Tray_Job_Script
$Global:Tray_Tool_Name = Get-TrayConfig 'Tool_Name' 'SelfX Service'
$Global:Tray_Notify = (Get-TrayConfig 'Tray_Notifications' 'True') -eq 'True'
# Mode TerminalServer (from Windows): device status only as TerminalServer_Health allows (the service checks it again); normal users see
# no rows of the class Server (SelfXEnvironment.ps1, the same rule as SelfX).
$Tray_Environment = (Get-SelfXEnvironmentMode).Mode
$Global:Tray_View = Get-SelfXViewScope -Mode $Tray_Environment -HealthAccess (ConvertTo-SelfXHealthAccess $Tray_Environment (Get-TrayConfig 'TerminalServer_Health' '')) -IsAdmin (Test-SelfXElevatedAdministrator)
# R4-R2: the same rule as the window (SelfXEnvironment.ps1). Without the page Device status (Show_Status_Page = False, also by policy) the
# icon shows no device status: neutral icon, only the name as text, no status lines in the menu, no status query and so no notification
# about problems; a click opens the start page. The notice after an update stays.
$Global:Tray_StatusShown = Test-SelfXStatusPageShown -View $Global:Tray_View -ShowStatusPage (Get-TrayConfig 'Show_Status_Page' 'True')
$Global:Tray_OpenPage = Get-SelfXStatusOpenPage -StatusShown $Global:Tray_StatusShown
# R4-R2: checks switched off by the policy or Health_Config.xml are dropped from the status cache (the rule of the window): an older cache
# does not color the icon or count them.
$Global:Tray_HealthSwitchedOff = @(Get-SelfXHealthSwitchedOff -Path (Get-SelfXConfigPath -Name 'Health_Config.xml' -CodeRoot $Global:Tray_Folder) -Policy $Global:Tray_Policy)
# Windows notifications about new problems: allowed by the administrator (Tray_Notifications) and switched on by
# the user (HKCU TrayNotifications, SelfX > Settings or the menu of the icon). Read at every use, so a change in
# SelfX applies at once.
Function Test-TrayNotificationsOn
	{
		return ($Global:Tray_Notify -and ([int](Get-TrayUserSetting 'TrayNotifications' 1) -ne 0))
	}

# B55: the version of the code (ToolVersion of SelfX.Code.json next to this script) as plain text, or '' when it cannot be read. It is
# used to compare and to show in the log only; a missing or unreadable list never stops the icon.
# Same rules as Get-SelfXToolVersion in Self_X.ps1 (pattern, limit of 1 MB; this one returns '' where the window returns $null): keep both alike.
# Test-TrayUpdateNotice.ps1 compares them.
Function Get-TrayToolVersion
	{
		param([string]$Folder)
		Try
			{
				$ListPath = Join-Path $Folder 'SelfX.Code.json'
				$Item = Get-Item -LiteralPath $ListPath -Force -ErrorAction Stop
				If($Item.PSIsContainer -or $Item.Length -gt 1048576) { return '' }
				$Version = "$((Get-Content -LiteralPath $ListPath -Raw | ConvertFrom-Json).ToolVersion)".Trim()
				If($Version -match '^[0-9A-Za-z.\-]{1,30}\z') { return $Version }
			}
		Catch [System.Management.Automation.ItemNotFoundException] { return '' }
		Catch { Write-SelfXLog "The version was not read from SelfX.Code.json ($($_.Exception.GetType().Name))." Warning }
		return ''
	}

# B55: does the notice after an update apply? Pure function (no registry, no notification).
#   Show  : the user last saw another, not newer version than the one that runs now: tell him once (R3: an older version is no update).
#   Store : remember the current version (also on the first start, when nothing was stored: a new installation gets no notice).
# A current version that is not a plain version text (unreadable, "?", other characters) changes nothing, so the stored one stays. A stored
# value that is no plain version text counts as nothing stored (HKCU is the user's own, the value only decides about one notification).
Function Get-TrayUpdateNotice
	{
		param([string]$LastSeen, [string]$Current)
		$Pattern = '^[0-9A-Za-z.\-]{1,30}\z'
		$Now = "$Current".Trim()
		$Before = "$LastSeen".Trim()
		If($Now -notmatch $Pattern) { return [pscustomobject]@{ Show = $false; Store = $false; Reason = 'Unknown' } }
		If($Before -notmatch $Pattern) { return [pscustomobject]@{ Show = $false; Store = $true; Reason = 'First' } }
		If($Before -ceq $Now) { return [pscustomobject]@{ Show = $false; Store = $false; Reason = 'Same' } }
		# R3: an older version than the one the user saw last (a new installation of an older package, or Install.ps1 put the version of
		# before back after a failed update) is no update: no notice, the version is remembered. Only plain version numbers are compared.
		$NowNumber = $null
		$BeforeNumber = $null
		If([version]::TryParse($Now, [ref]$NowNumber) -and [version]::TryParse($Before, [ref]$BeforeNumber) -and ($NowNumber -lt $BeforeNumber)) { return [pscustomobject]@{ Show = $false; Store = $true; Reason = 'Older' } }
		return [pscustomobject]@{ Show = $true; Store = $true; Reason = 'Update' }
	}

# B55: after an update Install.ps1 ends the open SelfX window and starts only this icon again. The new icon compares its version with the
# one the user saw last (HKCU LastSeenVersion) and shows one short notification when they differ; it never opens the window. Nothing is
# shown on the first start (new installation) and while the user or the administrator has notifications switched off; the version is
# remembered in every case, so a switched off notice does not appear later. The version is remembered before the notification, so a
# restart of the icon cannot show it twice. Returns Shown, Silent, First, Unchanged or Unknown.
Function Invoke-TrayUpdateNotice
	{
		$Current = Get-TrayToolVersion $Global:Tray_Folder
		$Before = [string](Get-TrayUserSetting 'LastSeenVersion' '')
		$Decision = Get-TrayUpdateNotice -LastSeen $Before -Current $Current
		If($Decision.Store) { Set-TrayUserSetting 'LastSeenVersion' $Current }
		switch($Decision.Reason)
			{
				'Unknown' { Write-SelfXLog 'No notice after an update: the version of SelfX could not be read.'; return 'Unknown' }
				'Same' { return 'Unchanged' }
				'First' { Write-SelfXLog "First start of the status icon for this user: version $Current remembered, no notice."; return 'First' }
				'Older' { Write-SelfXLog "An older version of SelfX was installed ($($Before.Trim()) -> $Current): version remembered, no notice."; return 'Older' }
			}
		If(-not (Test-TrayNotificationsOn))
			{
				Write-SelfXLog "SelfX was updated ($($Before.Trim()) -> $Current): no notice (notifications are switched off)."
				return 'Silent'
			}
		Show-TrayBalloon 10000 $Global:Tray_Tool_Name (Get-SelfXString 'Tray_Updated_Text')
		Write-SelfXLog "SelfX was updated ($($Before.Trim()) -> $Current): notice shown."
		return 'Shown'
	}
# The value ExecutablePath of an entry in HKCU\Control Panel\NotifyIconSettings as a plain path. Windows may store it with the GUID of a
# known folder in front (measured: "{6D809377-6AF0-444B-8957-A3773F02200E}\PowerShell\7\pwsh.exe"). Only these known folders are turned
# into their path (KNOWNFOLDERID, Microsoft Learn); the folder comes from .NET, never from an environment variable. Any other value, an
# unknown GUID or broken braces, is returned unchanged. Pure: reads nothing else.
Function ConvertTo-TrayEntryPath
	{
		param([string]$Value)
		If(-not $Value) { return $Value }
		$Found = [regex]::Match($Value, '^\{([0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12})\}\\(.+)$')
		If(-not $Found.Success) { return $Value }
		$Id = $Found.Groups[1].Value.ToUpperInvariant()
		$Rest = $Found.Groups[2].Value
		$Folder = ''
		# FOLDERID_ProgramFilesX64 exists only for a 64-bit process; the status icon runs in 64-bit PowerShell.
		If(($Id -eq '6D809377-6AF0-444B-8957-A3773F02200E') -and [Environment]::Is64BitProcess) { $Folder = [Environment]::GetFolderPath('ProgramFiles') }
		ElseIf($Id -eq '905E63B6-C1BF-494E-B29C-65B732D3D21A') { $Folder = [Environment]::GetFolderPath('ProgramFiles') }
		ElseIf($Id -eq '7C5A40EF-A0FB-4BFC-874A-C0F2E0B9FA8E') { $Folder = [Environment]::GetFolderPath('ProgramFilesX86') }
		ElseIf($Id -eq 'F38BF404-1D43-42F2-9305-67DE0B28FC23') { $Folder = [Environment]::GetFolderPath('Windows') }
		ElseIf($Id -eq '1AC14E77-02E7-4E5D-B744-2EB1AE5198B7') { $Folder = [Environment]::GetFolderPath('System') }
		If(-not $Folder) { return $Value }
		return (Join-Path $Folder $Rest)
	}

# Windows 11 hides new notification area icons in the overflow flyout. Windows keeps one entry per icon under
# HKCU\Control Panel\NotifyIconSettings\<id> (value ExecutablePath); IsPromoted = 1 shows the icon next to the clock.
# The key is not documented by Microsoft, so a failure only means the icon stays in the overflow. With the icon on the window
# of SelfX.exe (B32) the entry is found by its GUID (value IconGuid, "{...}"); otherwise all entries of the program file of the
# process are set (a value with a known folder GUID in front is turned into its path first, ConvertTo-TrayEntryPath). Returns the number
# of matching entries (0 = Windows has not created the entry yet).
Function Set-TrayIconPromoted
	{
		param([string]$ExecutablePath, [string]$IconGuid, [string]$SettingsKey = 'HKCU:\Control Panel\NotifyIconSettings')
		$Found = 0
		# Entries that this call set to 1 (they were not shown next to the clock before); read by the timer (Reset-TrayIcon).
		$Global:Tray_Promoted_Changed = 0
		$Guid = [guid]::Empty
		If($IconGuid -and -not [guid]::TryParse($IconGuid, [ref]$Guid)) { return 0 }
		If((-not $ExecutablePath -and ($Guid -eq [guid]::Empty)) -or -not (Test-Path -LiteralPath $SettingsKey)) { return 0 }
		ForEach($Entry in @(Get-ChildItem -LiteralPath $SettingsKey -ErrorAction SilentlyContinue))
			{
				Try
					{
						$Path = [string]$Entry.GetValue('ExecutablePath')
						$EntryGuid = [guid]::Empty
						$ByGuid = ($Guid -ne [guid]::Empty) -and [guid]::TryParse([string]$Entry.GetValue('IconGuid'), [ref]$EntryGuid) -and ($EntryGuid -eq $Guid)
						$ByPath = $ExecutablePath -and $Path -and ((ConvertTo-TrayEntryPath $Path) -ieq $ExecutablePath)
						If($ByGuid -or $ByPath)
							{
								$Found++
								If([int]$Entry.GetValue('IsPromoted', 0) -ne 1) { Set-ItemProperty -LiteralPath $Entry.PSPath -Name 'IsPromoted' -Value 1 -Type DWord; $Global:Tray_Promoted_Changed++ }
							}
					}
				Catch { Write-SelfXLog "Status icon: IsPromoted not set for '$($Entry.PSChildName)': $($_.Exception.Message)" Warning }
			}
		return $Found
	}
# Tray_Pin_Icon of Tool_Config.xml (administrator) and HKCU\Software\SelfX\TrayPin = 0 (user) can switch this off.
$Global:Tray_Pin = ((Get-TrayConfig 'Tray_Pin_Icon' 'True') -eq 'True') -and ([int](Get-TrayUserSetting 'TrayPin' 1) -ne 0)
$Global:Tray_Pinned = $false
# Tick from which Tray_Pin_Icon tries (0 = start of the icon; the tick of a fallback to the icon of PowerShell, B59) and the last state of
# IsPromoted of the own entry (-1 = not read yet, B58).
$Global:Tray_Pin_Start = 0
$Global:Tray_Promoted_Last = -1
$Global:Tray_Process_Path = ''
Try { $Global:Tray_Process_Path = (Get-Process -Id $PID).Path } Catch {}
$Global:Tray_Poll_Seconds = 60
$Poll = 0
If([int]::TryParse((Get-TrayConfig 'Tray_Poll_Seconds' '60'), [ref]$Poll) -and $Poll -ge 15 -and $Poll -le 3600) { $Global:Tray_Poll_Seconds = $Poll }
$Global:Tray_Config_Time = (Get-Item -LiteralPath $Global:Tray_Config_File).LastWriteTimeUtc

#******************************************************************************
# Icon: wrench in the accent with a ring of the state (SelfX_Styles.xaml)
#******************************************************************************
# Accent of the icon: the choice of the user (HKCU Accent, SelfX > Settings), else Ui_Accent, else Pink. Company colors (Brand_*,
# Tool_Color) color only the window. Read at every drawing, so a change in SelfX shows at the next drawing. With the design choice off
# (Show_Theme_Button = False, also by policy; read once at the start) only Ui_Accent counts and the choice of the user is not read.
$Global:Tray_Show_Theme = (Get-TrayConfig 'Show_Theme_Button' 'True') -eq 'True'
$Global:Tray_Config_Accent = Get-TrayConfig 'Ui_Accent' ''
$Tray_Accent_Start = Resolve-SelfXAccentChoice -UserValue $(If($Global:Tray_Show_Theme) { Get-TrayUserSetting 'Accent' '' } Else { '' }) -ConfigValue $Global:Tray_Config_Accent -AllowUserChoice $Global:Tray_Show_Theme
If($Tray_Accent_Start.ConfigState -eq 'Invalid') { Write-SelfXLog 'Ui_Accent in Tool_Config.xml is neither Pink nor Blue: Pink is used.' Warning }
ElseIf($Tray_Accent_Start.ConfigState -eq 'Missing') { Write-SelfXLog 'Ui_Accent is not set in Tool_Config.xml: Pink is used.' }
Write-SelfXLog "Accent of the status icon: $($Tray_Accent_Start.Name) ($($Tray_Accent_Start.Source))."
If($null -eq (Get-SelfXStyleResources)) { Write-SelfXLog $Script:SelfXStylesWarning Warning }

Function Get-TrayAccentName
	{
		return (Resolve-SelfXAccentChoice -UserValue $(If($Global:Tray_Show_Theme) { Get-TrayUserSetting 'Accent' '' } Else { '' }) -ConfigValue $Global:Tray_Config_Accent -AllowUserChoice $Global:Tray_Show_Theme).Name
	}

# Former icon, only when SelfX_Styles.xaml is not usable: the default icon of the code folder (never Brand_Icon of the configuration).
$Global:Tray_Base_Icon = $null
foreach($Candidate in @('icon_systray.ico', 'Repair.ico'))
	{
		$Path = Join-Path $Global:Tray_Folder $Candidate
		If(Test-Path -LiteralPath $Path -PathType Leaf)
			{
				Try { $Global:Tray_Base_Icon = New-Object System.Drawing.Icon($Path, 32, 32); $Global:Tray_Base_Path = $Path; break } Catch {}
			}
	}
$Global:Tray_Base_Cache = @{}
$Global:Tray_Icon_Handle = [IntPtr]::Zero
$Global:Tray_State = ''
# Theme of the taskbar of the last drawing, and the drawing errors already logged (each message once).
$Global:Tray_Taskbar = ''
$Global:Tray_Draw_Warnings = New-Object System.Collections.Generic.HashSet[string]

Function New-TrayIcon
	{
		param([ValidateSet('OK', 'Warning', 'Error', 'Unknown', 'None')][string]$State)
		$Global:Tray_State = $State
		# Size of the notification area icon of this display (16 px at 100 %, 20/24/32 px at higher scaling).
		$Size = 32
		Try { $Size = [Math]::Min(64, [Math]::Max(16, [int][System.Windows.Forms.SystemInformation]::SmallIconSize.Width)) } Catch {}
		$Bitmap = $null
		$Global:Tray_Taskbar = Get-SelfXTaskbarTheme
		$Spec = Get-SelfXTrayIconSpec -AccentName (Get-TrayAccentName) -State $State -Taskbar $Global:Tray_Taskbar
		If($Spec)
			{
				Try { $Bitmap = New-SelfXTrayIconImage -Spec $Spec -Size $Size }
				Catch
					{
						$Message = "Status icon not drawn from SelfX_Styles.xaml: $($_.Exception.Message)"
						# Logged once per message: the icon is drawn again at every status request.
						If($Global:Tray_Draw_Warnings.Add($Message)) { Write-SelfXLog $Message Warning }
						$Bitmap = $null
					}
			}
		If(-not $Bitmap)
			{
				# Former icon with a colored dot (gray = not available yet; no dot without the device status).
				$Base = $Global:Tray_Base_Icon
				If($Global:Tray_Base_Icon -and $Global:Tray_Base_Path)
					{
						If(-not $Global:Tray_Base_Cache.ContainsKey($Size))
							{
								Try { $Global:Tray_Base_Cache[$Size] = New-Object System.Drawing.Icon($Global:Tray_Base_Path, $Size, $Size) } Catch { $Global:Tray_Base_Cache[$Size] = $null }
							}
						If($Global:Tray_Base_Cache[$Size]) { $Base = $Global:Tray_Base_Cache[$Size] }
					}
				$K = $Size / 32.0
				$Bitmap = New-Object System.Drawing.Bitmap($Size, $Size)
				$Graphics = [System.Drawing.Graphics]::FromImage($Bitmap)
				$Graphics.SmoothingMode = 'AntiAlias'
				If($Base) { $Graphics.DrawIcon($Base, (New-Object System.Drawing.Rectangle(0, 0, $Size, $Size))) }
				If($State -ne 'None')
					{
						$Colors = @{ OK = @(19, 161, 14); Warning = @(247, 181, 0); Error = @(209, 52, 56); Unknown = @(138, 138, 138) }[$State]
						$Graphics.FillEllipse([System.Drawing.Brushes]::White, [single](16 * $K), [single](16 * $K), [single](16 * $K), [single](16 * $K))
						$Graphics.FillEllipse((New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb($Colors[0], $Colors[1], $Colors[2]))), [single](18 * $K), [single](18 * $K), [single](12 * $K), [single](12 * $K))
					}
				$Graphics.Dispose()
			}
		$Handle = $Bitmap.GetHicon()
		$Bitmap.Dispose()
		$Icon = [System.Drawing.Icon]::FromHandle($Handle)
		# The previous icon handle is released, so a long running session does not leak handles.
		# Without SelfXNative.dll the handles stay until the status icon ends (the process releases them then).
		If(($Global:Tray_Icon_Handle -ne [IntPtr]::Zero) -and $Global:Tray_Native) { [void][SelfX.SelfXNative]::DestroyIcon($Global:Tray_Icon_Handle) }
		$Global:Tray_Icon_Handle = $Handle
		return $Icon
	}

# The theme of the taskbar changed since the last drawing (Settings > Personalization > Colors): draw the icon again in the same state,
# also without the device status (state None), where no status request would draw it.
Function Update-TrayTaskbarTheme
	{
		If(-not $Global:Tray_State) { return }
		$Theme = Get-SelfXTaskbarTheme
		If($Theme -eq $Global:Tray_Taskbar) { return }
		Write-SelfXLog "Theme of the taskbar changed to $($Theme): status icon drawn again."
		Set-TrayIconImage (New-TrayIcon $Global:Tray_State)
	}

# Tooltip text of a NotifyIcon is limited to 63 characters.
# B31, measured on Windows 11 26H2 (build 26300): the name of a status icon for screen readers is the tooltip the icon was shown with,
# followed by the current tooltip ("old text new text"). With an empty tooltip at that moment the name is only the current text. So the
# icon is shown once with an empty tooltip (Show-TrayIcon) and a new text is only set. Hiding and showing the icon for each text gave the
# right name too, but moved the keyboard focus from the icon to the next one. The same text again changes nothing.
Function Set-TrayText
	{
		param([string]$Text)
		If($Text.Length -gt 63) { $Text = $Text.Substring(0, 60) + '...' }
		If($Global:Tray_Text -ceq $Text) { return }
		$Global:Tray_Text = $Text
		If($Global:Tray_Shell) { [void]$Global:Tray_Shell.SetText($Text) }
		ElseIf($Global:Tray) { $Global:Tray.Text = $Text }
	}

# The icon of the current state (New-TrayIcon) on the icon that is in use.
Function Set-TrayIconImage
	{
		param([System.Drawing.Icon]$Icon)
		$Global:Tray_Icon_Image = $Icon
		If($Global:Tray_Shell) { [void]$Global:Tray_Shell.SetIcon($Icon.Handle) }
		ElseIf($Global:Tray) { $Global:Tray.Icon = $Icon }
	}

# B32: the icon on the window of SelfX.exe (SelfXTrayIcon), or $null when there is no host or it is refused (logged once).
Function New-TrayShellIcon
	{
		If($Global:Tray_Host_Handle -le 0) { Write-SelfXLog 'Status icon without SelfX.exe as host (not started by SelfX.exe /tray): Windows names it after PowerShell.'; return $null }
		If(-not $Global:Tray_Native) { Write-SelfXLog 'Status icon without SelfX.exe as host: SelfXNative.dll is not loaded.' Warning; return $null }
		$Shell = $null
		Try { $Shell = [SelfX.SelfXTrayIcon]::Create($Global:Tray_Host_Handle, (Join-Path $Global:Tray_Folder 'SelfX.exe'), $Global:Tray_Icon_Guid) }
		Catch { Write-SelfXLog "Status icon without SelfX.exe as host ($($_.Exception.GetType().Name))." Warning; return $null }
		If(-not $Shell) { Write-SelfXLog 'Status icon without SelfX.exe as host: the window was refused (not SelfX.exe of this folder, another session, or no answer).' Warning; return $null }
		# The handlers run inside the window procedure of SelfXTrayIcon, which drops an exception without a trace: each one logs its own
		# error (only the type, never the text, which can hold paths). Select: Enter or Space on the icon, a click or a double click.
		$Shell.Add_Select({ Try { Open-SelfX $Global:Tray_OpenPage } Catch { Write-SelfXLog "Status icon: SelfX not opened after a click or key ($($_.Exception.GetType().Name))." Warning } })
		$Shell.Add_BalloonClick({ Try { Open-SelfX $Global:Tray_OpenPage } Catch { Write-SelfXLog "Status icon: SelfX not opened after a click on the notification ($($_.Exception.GetType().Name))." Warning } })
		$Shell.Add_ContextMenu({ Try { Show-TrayMenu } Catch { Write-SelfXLog "Status icon: menu not shown ($($_.Exception.GetType().Name))." Warning } })
		$Shell.Add_Restored({ Try { Write-SelfXLog 'Status icon added again after a restart of the taskbar.' } Catch { Write-SelfXLog "Status icon: restart of the taskbar not logged ($($_.Exception.GetType().Name))." Warning } })
		return $Shell
	}

# Shortcut menu of the icon on the window of SelfX.exe: the hidden window of the icon becomes the foreground window first, so the menu
# closes on a click elsewhere; the menu opens above and left of the anchor, like the menus of Windows.
Function Show-TrayMenu
	{
		If(-not $Global:Tray_Shell) { return }
		[void]$Global:Tray_Shell.PrepareMenu()
		$Global:Tray_Menu.Show((New-Object System.Drawing.Point($Global:Tray_Shell.MenuX, $Global:Tray_Shell.MenuY)), [System.Windows.Forms.ToolStripDropDownDirection]::AboveLeft)
	}

# The former icon of PowerShell (Windows Forms), when there is no host.
Function New-TrayNotifyIcon
	{
		$Icon = New-Object System.Windows.Forms.NotifyIcon
		If($Global:Tray_Icon_Image) { $Icon.Icon = $Global:Tray_Icon_Image }
		$Icon.ContextMenuStrip = $Global:Tray_Menu
		$Icon.Add_MouseDoubleClick({ Open-SelfX $Global:Tray_OpenPage })
		$Icon.Add_BalloonTipClicked({ Open-SelfX $Global:Tray_OpenPage })
		return $Icon
	}

# Shows the status icon with an empty tooltip and then sets its text (B31, see Set-TrayText). The icon on the window of SelfX.exe does
# the same inside SelfXTrayIcon.Show. When Windows refuses it, the former icon of PowerShell is used.
Function Show-TrayIcon
	{
		If($Global:Tray_Shell)
			{
				If($Global:Tray_Shell.Show($Global:Tray_Icon_Image.Handle, $Global:Tray_Text))
					{
						Write-SelfXLog "Status icon on the window of SelfX.exe (identity $($Global:Tray_Shell.Identity))."
						return
					}
				Write-SelfXLog 'Windows refused the status icon on the window of SelfX.exe: the icon belongs to PowerShell.' Warning
				$Global:Tray_Shell.Dispose()
				$Global:Tray_Shell = $null
			}
		If(-not $Global:Tray) { $Global:Tray = New-TrayNotifyIcon }
		$Global:Tray.Text = ''
		$Global:Tray.Visible = $true
		$Global:Tray.Text = $Global:Tray_Text
	}

# A notification of the icon (Windows 11 shows it as a banner).
Function Show-TrayBalloon
	{
		param([int]$Timeout, [string]$Title, [string]$Text, [switch]$Warning)
		If($Global:Tray_Shell) { [void]$Global:Tray_Shell.ShowBalloon($Title, $Text, [bool]$Warning); return }
		If($Global:Tray) { $Global:Tray.ShowBalloonTip($Timeout, $Title, $Text, $(If($Warning) { [System.Windows.Forms.ToolTipIcon]::Warning } Else { [System.Windows.Forms.ToolTipIcon]::Info })) }
	}

# Removes the icon (end of the status icon).
Function Close-TrayIcon
	{
		If($Global:Tray_Shell) { $Global:Tray_Shell.Dispose(); $Global:Tray_Shell = $null }
		If($Global:Tray) { $Global:Tray.Visible = $false; $Global:Tray.Dispose(); $Global:Tray = $null }
	}

# The window of SelfX.exe ended while the status icon runs (SelfX.exe was ended from outside): the icon is shown again as the icon
# of PowerShell, so it does not disappear. B59: the icon of PowerShell is a new entry of the notification area, so Tray_Pin_Icon gets a
# new window of tries from this tick (as at the start, with the adding again of Reset-TrayIcon), and the watch of IsPromoted (B58)
# starts again for that entry.
Function Test-TrayHost
	{
		If(-not $Global:Tray_Shell -or $Global:Tray_Shell.HostAlive) { return }
		Write-SelfXLog 'The window of SelfX.exe ended: the status icon belongs to PowerShell from now on.' Warning
		$Global:Tray_Shell.Dispose()
		$Global:Tray_Shell = $null
		Show-TrayIcon
		$Global:Tray_Pinned = $false
		$Global:Tray_Pin_Start = $Global:Tray_Ticks
		$Global:Tray_Promoted_Last = -1
	}

# One try of Tray_Pin_Icon per tick of the timer: Windows creates the entry of the icon shortly after it appears, so it is tried on the
# ticks 2 to 20 after the start of the icon (Tray_Pin_Start: 0, or the tick of the fallback to the icon of PowerShell, B59). Without a
# matching entry after the last try one information line is written (the icon may then stay in the overflow).
Function Update-TrayPin
	{
		param([string]$SettingsKey = 'HKCU:\Control Panel\NotifyIconSettings')
		$Since = $Global:Tray_Ticks - [int]$Global:Tray_Pin_Start
		If(-not $Global:Tray_Pin -or $Global:Tray_Pinned -or ($Since -lt 2) -or ($Since -gt 20)) { return }
		If($Global:Tray_Shell -and ($Global:Tray_Shell.Identity -eq 'Guid')) { $Pin = Set-TrayIconPromoted -IconGuid $Global:Tray_Icon_Guid -SettingsKey $SettingsKey }
		ElseIf($Global:Tray_Shell) { $Pin = Set-TrayIconPromoted -ExecutablePath (Join-Path $Global:Tray_Folder 'SelfX.exe') -SettingsKey $SettingsKey }
		Else { $Pin = Set-TrayIconPromoted -ExecutablePath $Global:Tray_Process_Path -SettingsKey $SettingsKey }
		If($Pin -gt 0)
			{
				$Global:Tray_Pinned = $true
				# The entry is shown next to the clock now; this is no move by the user (B58).
				$Global:Tray_Promoted_Last = 1
				Write-SelfXLog 'Status icon is shown permanently in the notification area (IsPromoted).'
				# Windows moves the icon after the change: add it again on the second tick after that (Reset-TrayIcon).
				If($Global:Tray_Promoted_Changed -gt 0) { $Global:Tray_Reset_Tick = $Global:Tray_Ticks + 2 }
			}
		ElseIf($Since -eq 20) { Write-SelfXLog 'Status icon: no entry of it found in the settings of the notification area (Tray_Pin_Icon); it may stay in the overflow.' }
	}

# B58: IsPromoted of the own entry of the notification area (by its GUID, or by the program file for the icon without a GUID): 1 = shown
# next to the clock, 0 = in the overflow (also when Windows has not written the value yet), -1 = no own entry or not readable. Read only.
Function Get-TrayIconPromoted
	{
		param([string]$ExecutablePath, [string]$IconGuid, [string]$SettingsKey = 'HKCU:\Control Panel\NotifyIconSettings')
		$Guid = [guid]::Empty
		If($IconGuid -and -not [guid]::TryParse($IconGuid, [ref]$Guid)) { return -1 }
		If((-not $ExecutablePath -and ($Guid -eq [guid]::Empty)) -or -not (Test-Path -LiteralPath $SettingsKey)) { return -1 }
		ForEach($Entry in @(Get-ChildItem -LiteralPath $SettingsKey -ErrorAction SilentlyContinue))
			{
				Try
					{
						$EntryGuid = [guid]::Empty
						$ByGuid = ($Guid -ne [guid]::Empty) -and [guid]::TryParse([string]$Entry.GetValue('IconGuid'), [ref]$EntryGuid) -and ($EntryGuid -eq $Guid)
						$Path = [string]$Entry.GetValue('ExecutablePath')
						$ByPath = ($Guid -eq [guid]::Empty) -and $ExecutablePath -and $Path -and ((ConvertTo-TrayEntryPath $Path) -ieq $ExecutablePath)
						If($ByGuid -or $ByPath) { If([int]$Entry.GetValue('IsPromoted', 0) -eq 1) { return 1 } Else { return 0 } }
					}
				Catch { return -1 }
			}
		return -1
	}

# B58, measured on Windows 11 26H2 (build 26300): when the user moves the icon between the overflow and the place next to the clock
# (Settings > Taskbar > Other system tray icons), Windows adds a new button with the tooltip of that moment and names it after that
# tooltip followed by the current one ("old text new text"), as in B31. Checked every 10 ticks: when IsPromoted of the own entry changed,
# the icon is added again once (Reset-TrayIcon), so a screen reader reads only the current text. The choice of the user is never written.
Function Update-TrayPromotedWatch
	{
		param([string]$SettingsKey = 'HKCU:\Control Panel\NotifyIconSettings')
		If($Global:Tray_Shell -and ($Global:Tray_Shell.Identity -eq 'Guid')) { $State = Get-TrayIconPromoted -IconGuid $Global:Tray_Icon_Guid -SettingsKey $SettingsKey }
		ElseIf($Global:Tray_Shell) { $State = Get-TrayIconPromoted -ExecutablePath (Join-Path $Global:Tray_Folder 'SelfX.exe') -SettingsKey $SettingsKey }
		Else { $State = Get-TrayIconPromoted -ExecutablePath $Global:Tray_Process_Path -SettingsKey $SettingsKey }
		If($State -lt 0) { return }
		$Last = [int]$Global:Tray_Promoted_Last
		$Global:Tray_Promoted_Last = $State
		If(($Last -lt 0) -or ($Last -eq $State)) { return }
		Write-SelfXLog "Status icon moved by the user (shown next to the clock: $($State -eq 1)): added again (name for screen readers)."
		Reset-TrayIcon -Reason 'user'
	}

# B31/B32: when Set-TrayIconPromoted just set the entry to "shown", Windows moves the icon from the overflow next to the clock and names
# the new button after the tooltip of that moment, followed by the current one (measured on Windows 11 26H2, build 26300: first start
# with a new entry, which every user gets once after the update that moved the icon to SelfX.exe). The icon is added again once, with an
# empty tooltip first, so its name is only the current text. A brand new icon has no keyboard focus that could move. Reason 'user': the
# user moved the icon (B58, logged by Update-TrayPromotedWatch).
Function Reset-TrayIcon
	{
		param([ValidateSet('pin', 'user')][string]$Reason = 'pin')
		If($Global:Tray_Shell) { [void]$Global:Tray_Shell.Hide() }
		ElseIf($Global:Tray) { $Global:Tray.Visible = $false }
		Show-TrayIcon
		If($Reason -eq 'pin') { Write-SelfXLog 'Status icon added again after it was moved next to the clock (name for screen readers).' }
	}

# Starts the status icon again (update, new language): through SelfX.exe /tray when it is next to this script, so the icon keeps its
# host; otherwise PowerShell directly as before.
Function Start-TrayAgain
	{
		$Launcher = Join-Path $Global:Tray_Folder 'SelfX.exe'
		If(Test-Path -LiteralPath $Launcher -PathType Leaf) { Start-Process -FilePath $Launcher -ArgumentList '/tray' -WorkingDirectory $env:SystemRoot; return }
		Start-SelfXHiddenPowerShell -Path $Global:Tray_Script
	}

#******************************************************************************
# Opening SelfX (one window per user; a running window is brought to the front)
#******************************************************************************
# Names shared with Self_X.ps1 (Test-UI.ps1 compares them): the event that tells the open window to show itself, and the value of the
# user with the page it shall show.
$Global:Tray_ShowEventName = 'Local\SelfX.Gui.Show'
$Global:Tray_ShowPageName = 'ShowPage'

# Process ID of the open SelfX window of this user, or 0 (B33). Self_X.ps1 writes its process ID and its start time (WindowProcessId,
# WindowProcessStart) into the settings of the user and removes them when it closes. A window that ended in another way (update, crash)
# leaves them behind, and Windows gives a process ID to a new process: the value counts only for a running pwsh of this session that
# is not the status icon and that started at exactly that time. The value only picks among the processes of the user himself.
Function Get-SelfXOpenWindowId
	{
		param($WindowProcess, [string]$WindowStart, [int]$SessionId, [int]$OwnId)
		If(-not $WindowProcess -or -not $WindowStart) { return 0 }
		Try
			{
				$Id = [int]$WindowProcess.Id
				If(($Id -le 0) -or ($Id -eq $OwnId)) { return 0 }
				If(("$($WindowProcess.ProcessName)" -ine 'pwsh') -or ([int]$WindowProcess.SessionId -ne $SessionId)) { return 0 }
				If(-not ($WindowProcess.StartTime -is [datetime]) -or ("$($WindowProcess.StartTime.ToFileTimeUtc())" -cne $WindowStart)) { return 0 }
				return $Id
			}
		Catch { return 0 }
	}

# Process that may bring its window to the front after a click (B33): the open SelfX window, else the process that was just started.
# 0 = none. Windows grants the right only until the next input of the user.
Function Get-SelfXForegroundTarget
	{
		param([int]$WindowId, [int]$ChildProcessId)
		If($WindowId -gt 0) { return $WindowId }
		If($ChildProcessId -gt 0) { return $ChildProcessId }
		return 0
	}

# B57, measured on Windows 11 26H2 (build 26300): 1 to 10 ms after its start the new PowerShell process is not ready for the right yet,
# and AllowSetForegroundWindow fails with ERROR_INVALID_PARAMETER (87); 100 ms later it succeeds. The right of the icon lasts until the
# next input of the user (AllowSetForegroundWindow, Microsoft Learn), so the same process is asked again, at most MaxTries times. Any
# other error (for example: the icon has no right itself) ends at once. $Allow returns Ok and Error; $Wait waits between two tries.
$Global:Tray_Foreground_Tries = 10
$Global:Tray_Foreground_WaitMs = 100
Function Invoke-SelfXForegroundGrant
	{
		param([int]$ProcessId, [scriptblock]$Allow, [scriptblock]$Wait, [int]$MaxTries = 10, [int]$NotReadyError = 87)
		$Result = [pscustomobject]@{ Granted = $false; Tries = 0; Error = 0 }
		If($ProcessId -le 0) { return $Result }
		While($Result.Tries -lt $MaxTries)
			{
				If($Result.Tries -gt 0) { & $Wait }
				$Result.Tries++
				$Answer = & $Allow $ProcessId
				$Result.Granted = [bool]$Answer.Ok
				$Result.Error = [int]$Answer.Error
				If($Result.Granted -or ($Result.Error -ne $NotReadyError)) { break }
			}
		return $Result
	}

# Passes the right of the icon to set the foreground window (Windows gives it for the click of the user) to exactly one process. The
# log line says True only when Windows accepted it; otherwise False with the error code of Windows (0: refused by SelfXNative.dll itself,
# for example a process of another session).
Function Set-SelfXForegroundRight
	{
		param([int]$ProcessId, [string]$Kind)
		If(($ProcessId -le 0) -or -not $Global:Tray_Native) { return }
		Try
			{
				$Grant = Invoke-SelfXForegroundGrant -ProcessId $ProcessId -MaxTries $Global:Tray_Foreground_Tries -Wait { Start-Sleep -Milliseconds $Global:Tray_Foreground_WaitMs } -Allow {
					param($Id)
					[System.Runtime.InteropServices.Marshal]::SetLastPInvokeError(0)
					$Ok = [SelfX.SelfXNative]::AllowForeground($Id)
					[pscustomobject]@{ Ok = $Ok; Error = $(If($Ok) { 0 } Else { [System.Runtime.InteropServices.Marshal]::GetLastPInvokeError() }) }
				}
				If($Grant.Granted) { Write-SelfXLog "SelfX may come to the front: True ($Kind)." }
				Else { Write-SelfXLog "SelfX may come to the front: False ($Kind, error $($Grant.Error))." }
			}
		Catch { Write-SelfXLog "SelfX may not come to the front ($($_.Exception.GetType().Name))." Warning }
	}

# Tells the open window to show itself and the page, without a second start of PowerShell: the window answers within its next check
# (less than half a second), so the right to come to the front is still valid (a start of PowerShell takes longer than the next
# input of the user may be away). Same way as a second start of Self_X.ps1: the value ShowPage, then the event. False when the event
# of the window is not there; the caller starts SelfX then.
Function Send-SelfXWindowRequest
	{
		param([int]$WindowId, [string]$Page)
		$Signal = $null
		Try
			{
				If(-not [System.Threading.EventWaitHandle]::TryOpenExisting($Global:Tray_ShowEventName, [ref]$Signal)) { return $False }
				Set-SelfXForegroundRight -ProcessId $WindowId -Kind 'open window'
				Set-TrayUserSetting $Global:Tray_ShowPageName $(If($Page) { $Page } Else { 'Activate' })
				[void]$Signal.Set()
				return $True
			}
		Catch
			{
				Write-SelfXLog "Request not sent to the open SelfX window ($($_.Exception.GetType().Name)); SelfX is started instead." Warning
				return $False
			}
		Finally { If($Signal) { $Signal.Dispose() } }
	}

Function Open-SelfX
	{
		param([string]$Page = '')
		$Gui = Join-Path $Global:Tray_Folder 'Self_X.ps1'
		$Arguments = ''
		If($Page) { $Arguments = "-Page $Page" }
		Write-SelfXLog "Open SelfX (page '$Page')."
		$WindowId = 0
		Try
			{
				$Window = $null
				$Stored = 0
				If([int]::TryParse("$(Get-TrayUserSetting 'WindowProcessId' '')", [ref]$Stored) -and ($Stored -gt 0)) { $Window = Get-Process -Id $Stored -ErrorAction SilentlyContinue }
				$WindowId = Get-SelfXOpenWindowId -WindowProcess $Window -WindowStart "$(Get-TrayUserSetting 'WindowProcessStart' '')" -SessionId (Get-Process -Id $PID).SessionId -OwnId $PID
			}
		Catch { Write-SelfXLog "Open SelfX window not determined ($($_.Exception.GetType().Name))." Warning }
		If(($WindowId -gt 0) -and (Send-SelfXWindowRequest -WindowId $WindowId -Page $Page)) { return }
		# No window open (or its event is not there): start SelfX. Working directory outside the install folder (see above); no console
		# window is created. A window that opens at the same moment gets the request of this start (one window per user).
		$Process = $null
		Try { $Process = Start-SelfXHiddenPowerShell -Path $Gui -Arguments $Arguments -PassThru }
		Catch { Write-SelfXLog "SelfX not started: $($_.Exception.Message)" Error; return }
		Try
			{
				$Target = Get-SelfXForegroundTarget -WindowId $WindowId -ChildProcessId $(If($Process) { $Process.Id } Else { 0 })
				Set-SelfXForegroundRight -ProcessId $Target -Kind $(If(($WindowId -gt 0) -and ($Target -eq $WindowId)) { 'open window' } Else { 'new start' })
			}
		Finally { If($Process) { $Process.Dispose() } }
	}

Function Stop-Tray
	{
		param([string]$Reason = 'closed')
		Write-SelfXLog "Status icon stops: $Reason."
		$Global:Tray_Timer.Stop()
		Close-TrayIcon
		Try { $Global:Tray_Mutex.ReleaseMutex() } Catch {}
		[System.Windows.Forms.Application]::Exit()
	}

#******************************************************************************
# Status: read the cache of the service in a background runspace
#******************************************************************************
$Global:Tray_Job = $null
$Global:Tray_Job_Mode = ''
$Global:Tray_Show_Result = $false

Function Start-TrayStatusJob
	{
		param([ValidateSet('Cached', 'Full')][string]$Mode)
		If($Global:Tray_Job -or -not $Global:Tray_StatusShown) { return }
		$Global:Tray_Job_Mode = $Mode
		$Global:Tray_PS = [PowerShell]::Create()
		[void]$Global:Tray_PS.AddScript($Global:Tray_Job_Script).AddStatement().AddCommand('Get-SelfXStatusData').AddParameter('Mode', $Mode).AddParameter('Text', $Global:Tray_Texts).AddParameter('SwitchedOff', [string[]]$Global:Tray_HealthSwitchedOff)
		# F10: a full check asks again while the service answers BUSY (its turn comes after the action or check that runs).
		$Global:Tray_WaitState = [hashtable]::Synchronized(@{})
		$Global:Tray_WaitShown = $false
		If($Mode -eq 'Full') { [void]$Global:Tray_PS.AddParameter('WaitForTurn', $true).AddParameter('WaitState', $Global:Tray_WaitState) }
		$Global:Tray_Job = $Global:Tray_PS.BeginInvoke()
	}

# Status data for a status job that failed or returned nothing. The reason is the type of the exception, never its text
# (the text can contain paths); without an exception it says that the job returned no result. PowerShell wraps an error of
# a .NET method call (EndInvoke) in a MethodInvocationException: the type of the real error inside is used.
Function Get-TrayStatusFailure
	{
		param($Exception)
		If($Exception -is [System.Management.Automation.MethodInvocationException] -and $Exception.InnerException) { $Exception = $Exception.InnerException }
		If($Exception) { $Reason = "$($Exception.GetType().Name)" } Else { $Reason = 'no result from the status job' }
		return [pscustomobject]@{ Ok = $false; Items = @(); Message = $Reason }
	}

# Shows the status in the icon and notifies once about each check that changed to Error.
Function Update-TrayStatus
	{
		param($Data)
		$Items = @($Data.Items)
		If(-not $Data.Ok -or -not $Items.Count)
			{
				# The log line always names a reason. Right after the start the status cache is still empty: that is no
				# error, so it is logged once as information with "no data yet". Two states are remembered apart:
				# 'Unknown-Info' (no data yet) and 'Unknown' (a real reason). A change from the first to the second logs
				# the reason once as a warning; the same state is logged only once.
				$Reason = "$($Data.Message)".Trim()
				If(-not $Reason -and $Data.Ok)
					{
						If($Global:Tray_LastState -ne 'Unknown' -and $Global:Tray_LastState -ne 'Unknown-Info')
							{
								Write-SelfXLog 'Status not available: no data yet' Info
								$Global:Tray_LastState = 'Unknown-Info'
							}
					}
				ElseIf($Global:Tray_LastState -ne 'Unknown')
					{
						If(-not $Reason) { $Reason = 'unknown error' }
						Write-SelfXLog "Status not available: $Reason" Warning
						$Global:Tray_LastState = 'Unknown'
					}
				Set-TrayIconImage (New-TrayIcon Unknown)
				Set-TrayText (Get-SelfXString 'Tray_Tooltip_Unknown')
				$Global:Tray_Status_Item.Text = Get-SelfXString 'Tray_Tooltip_Unknown'
				return
			}
		$Errors = @($Items | Where-Object { $_.Status -eq 'Error' })
		$Warnings = @($Items | Where-Object { $_.Status -eq 'Pending' })
		If($Errors.Count) { $State = 'Error' } ElseIf($Warnings.Count) { $State = 'Warning' } Else { $State = 'OK' }
		# The ring shows the state in color and shape; the tooltip says it in words (screen readers read the tooltip).
		# Only changes are logged (the status is read every minute).
		$Signature = "$State|" + (($Errors + $Warnings | ForEach-Object { "$($_.HealthId) $($_.HealthName)".Trim() }) -join ', ')
		If($Signature -ne $Global:Tray_LastState)
			{
				Write-SelfXLog ("Status {0}: {1} error(s), {2} warning(s) {3}" -f $State, $Errors.Count, $Warnings.Count, $(If($Errors.Count + $Warnings.Count) { '(' + (($Errors + $Warnings | ForEach-Object { "$($_.Property)" }) -join ', ') + ')' } Else { '' }))
				$Global:Tray_LastState = $Signature
			}
		Set-TrayIconImage (New-TrayIcon $State)
		If($State -eq 'OK') { $Summary = Get-SelfXString 'Tray_Tooltip_OK' }
		ElseIf($State -eq 'Warning') { $Summary = Get-SelfXString 'Tray_Tooltip_Soon' $Warnings.Count }
		Else { $Summary = Get-SelfXString 'Tray_Tooltip_Issues' $Errors.Count $Warnings.Count }
		Set-TrayText $Summary
		$Global:Tray_Status_Item.Text = $Summary

		If($Global:Tray_Show_Result)
			{
				$Global:Tray_Show_Result = $false
				Show-TrayBalloon 5000 $Global:Tray_Tool_Name $Summary
				return
			}
		If(-not $Global:Tray_Notify) { return }
		$Known = @("$(Get-TrayUserSetting 'TrayNotified' '')" -split ';' | Where-Object { $_ })
		$Current = @($Errors | ForEach-Object { "$($_.HealthId)|$($_.HealthName)" })
		$New = @($Errors | Where-Object { $Known -notcontains "$($_.HealthId)|$($_.HealthName)" })
		# Only the errors that are still present are remembered, so a problem that comes back is notified again.
		# They are remembered also while the user has switched the notifications off, so switching them on
		# again does not announce old problems.
		Set-TrayUserSetting 'TrayNotified' ($Current -join ';')
		If($New.Count -and -not (Test-TrayNotificationsOn))
			{
				Write-SelfXLog "No notification (switched off by the user): $(($New | ForEach-Object { $_.Property }) -join ', ')"
				return
			}
		If($New.Count)
			{
				$Detail = Get-SelfXTrayNoticeDetail $New[0]
				$Title = $(If($New.Count -gt 1) { Get-SelfXString 'Tray_Tooltip_Issues' $Errors.Count $Warnings.Count } Else { "$($New[0].Property)" })
				Show-TrayBalloon 10000 $Title ($Detail + "`r`n" + (Get-SelfXString 'Tray_Notify_Click')) -Warning
				Write-SelfXLog "Notification shown: $Title - $Detail"
			}
	}

# Collects the system information of the user once in the background, so SelfX shows it immediately.
Function Start-TraySystemInfoCache
	{
		$Global:Tray_Info_PS = [PowerShell]::Create()
		[void]$Global:Tray_Info_PS.AddScript($Global:Tray_Job_Script).AddStatement().AddScript(
			'param($TestHost, $TestPort, $Text, $Culture, $NetworkConfig, $TerminalServer, $ServerRows, $DrivePaths) $Items = @(Get-SelfXSystemInfo -InternetTestHost $TestHost -InternetTestPort $TestPort -Text $Text -NetworkTestConfigPath $NetworkConfig -TerminalServer:$TerminalServer -ServerRows $ServerRows -DrivePaths $DrivePaths); Save-SelfXSystemInfoCache -Items $Items -Culture $Culture'
		).AddArgument((Get-TrayConfig 'SystemInfo_Internet_Test_Host' 'www.msftconnecttest.com')).AddArgument([int](Get-TrayConfig 'SystemInfo_Internet_Test_Port' '80')).AddArgument($Global:Tray_Texts).AddArgument($Language.Culture).AddArgument((Get-SelfXConfigPath -Name 'Network_Test_Config.xml' -CodeRoot $Global:Tray_Folder)).AddArgument([bool]$Global:Tray_View.TerminalServer).AddArgument([bool]$Global:Tray_View.ServerRows).AddArgument([bool]((Get-TrayConfig 'SystemInfo_Drive_Paths' 'False') -eq 'True'))
		$Global:Tray_Info_Job = $Global:Tray_Info_PS.BeginInvoke()
	}

#******************************************************************************
# Icon and menu
#******************************************************************************
# $Global:Tray_Shell: the icon on the window of SelfX.exe (B32); $Global:Tray: the former icon of PowerShell, only without a host.
$Global:Tray = $null
$Global:Tray_Text = ''
$Global:Tray_Icon_Image = $null
$Global:Tray_Shell = New-TrayShellIcon
# Terminal server without the device status for this user: the wrench without a ring (there is no state to show).
If($Global:Tray_StatusShown) { Set-TrayIconImage (New-TrayIcon Unknown) } Else { Set-TrayIconImage (New-TrayIcon None) }
Set-TrayText (Get-SelfXString 'Tray_Tooltip_Unknown')
If(-not $Global:Tray_StatusShown) { Set-TrayText $Global:Tray_Tool_Name }
$Menu = New-Object System.Windows.Forms.ContextMenuStrip
$Global:Tray_Menu = $Menu
$Open_Item = $Menu.Items.Add((Get-SelfXString 'Tray_Menu_Open'), $null, { Open-SelfX })
$Open_Item.Font = New-Object System.Drawing.Font($Open_Item.Font, [System.Drawing.FontStyle]::Bold)
$Global:Tray_Status_Item = $Menu.Items.Add((Get-SelfXString 'Tray_Tooltip_Unknown'), $null, { Open-SelfX $Global:Tray_OpenPage })
$Tray_Status_Separator = New-Object System.Windows.Forms.ToolStripSeparator
[void]$Menu.Items.Add($Tray_Status_Separator)
$Tray_Status_Open = $Menu.Items.Add((Get-SelfXString 'Tray_Menu_Status'), $null, { Open-SelfX $Global:Tray_OpenPage })
$Tray_Status_Check = $Menu.Items.Add((Get-SelfXString 'Tray_Menu_Check'), $null, {
	$Global:Tray_Show_Result = $true
	Show-TrayBalloon 3000 $Global:Tray_Tool_Name (Get-SelfXString 'Tray_Checking_Text')
	Start-TrayStatusJob Full
})
# Terminal server without the device status for this user (TerminalServer_Health): no status entries in the menu.
If(-not $Global:Tray_StatusShown) { foreach($Item in @($Global:Tray_Status_Item, $Tray_Status_Separator, $Tray_Status_Open, $Tray_Status_Check)) { $Item.Visible = $false } }
$Catalog = New-Object System.Xml.XmlDocument
$Catalog.XmlResolver = $null
$XmlSettings = New-Object System.Xml.XmlReaderSettings
$XmlSettings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
$XmlSettings.XmlResolver = $null
$XmlReader = [System.Xml.XmlReader]::Create((Get-SelfXConfigPath -Name 'Issues_List.xml' -CodeRoot $Global:Tray_Folder), $XmlSettings)
Try { $Catalog.Load($XmlReader) } Finally { $XmlReader.Dispose() }
# R4: actions blocked by the policy are not offered (the service refuses them too).
$null = Remove-SelfXPolicyBlockedActions -Policy $Global:Tray_Policy -Catalog $Catalog
# Terminal server: only when the action is classified TerminalServer Show (the same rule as the window).
$Tray_Mode = $Tray_Environment
# Also the session report of the own user on a terminal server (Post_Action MailSessionReport, Environment TerminalServer): it takes the place of the System action there.
If(@($Catalog.SelectNodes("//Action[normalize-space(Post_Action)='MailReport' and normalize-space(Context)='System']") | Where-Object { (Test-SelfXEntryInEnvironment $Tray_Mode ([string]$_.Environment)) -and (Test-SelfXShownInEnvironment $Tray_Mode ([string]$_.TerminalServer)) }).Count -or
	@($Catalog.SelectNodes("//Action[normalize-space(Post_Action)='MailSessionReport' and normalize-space(Context)='User' and normalize-space(Environment)='TerminalServer']") | Where-Object { (Test-SelfXEntryInEnvironment $Tray_Mode ([string]$_.Environment)) -and (Test-SelfXShownInEnvironment $Tray_Mode ([string]$_.TerminalServer)) }).Count)
	{
		[void]$Menu.Items.Add((Get-SelfXString 'SystemInfo_SendLogs_Text'), $null, { Open-SelfX 'SendLogs' })
	}
[void]$Menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
# Notifications on / off for this user (only when the administrator allows notifications).
If($Global:Tray_Notify)
	{
		$Global:Tray_Notify_Item = New-Object System.Windows.Forms.ToolStripMenuItem((Get-SelfXString 'Tray_Menu_Notify'))
		$Global:Tray_Notify_Item.CheckOnClick = $true
		$Global:Tray_Notify_Item.Add_Click({
			Set-TrayUserSetting 'TrayNotifications' ([int]$Global:Tray_Notify_Item.Checked)
			Write-SelfXLog "Notifications switched $(If($Global:Tray_Notify_Item.Checked) { 'on' } Else { 'off' }) in the menu of the icon."
		})
		[void]$Menu.Items.Add($Global:Tray_Notify_Item)
		# The setting can also be changed in SelfX > Settings: show the current state when the menu opens.
		$Menu.Add_Opening({ $Global:Tray_Notify_Item.Checked = Test-TrayNotificationsOn })
	}
[void]$Menu.Items.Add((Get-SelfXString 'Tray_Menu_Hide'), $null, {
	Set-TrayUserSetting 'TrayIcon' 0
	Show-TrayBalloon 4000 $Global:Tray_Tool_Name (Get-SelfXString 'Tray_Hidden_Text')
	$Global:Tray_Exit_At = (Get-Date).AddSeconds(5)
})
Show-TrayIcon

#******************************************************************************
# Timer: user switch, update/uninstall detection, status polling
#******************************************************************************
$Global:Tray_Ticks = 0
$Global:Tray_Missing = 0
$Global:Tray_Exit_At = $null
$Global:Tray_Reset_Tick = 0
$Global:Tray_Promoted_Changed = 0
# B55: the notice after an update comes after the icon is in place (Update-TrayPin tries on the ticks 2 to 20, Reset-TrayIcon adds the
# icon again two ticks later, at the latest on tick 22): a notification of an icon that is just added again could get lost.
$Global:Tray_UpdateNotice_Tick = 25
$Global:Tray_Timer = New-Object System.Windows.Forms.Timer
$Global:Tray_Timer.Interval = 1000
$Global:Tray_Timer.Add_Tick({
	$Global:Tray_Ticks++
	# Windows creates the entry of the icon shortly after it appears: try for the first 20 seconds.
	Update-TrayPin
	If($Global:Tray_Ticks -eq $Global:Tray_UpdateNotice_Tick)
		{
			Try { [void](Invoke-TrayUpdateNotice) } Catch { Write-SelfXLog "Notice after an update failed ($($_.Exception.GetType().Name))." Warning }
		}
	If($Global:Tray_Reset_Tick -and ($Global:Tray_Ticks -ge $Global:Tray_Reset_Tick))
		{
			$Global:Tray_Reset_Tick = 0
			Reset-TrayIcon
		}
	If($Global:Tray_Exit_At -and ((Get-Date) -ge $Global:Tray_Exit_At)) { Stop-Tray 'hidden by the user'; return }
	If($Global:Tray_Command.WaitOne(0))
		{
			# SelfX > Settings: the icon was switched off, the language was changed (restart in the new language) or the accent was
			# changed (the icon is drawn again in the chosen accent).
			If([int](Get-TrayUserSetting 'TrayIcon' 1) -eq 0) { Stop-Tray 'switched off in SelfX > Settings'; return }
			If((Get-TrayLanguageSetting) -ne $Global:Tray_Language_Setting)
				{
					Stop-Tray 'restart in the new language'
					Try { Start-TrayAgain } Catch { Write-SelfXLog "Status icon not started again ($($_.Exception.GetType().Name))." Warning }
					return
				}
			If($Global:Tray_State) { Set-TrayIconImage (New-TrayIcon $Global:Tray_State) }
		}

	If(($Global:Tray_Ticks % 10) -eq 0) { Update-TrayTaskbarTheme; Test-TrayHost; Update-TrayPromotedWatch }
	If(($Global:Tray_Ticks % 10) -eq 0)
		{
			$Config_File = $Global:Tray_Config_File
			If(-not (Test-Path -LiteralPath $Global:Tray_Script) -or -not (Test-Path -LiteralPath $Config_File))
				{
					# Uninstalled (or replaced right now): close after one minute without the files.
					$Global:Tray_Missing++
					If($Global:Tray_Missing -ge 6) { Stop-Tray 'SelfX was uninstalled' }
					return
				}
			$Global:Tray_Missing = 0
			$Config_Time = (Get-Item -LiteralPath $Config_File).LastWriteTimeUtc
			If(($Config_Time -ne $Global:Tray_Config_Time) -and (((Get-Date).ToUniversalTime() - $Config_Time).TotalSeconds -gt 30))
				{
					# SelfX was updated: start the new version of the icon and close this one.
					Stop-Tray 'SelfX was updated, the new version starts'
					Try { Start-TrayAgain } Catch { Write-SelfXLog "Status icon not started again ($($_.Exception.GetType().Name))." Warning }
					return
				}
		}

	# F10: a check started from the menu that waits for its turn at the service says so once. Tray_Waiting_Text, not the text of the window:
	# the status icon has no window to keep open, and its check goes on while the icon runs.
	If($Global:Tray_Job -and -not $Global:Tray_Job.IsCompleted -and -not $Global:Tray_WaitShown -and (Test-SelfXServiceTurnWaiting -WaitState $Global:Tray_WaitState))
		{
			$Global:Tray_WaitShown = $true
			If($Global:Tray_Show_Result) { Show-TrayBalloon 5000 $Global:Tray_Tool_Name (Get-SelfXString 'Tray_Waiting_Text') }
		}
	If($Global:Tray_Job -and $Global:Tray_Job.IsCompleted)
		{
			Try { $Data = @($Global:Tray_PS.EndInvoke($Global:Tray_Job)) | Select-Object -Last 1 } Catch { $Data = Get-TrayStatusFailure $_.Exception }
			If($null -eq $Data) { $Data = Get-TrayStatusFailure $null }
			$Global:Tray_PS.Dispose()
			$Global:Tray_Job = $null
			Update-TrayStatus $Data
		}
	If($Global:Tray_Info_Job -and $Global:Tray_Info_Job.IsCompleted)
		{
			Try { [void]$Global:Tray_Info_PS.EndInvoke($Global:Tray_Info_Job) } Catch {}
			$Global:Tray_Info_PS.Dispose()
			$Global:Tray_Info_Job = $null
		}
	# Status every Tray_Poll_Seconds (first after 5 seconds); system information 30 seconds after the start and every hour.
	If(($Global:Tray_Ticks % $Global:Tray_Poll_Seconds) -eq 5) { Start-TrayStatusJob Cached }
	If(($Global:Tray_Ticks % 3600) -eq 30 -and -not $Global:Tray_Info_Job) { Start-TraySystemInfoCache }
})
$Global:Tray_Timer.Start()
[System.Windows.Forms.Application]::Run()
