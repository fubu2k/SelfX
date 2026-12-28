# Configuration

**English** | [Deutsch](de/Configuration.md)

This guide explains which settings exist and where you change them. It is written for
administrators. You do not need programming skills. The installation itself is described in the
[installation guide](Installation.md).

![Device status page with problems and warnings, dark appearance](images/selfx-device-status-en.png)

*The device status of SelfX Service. The interface has a light and a dark design.*

## Contents

1. [Where the settings are](#where-the-settings-are)
2. [The most important settings](#the-most-important-settings)
3. [Actions (troubleshooting)](#actions-troubleshooting)
4. [User interface and design](#user-interface)
5. [Remote support: Remote Help or Quick Assist](#remote-support-remote-help-or-quick-assist)
6. [Status icon](#status-icon)
7. [Device status and background checks](#device-status)
8. [Repairs](#repairs)
9. [Device logs for support](#device-logs-for-support)
10. [Network measurements](#network-measurements)
11. [Ticket by e-mail](#ticket-by-e-mail)
12. [Multiple organizations](#multi-org)
13. [Company wiki](#company-wiki)
14. [Copilot Chat](#copilot-chat)
15. [Logs and retention](#logs-and-retention)
16. [Debug mode](#debug-mode)
17. [Branding (company logo and colors)](#branding)
18. [Languages](#languages)
19. [Delivering changes safely](#delivering-changes-safely)

## Where the settings are

SelfX is configured with XML files in the folder `SelfX Service\Sources`.

- You change the files **in the package, before installation**.
- After installation they are in `%ProgramFiles%\SelfXService\Config` (the code is in
  `%ProgramFiles%\SelfXService\App`). Only administrators can change them there. The package build sorts
  every file of `Sources` into `App` or `Config` by its file class ([Architecture](Architecture.md));
  a file that has no class stops the build.
- SelfX does not download settings from the network. New settings come with a new package version.
- Many settings can also be set by a group policy or Intune without a new package ([Policies](Policies.md)). A policy comes
  before the files; the column *Policy* below shows which settings it can set.

| File | Purpose |
|---|---|
| `Tool_Config.xml` | General settings, contacts, branding, switch features on or off |
| `Issues_List.xml` | Actions for troubleshooting |
| `Health_Config.xml` | Device status: checks, repairs, background check |
| `Network_Test_Config.xml` | Connection check and network measurements (optional, off by default) |
| `Ticket_Config.xml` | Assignments of the ticket routing (optional) |
| `Languages\<language>.xml` | All texts, per language |
| `Texts\<language>.xml` | Optional: replaces single texts of a bundled language ([text overrides](#change-single-texts-text-overrides)) |

<a id="important-settings"></a>
## The most important settings

`Tool_Config.xml` contains only settings, no texts. The texts are in the language files (see
[Languages](#languages)).

The version number is **not** a setting. It is a property of the code: it is the one line of
`SelfX Service\Version.txt`, must equal `$ExpectedVersion` in `Detection.ps1` for every release and
is written into `SelfX.Code.json` (`ToolVersion`) by the build. An old `Tool_Version` element in a
`Tool_Config.xml` is ignored. The configuration has its own marker: `SelfX.Config.json` contains
`ConfigRevision`, the UTC time of the packaging run. Changing the version changes no settings file,
and changing the settings does not change the version.

| Setting | Default | What it does | Policy |
|---|---|---|---|
| `Tool_Language` | `Auto` | Default language. `Auto` takes the display language of Windows. You can also write `en`, `fr-CH` or `zh-Hans`. | yes |
| `Show_Language_Setting` | `True` | Users can choose the language. `False`: always `Tool_Language`. | yes |
| `Tool_Name` | SelfX Service | Name in the title bar. | yes |
| `TerminalServer_Health` | `Off` | Only on Windows Server (mode `TerminalServer`, see [Terminal server](#terminal-server-windows-server)): who gets the device status. `Off`: nobody. `AdminOnly`: only administrators who started SelfX with elevated rights. Any other value counts as `Off`. | only `Off` |
| `TerminalServer_RemoteHelp` | `Off` | Only on Windows Server (mode `TerminalServer`): remote help (the tile in the tools and the row in the help window). `Off`: neither is shown. `On`: both, as on Windows 11, when `Show_SystemInfo_Intune_Actions` is `True` and Remote Help or Quick Assist is installed on the server. Any other value counts as `Off` and writes a warning in the log. No effect on Windows 11. See [Remote support](#remote-support-remote-help-or-quick-assist). | only `Off` |
| `Tool_Theme` | `Auto` | Default color scheme: `Auto` (follows Windows), `Dark` or `Light`. | yes |
| `Ui_Accent` | `Pink` | Accent of SelfX: `Pink` or `Blue`. It colors the window when `Brand_Accent_Color` and `Tool_Color` are empty, and always the status icon and (with the delivered `Brand_Icon`) the icon of the window. Each user can choose *Pink* or *Blue* under *Settings* (shown with `Show_Theme_Button`); that choice wins while `Show_Theme_Button` is `True`. Any other or a missing value counts as `Pink` (one line in the log). The package wizard sets it on the page *Branding*. See [Branding](#branding). | yes |
| `Show_Theme_Button` | `True` | Users can choose the design and the color (*Pink* or *Blue*) themselves. `False` hides both choices; then only `Tool_Theme` and `Ui_Accent` apply, in the window and the status icon, and a choice saved before is ignored (not deleted). | yes |
| `Disturb_Warning` | `True` | Before an action that closes Teams or Office programs, restarts the network adapters or restarts the device, SelfX adds the hint *You appear to be in a meeting or presentation* to the confirmation when Windows reports presentation settings, a full-screen program or quiet time for the own session of the user. See [Hint before disruptive actions](#hint-before-disruptive-actions). `False`: no hint. | yes |
| `Default_Solution_Mode` | `Simplified` | Start page of troubleshooting: `Simplified` shows the simple solutions, `Detailed` opens *Show more solutions* at the start. The search always finds all solutions. | yes |
| `Show_Status_Page` | `True` | Show the *Device status* page. `False` also takes the device status from the status icon: a neutral icon, no status in its menu, no notifications about problems; a double click opens the start page. | yes |
| `Show_SystemInfo_Tab` | `True` | Show the *System information* page. | yes |
| `Show_Support_Button` | `True` | Show the help button (?) with your contacts. | yes |
| `Show_Support_Phone` | `True` | Show phone numbers in the help window (the global one and the one of an assignment). `False` hides them. | yes |
| `Show_Reboot_Warning` | `True` | Show the notice "restart your device every day" in the bar of the window (text `Reboot_Alert`). | yes |
| `Show_Computer_Name_MainGUI` | — | Show the computer name in the window. | yes |
| `Show_Computer_Name_title_bar` | `False` | Show the computer name in the title bar. | yes |
| `Show_About_Button` | `True` | Show the button *About SelfX Service* in the settings. | yes |
| `About_Logo` | `logo.png` | Logo in the info dialog. | – |
| `Show_SystemInfo_Intune_Actions` | `True` | Show the tools (Intune, Company Portal, remote support, logs) on the *System information* page. | yes |
| `SystemInfo_Drive_Paths` | `False` | Row *Network drives* of the *System information* page: `True` shows the network path next to the letter, see [Network drives](#network-drives). | only `Off` |
| `SystemInfo_Internet_Test_Host`, `SystemInfo_Internet_Test_Port` | `www.msftconnecttest.com`, `80` | Target of the "Internet reachable" check on the *System information* page. | – |
| `Ticket_Subject_Tag` | `SelfX` | Marker at the start of the subject of a ticket e-mail. Letters, digits, `.`, `_`, `-` and at most 20 characters, otherwise `SelfX`. | yes |
| `Shortcut_Desktop`, `Shortcut_StartMenu` | — | Shortcuts that the installation creates for all users. | – |
| `Shortcut_Name` | SelfX Service | Name of these shortcuts. An update removes the shortcut of the old default name (a plain shortcut to SelfX.exe of the install folder); a name that you set yourself is never touched. A pinned icon of the old shortcut must be pinned again. | – |
| `Log_Retention_Days` | `90` | How long logs are kept (1 to 3650 days). | yes |
| `EventLog_CallerSid` | `False` | `True`: the Windows event log SelfX names the SID of the user who started an action as SYSTEM (events 4010 to 4012). Any other value: no SID. See [Logs and retention](#logs-and-retention). | yes |
| `Service_FileCheck` | `Enforce` | `Enforce`: the service starts nothing if files do not match. `Audit`: the service only reports it. See the [installation guide](Installation.md#the-file-lists-selfxcodejson-and-selfxconfigjson). | – |
| `Service_Privileges` | `Restricted` | Limits the rights of the service. `Default` only for troubleshooting. See the [installation guide](Installation.md#service-privileges). | – |
| `Show_Tray_Icon` | `True` | Show the status icon next to the clock. See [Status icon](#status-icon). | yes |
| `TerminalServer_Tray` | `Off` | Only on Windows Server (mode `TerminalServer`): `On` starts the status icon in every session, `Off` (default) does not. On a PC the setting has no effect. See [Status icon on a terminal server](#terminal-server-tray). | – |
| `Ticket_Enabled` | `False` | Switch on ticket by e-mail. See [Ticket by e-mail](#ticket-by-e-mail). | yes |
| `Copilot_Enabled` | `False` | Switch on Copilot Chat. See [Copilot Chat](#copilot-chat). | yes |
| `Wiki_Enabled` | `False` | Switch on the company wiki button. See [Company wiki](#company-wiki). | yes |
| `DeviceLogs_Days` | `7` | How many days of events are in the device logs (1 to 60). | yes |

**Support contacts** (in the help dialog):

| Setting | Example | Policy |
|---|---|---|
| `Support_Hours` | `Mon–Fri 08:00–17:00` | yes |
| `Support_Phone_number` | `+49 000 0000` | yes |
| `Support_Mail` | `it-support@your-company.example` | yes |
| `TerminalServer_Support_Mail` | `ts-support@your-company.example`. Only on Windows Server: replaces `Support_Mail` and `Ticket_Mail` (see [Terminal server](#terminal-server-windows-server)). | yes |
| `Support_Agent` | `P_11111111-2222-3333-4444-555555555555.66666666-7777-8888-9999-000000000000`. Agent ID of the [support agent](#support-agent). Empty or `Off` = off (default). Never on Windows Server. | only `Off` |
| `Support_Website` | `https://support.your-company.example` (`https://` only) | yes |
| `Provider_Name` | `Contoso IT`. Optional publisher, shown as *Provided by ...* in the help and about windows. Up to 60 characters, no control characters. Empty = not shown. | yes |
| `Provider_Url` | `https://it.contoso.example`. Optional website of the publisher (button next to *Provided by*). `https://` only; anything else is ignored. Needs `Provider_Name`. | yes |

With the ticket off, `Support_Mail` is also the recipient of the e-mail with the device logs. Enter **a shared
mailbox**, not a personal one. With the ticket on, the device logs go to the same address as the ticket: the
address of the matching assignment, otherwise `Ticket_Mail` (see [Help window](#help-window)).

<a id="help-window"></a>
### Help window

*Help and support* at the bottom of the navigation opens the help window. The rows have a fixed order; an empty value is not
shown:

1. *Report a problem* with *Create ticket* (only with `Ticket_Enabled`), highlighted. Below it, in small type,
   the responsible e-mail address. It is the address the ticket goes to (see below).
2. Remote help as a quiet line: *With your consent, the support can connect to your screen.* with *Open Remote Help* or
   *Open Quick Assist*. Only when the tile *Remote Help* or *Quick Assist* is shown (see [Remote support](#remote-support-remote-help-or-quick-assist)).
3. *Ask Copilot Chat* (only with `Copilot_Enabled`, never on a terminal server).
4. Below *Other ways to reach the support*, as quiet rows: hours and phone.
5. E-mail (only without the ticket; with the ticket the address is shown below the ticket row).
6. [Support agent](#support-agent) (only with a valid agent ID, never on a terminal server) and website.

With the ticket the window starts with *A ticket is the fastest way to get help. I prepare it for you.*

**Address of the own organization (Windows 11, only with `Ticket_Enabled`).** SelfX uses the same routing as
for the ticket: first the address set for the device in the registry (`TicketMail` in
`HKLM\SOFTWARE\SelfX\Support`), then the assignments of `Ticket_Config.xml` (group tag or OU, optionally with a
category). When it finds one, the help window shows that address and the `Phone` and `Hours` of the assignment. An
address set by hand in the registry has no phone or hours. An empty `Phone` or `Hours` is not shown; the global `Support_Phone_number` and `Support_Hours` are not used for it.
`Support_Mail` then appears only in small type under *Problems with SelfX itself* (not when it is the same
address). The e-mail with the device logs goes to the address of the assignment. The help window and the ticket
always name the same address; one function decides it, in this order: the address set for the device in the registry,
the matching assignment, `Ticket_Mail` (empty = `Support_Mail`). When no rule matches (or the device is a terminal
server), the help window shows `Ticket_Mail` with the global phone and hours (on a terminal server
`TerminalServer_Support_Mail`) and no second address. Only when the ticket is off, the help window shows
`Support_Mail`. The e-mail with the device logs always goes to the address that the help window shows. SelfX
determines the address again each time the help window, the ticket or the device logs e-mail opens, so a group
tag or an address set later through Intune applies without a restart of SelfX. When the values of the device
cannot be read, all three use `Ticket_Mail`. An address of the device or of an assignment that is not one plain
address is never used; `Ticket_Mail` applies instead. Only values of the configuration and of HKLM are used,
nothing the user enters.

**Publisher.** With `Provider_Name` the help and about windows show *Provided by Contoso IT*. The name is
shown only as text. With a valid `Provider_Url` a button opens the website in the browser of the user.

<a id="support-agent"></a>
### Support agent

The help window can open a support agent: an automatic assistant that you set up in Microsoft 365 Copilot. It is off by default.

1. The user clicks *Open agent*. SelfX opens the agent.
2. The agent takes the request and passes it on to your admin group.
3. An admin contacts the user.

SelfX only opens the agent. It sends no text and no device data, and it copies nothing to the clipboard. What the agent asks and
where it passes a request on is set up in the agent.

**Set it up:**

1. Publish the agent and share it with your users. SelfX cannot check this. When a user has no access, the page in the browser says so.
2. Open the agent in the browser. The agent ID is the part of the address after `/chat/agent/`
   ([Microsoft Learn](https://learn.microsoft.com/microsoft-365/copilot/extensibility/work-iq/a2a/quickstart#agent-discovery)).
3. Enter the ID unchanged in the package wizard (*Support agent (agent ID)*) or in `Support_Agent` of `Tool_Config.xml`.
4. Open the address as a normal user and check that the agent opens.

SelfX builds the link itself: `https://m365.cloud.microsoft/chat/agent/<agent ID>`. An agent ID is a letter, `_`, a value, a dot and a
second value. Each value has 1 to 64 letters (A to Z), digits or hyphens. With any other value there is no row, and the user log has a
warning. A click and a failed start are in the user log, without the ID and the link.

- **Policy:** it can only switch the agent off (*No support agent*, `Support_Agent` = `Off`). The agent ID comes only from the package.
- **Terminal server:** the agent is never offered, also not to administrators.
- **Copilot Chat:** `Copilot_Enabled` has no effect on the agent. It is about the text that SelfX prepares for Copilot Chat.
- **Earlier versions:** `Support_Teams` is no longer a setting. A value in an old file is ignored, with one warning in the user log at
  each start.

## Actions (troubleshooting)

`Issues_List.xml` contains every action that users see on the *Troubleshooting* page. Each action
has a unique `Id`. The translations are linked through this `Id`.

| Element | Meaning |
|---|---|
| `Id` (attribute) | Unique name, for example `D_Teams_SoundCuts`. |
| `Name`, `Explanation`, `Alerte_MSG` | Title, explanation and confirmation text. The base text is English. |
| `Plain` | Required. Id of a text group of the language file (`Catalog/Plain/Group`) with short plain-language texts: what happens, why it helps, what stays unchanged, what can be lost, how long it takes, progress, success and failure. One group per script, so all entries of a script share it. The text is only displayed. |
| `Category` | Category, for example `Teams`, `Outlook`, `Intune`, `Device`. The display name comes from the language file. |
| `Context` | `User`: the script runs as the signed-in user. `System`: the service runs it as SYSTEM. `Link`: it only opens an internet address from `Tool_Config.xml`. `Settings`: it only opens a page of the Settings app, see [Pages of the Settings app](#settings-pages). If the element is missing, `User` applies. |
| `Script` | Name of the script in `Scripts_to_run`. Not used with `Link` and `Settings`. |
| `Settings` | Only for `Settings`: the name of a page of the fixed list, for example `bluetooth`. |
| `Link` | Only for `Link`: name of the setting (`Link_<Name>`) in `Tool_Config.xml`. |
| `TimeoutSeconds` | Only for `System`: time limit from 1 to 7200 seconds, default 900. |
| `OtherSessions` | Only for `System`: `Block` prevents the action for normal users while another user is signed in. An active and a disconnected session both count (with fast user switching the session of the other user is disconnected, its programs keep running). Administrators are not affected. |
| `TerminalServer` | Required. `Show`: the action only affects the own session or profile and is offered on a terminal server (Windows Server). `Hide`: it affects the whole device or all users and is hidden there. Use the same value on every entry of the same script. |
| `Disruptive` | Optional. `True` marks an action that closes a program, restarts the network adapters or restarts the device and can therefore end a meeting. Only the value `True` is valid. Use the same value on every entry of a script (`Test-Catalog.ps1` checks this). See [Hint before disruptive actions](#hint-before-disruptive-actions). |
| `Environment` | Optional. `TerminalServer`: the entry is offered only on a terminal server (Windows Server), never on a PC. Only for `User` actions with `TerminalServer` = `Show`. Without the element the entry is offered in both modes. Any other value is never offered. |
| `Part_Of` | Optional, only in `Detailed_Solution`. `Id` of the entry in `Quick_Solution` that starts the same script, for example `Q_Teams` at `D_Teams_Camera`. The list shows only that entry; the search still finds this one by its name and search words and shows it there under *Also for*. Both entries need the same script and the same rules (`Context`, `TerminalServer`, `Disruptive` and so on; `Test-Catalog.ps1` checks this). The `Id` stays valid, also in the policy `BlockedActions`. Of this entry the window shows only the `Name`; put an own `Explanation` or `Alerte_MSG` on the entry of `Quick_Solution`. To give an entry its own row with all its texts again, remove the element (`Test-Catalog.ps1` then prints a note). |
| `Post_Action` | `MailReport` (only for `System`) opens an e-mail to support with the report after a successful run; its subject starts with `[SelfX]` (for example `[SelfX] Device logs from <device>`). `MailSessionReport` (only for `User` with `Environment` = `TerminalServer`) does the same with the session report of the own account, see [Terminal server](#terminal-server-windows-server). |

Example:

```xml
<Action Id="D_Intune_RestartService">
    <Name>Restart Intune service</Name>
    <Buttons>Ok_Cancel</Buttons>
    <Explanation>You want to force a synchronization between your device and Intune.</Explanation>
    <Script>SelfX_Intune_RestartService.ps1</Script>
    <Context>System</Context>
    <TimeoutSeconds>300</TimeoutSeconds>
    <Category>Intune</Category>
    <Alerte_MSG>The Intune Management Extension service will be restarted.

Do you want to continue?</Alerte_MSG>
</Action>
```

**Security rules for `System` actions:**

- `Script` is only a file name (letters, digits, `_`, `-`, `.`), ends in `.ps1` and is in
  `Scripts_to_run`. The service rejects anything else.
- Users cannot pass paths, arguments or code to the service.
- Every signed-in user can start every `System` action. Therefore only add actions that are safe
  for every user.
- The script runs without a profile, without a desktop and without a command prompt. Exit code `0`
  means success. Output is logged.
- The service passes the identifier of the requesting user in `SELFX_CALLER_SID`. Use it only to
  send a result to that user, never to decide whether something is allowed.
- The service passes the run ID of the start in `SELFX_RUN_ID`; `Write-SelfXLog` puts it into every line of the
  script log by itself. Other `SELFX_*` variables of the service environment do not reach the script.

**Add a new action:** Give it a new `Id` and add the texts to the language files. Without a
translation, the English text appears. Classify it with `TerminalServer`; `Test-Catalog.ps1` fails
without it.

<a id="terminal-server"></a>
### Terminal server (Windows Server)

One package works on PCs and on terminal servers. SelfX takes the mode from Windows; there is no setting
for it, and nobody on the device can change it:

- Windows 11 (mode `Client`): a PC or notebook of one person. All actions are shown.
- Windows Server 2022 or 2025 with Desktop Experience (mode `TerminalServer`): a terminal server where
  several people work at the same time. Only actions and repairs with `TerminalServer` = `Show` are
  shown. They affect only the own session or profile. Actions with `Hide` affect the whole server or all
  users, such as a restart, Windows updates or the network adapters.

Windows Enterprise multi-session, Server Core and domain controllers are not supported: `Install.ps1`
stops there before it changes anything. If the product type of Windows cannot be read, SelfX works as on
a terminal server. An `Environment_Mode` element from an earlier build in `Tool_Config.xml` is ignored
(the service writes a note in its log). Intune cannot install apps on Windows Server; see
[Installation, Windows Server](Installation.md#windows-server-terminal-server).

On a terminal server the service also refuses every `System` action and repair that is not classified
`Show`, also for administrators (event 4008). Hiding them in the window is not enough, because the
window is not a security boundary. An action without a classification counts as `Hide`.

**Logs of the own session.** The system action *Collect the device logs and send them to the support by e-mail* (`SelfX_Device_CollectLogs.ps1`)
stays `Hide` on a terminal server and the service refuses it. Instead the user action *Collect the logs of your session and send them to the support by e-mail* (`SelfX_Device_CollectSessionLogs.ps1`, `Context` = `User`, `Environment` = `TerminalServer`) is offered
there; on a PC it is never shown. It runs with the rights of the user, does not call the service and builds one package
(`SessionLogs-<device>-<time>.zip`) from the data of the own account and session only: the own SelfX logs
(on a terminal server the folder `%LOCALAPPDATA%\SelfX\Logs` of the user; `ProgramData\SelfXService\Logs\Users\<SID>` is read only when that
folder has no log; all own logs of the last `DeviceLogs_Days` days; see [Place of the user log](#terminal-server-log-place)),
the system information of the session (without the rows of the class Server, also for an administrator), the name of
the server (in `Overview.txt` and in the file name), the Windows build, the session ID, the SelfX version and the mode.
It reads no logs of the machine, no event logs, no run logs and nothing of another account. Each log is opened once and
its owner is checked at the open file; a log that changed after the selection is left out with a note.
The privacy filter runs over every line, the newest logs first; the name of the server stays, and the filter has the
[limits described for the device logs](#privacy-filter-limits). Limits: 1 MB per log (the end of the file), 10 MB in
total, the 40 newest files, and the 30 seconds of the filter for the whole package. On a test PC the 30 seconds were reached after about 1 MB of log text (PowerShell 7 and Windows PowerShell 5.1, 40 logs with 10 MB): the newest three or four logs came complete, the older ones were cut. A log that the time limit
cuts ends with a fixed line; `Notes.txt` in the package says which limit was reached. The package is saved like the
other reports in `Downloads\<Report_Folder_Name>` of the user (with `DeviceLogs_Compress` = `False` as `.txt`);
own reports older than 14 days are deleted there. SelfX opens the e-mail to support; nothing is sent automatically.
The ticket does not carry the package; the user attaches the file to the e-mail of the report.
With the ticket on (`Ticket_Enabled`), this e-mail goes the way of a ticket: to the ticket address of the device
(`Ticket_Mail` or the address of its [assignment](#ticket-by-e-mail)) with its Cc, with the subject of a ticket
(`[<Ticket_Tag> Session logs] <server>`) and the fixed fields of a ticket (time, server, assignment, Windows build, SelfX version)
above the text. It carries no free text and no device information; the package holds the filtered data of the session.
With the ticket off, it goes to `Support_Mail` with its own subject, which starts with `[SelfX]` (for example `[SelfX] Session logs from <server>`).

The check of other signed-in sessions (`OtherSessions`, active or disconnected) works the same in both modes.

<a id="terminal-server-tray"></a>
**Status icon on a terminal server (`TerminalServer_Tray`).** The status icon is **off** on Windows Server by default:
the installer sets no Run entry `SelfXTray`, the window offers no setting for it and does not start it, and `SelfX_Tray.ps1`
ends at once when somebody starts it by hand. Reason: the icon is one more process in every session. With
`TerminalServer_Tray` = `On` in `Tool_Config.xml` (and `Show_Tray_Icon` = `True`) it behaves as on Windows 11: the Run entry starts
`SelfX.exe /tray` at sign-in, the notice after an update stays. `Off`, an empty value, a missing element or any other
text (`Yes`, `1`) counts as `Off`; `On` is read without regard to case. The setting is applied by `Install.ps1`: after a change install the package
again; a configuration-only package (`-ConfigOnly`) that changes it stops with an error and changes nothing. If the
mode cannot be read from Windows, SelfX works as on a terminal server, so the icon stays off. On a PC (mode `Client`) nothing changes. After an
update from an earlier version the Run entry of a terminal server is removed unless `TerminalServer_Tray` = `On`. An update ends
the running icons in all sessions; on a terminal server without `TerminalServer_Tray` = `On` they do not start again. The package
wizard asks for the setting in a package for Windows Server (*Status icon on the terminal server*, `Off` or `On`); do not edit
`Tool_Config.xml` in a finished package folder, because `Install.ps1` stops on any file that differs from the file list.
The memory values above (45 MB per user) come from the development PC. Values from a session host with several users were not
measured: not tested on a session host.

<a id="terminal-server-log-place"></a>
**Place of the user log.** The window, the status icon and the actions of the user write their log to a folder of the user. Which one depends on the mode:

| Mode | First place | Fallback |
|---|---|---|
| `Client` (PC) | `%ProgramData%\SelfXService\Logs\Users\<SID>` | `%LOCALAPPDATA%\SelfX\Logs` |
| `TerminalServer` | `%LOCALAPPDATA%\SelfX\Logs` | `%ProgramData%\SelfXService\Logs\Users\<SID>` |

On a terminal server the log lies in the profile, so a profile solution takes it along (see below). One function decides the order
(`Get-SelfXUserLogOrder`); the writer, the report of the logs of the session and the report of the device logs use it. A report reads the
second place only when the first has no log of the period. SelfX uses `%LOCALAPPDATA%\SelfX\Logs` only when it is a real folder (a
junction or symbolic link in the place of `SelfX` or `Logs` is rejected) and belongs to the user, the administrators or SYSTEM; the rights of the profile
keep other users out. Otherwise the other place is used, and when neither is usable nothing is logged. The service and every script
as SYSTEM never read, write or delete there: `Install.ps1`, `Uninstall.ps1` and `SelfXService.exe` do not touch `%LOCALAPPDATA%`
of a user (`Uninstall.ps1` leaves it, as before). At the start of SelfX the user deletes old files (`Log_Retention_Days`) in the folder
that is used and also at the other place of the table, for example logs that an earlier version wrote to `Logs\Users\<SID>` before an
update on a terminal server. The other place is cleaned only when it exists and passes the same checks as for writing; SelfX creates
nothing there and follows no link. `Uninstall.ps1 -RemoveLogs` deletes `Logs\Users` as before.

<a id="terminal-server-published"></a>
**Published applications (SelfX.exe as an application).** Not tested on a session host, so nothing here is
confirmed in a Citrix or RDS session. From the code: publish the installed launcher `%ProgramFiles%\SelfXService\App\SelfX.exe` without a parameter;
it starts the window (`/tray` is the status icon). Install SelfX on every session host that offers the application, with `Install.ps1` (the file check
and the service need the installation). With the default `TerminalServer_Tray` = `Off` a published application shows only the window and no
status icon. Check on a test host before you roll it out: that the window opens, that system actions work through the service, where the log goes
(`%LOCALAPPDATA%\SelfX\Logs` of the user) and what the profile solution does with it.

<a id="terminal-server-profiles"></a>
**Profile solutions (Citrix Profile Management, FSLogix).** SelfX does not synchronize anything itself. The log folder
`AppData\Local\SelfX\Logs` and the report folder `Downloads\<Report_Folder_Name>` (for example `SelfX-Berichte`) lie in the profile.
What the vendors document (checked on 2026-12-04, see the sources below):

- *Citrix Profile Management, file-based profile.* By default all folders of the profile are synchronized, and the default exclusion
  list does not contain `AppData\Local\SelfX` (it excludes single folders below `AppData\Local`, for example `Packages`, `Microsoft\Outlook`, and `AppData\LocalLow`).
  Nothing is needed then. Citrix says that the settings of the Group Policy templates (`.admx`) carry none of these defaults; you add
  them yourself, or you turn on the policy *Enable Default Exclusion List - directories*, which sets the default list of folders without typing it in. If your policy excludes `AppData\Local` or `AppData\Local\SelfX`, the logs stay on the host and are lost when a non-persistent host is reset. Then
  add the path `AppData\Local\SelfX\Logs` to the inclusion list *Directories to synchronize* (policy section *File system > Synchronization*; paths relative to the profile,
  Citrix describes it as the way to include subfolders of an excluded folder). Citrix documents the default lists for the file-based solution only; for the container-based
  solution of Citrix read its own pages and check the exclusion policies of your setup.
- *FSLogix profile container.* The container holds nearly all files and folders of the profile; the paths that FSLogix redirects or deletes at sign-out are listed by Microsoft and do not
  contain `AppData\Local\SelfX`. So the container takes the log folder along without any setting. Do not exclude the folder in `redirections.xml`. The same page says
  that the container can leave out well-known folders: the value 8 of `ExcludeCommonFolders` excludes the *Downloads* folder, and then `Downloads\SelfX-Berichte` is not kept either.
- *Reports.* The folder `Downloads\<Report_Folder_Name>` is an ordinary folder of the profile; folder redirection or an exclusion of *Downloads* in your profile solution moves or drops it.
  Reports are meant to be sent at once, and SelfX deletes its own reports older than 14 days there.

Sources: Citrix, *Default inclusions and exclusions* and *Include and exclude items* (Profile Management, docs.citrix.com/en-us/profile-management/current-release/configure/include-and-exclude-items);
Citrix, *Synchronization policy settings* and *Exclusions policy settings* (docs.citrix.com, Citrix Virtual Apps and Desktops, policy reference of Profile Management); Microsoft Learn, *Types of containers* (learn.microsoft.com/fslogix/concepts-container-types)
and *Custom profile redirections.xml* (learn.microsoft.com/fslogix/concepts-redirections-xml). Not tested on a session host: see the manual test in the pull request.

**Support address on a terminal server.** `TerminalServer_Support_Mail` in `Tool_Config.xml` is one
fixed e-mail address of the team that supports the terminal server. On Windows Server it is the support
e-mail, the recipient of the ticket and the address in the help window. The ticket routing
(`Ticket_Config.xml` and the address set for a device in the registry) is not used there: assignments,
group tags and categories describe the device of one person. The computer name of the server stays
in the ticket. If `TerminalServer_Support_Mail` is empty or not one plain address, `Support_Mail` and
`Ticket_Mail` are used, still without routing, and SelfX writes a warning to its log. The package wizard
asks for the address for a package for Windows Server; on Windows 11 the setting is ignored. Copilot Chat and the
[support agent](#support-agent) are not offered on a terminal server (see [Copilot Chat](#copilot-chat)).

**Remote help on a terminal server.** The tile *Remote Help* or *Quick Assist* in the tools and the remote help row of the
help window are hidden on Windows Server while `TerminalServer_RemoteHelp` is `Off` (default, also when it is missing or
invalid). Changed behaviour: until now the tile appeared on Windows Server together with the tools; after the update it is
hidden there until `TerminalServer_RemoteHelp` is `On` (an existing `Tool_Config.xml` without the value counts as `Off`).
With `On` they appear as on a PC, with the same rules (see [Remote support](#remote-support-remote-help-or-quick-assist)). If neither
Remote Help nor Quick Assist is installed on the server, `On` has no effect: nothing is shown, the user gets no message,
and SelfX writes one line to its log. Microsoft Learn lists neither Windows Server nor Remote Desktop Services or
Citrix sessions as supported platforms for Remote Help or Quick Assist (checked on 2026-11-30). The Store app Quick Assist
needs the Microsoft Edge WebView2 Runtime: it is built into Windows 11, on Windows Server it can be missing and must then be
installed (Microsoft Learn, *Use Quick Assist to help users* and the WebView2 documentation). Test it on a session host first.

**Device status and system information on a terminal server.** The device status describes the server,
not the place of work of the user. `TerminalServer_Health` decides who gets it:

- `Off` (default): no background checks, no page *Device status* and no status in the tray icon. The
  service answers `HEALTH` and `STATUS` with `UNAVAILABLE TerminalServer` for every caller.
- `AdminOnly`: the checks run as on a PC, but only administrators who started SelfX with elevated rights
  get the status. The service checks this itself.

Memory: the status icon runs in every user session. It loads WPF to draw the icon; measured on the development PC
it needs about 45 MB more private memory per signed-in user (37 MB with WinForms only, 82 MB with WPF and a drawn
icon). With `Show_Tray_Icon` = `False` no status icon starts. On a terminal server it does not start by default either: see the next block.

Normal users see in *System information*, in the ticket and in the text for Copilot only rows about their
account and session: user, UPN, time zone, proxy, network drives, Citrix Workspace and the time of the
collection. Rows about the server (name, hardware, Windows, management, addresses, connection check) are
shown to elevated administrators only. Among them is the row *VLAN ID* of *System information* and the
ticket; it appears when an active adapter carries a VLAN tag that Windows itself sets. A VLAN that the switch
port, 802.1X or a Wi-Fi network assigns is not visible on the PC and gives no row. The text for Copilot never
contains a VLAN ID. Normal users see only the letters of their network drives; the network paths and the check of
the file servers ([Network drives](#network-drives)) are shown to elevated administrators only. LAN, Wi-Fi, mobile
and VPN are not shown on a terminal server.
SelfX reads these values with the rights of the user, so hiding them keeps the view clear; it is not a
security boundary.

Classification of the bundled actions:

| Action (script) | Affects | `TerminalServer` |
|---|---|---|
| Teams, Word, Excel, Outlook, OneDrive (restart, cache, reset, add-in, AutoComplete) | own session and profile | `Show` |
| Edge, Chrome and Firefox cache | browser of the own session | `Show` |
| Device slow, bring windows back, Citrix Workspace restart | own session | `Show` |
| Office licence reset | own profile (test it on your session host first) | `Show` |
| Group policy update (`SelfX_Device_GpUpdate.ps1`) | policies of the signed-in user only: on Windows Server the script runs `gpupdate.exe /target:user /force`, never the computer part; on Windows 11 `gpupdate.exe /force` | `Show` |
| Password reset, security info (links) | browser of the user | `Show` |
| Collect the logs of your session and send them to the support by e-mail (`SelfX_Device_CollectSessionLogs.ps1`) | own account and session, only on a terminal server | `Show` |
| Keyboard types wrong characters (`SelfX_Keyboard_ResetLayout.ps1`) | language list and default input method of the own profile, see [Keyboard layout](#keyboard-layout) | `Show` |
| No sound (`SelfX_Audio_Restore.ps1`) | redirected audio of a remote session, not tested | `Hide` |
| Repeated sign-in prompts (`SelfX_Account_RepairSignIn.ps1`) | sign-in package of the own profile; not tested on a session host, see [Sign-in prompts](#sign-in-prompts) | `Hide` |
| Clear DNS cache (`SelfX_Device_ClearCache.ps1`) | DNS cache of the whole device | `Hide` |
| Microsoft Store reset (`SelfX_Poste_WSReset.ps1`) | Store is not available on servers | `Hide` |
| Print queue (`SelfX_Printer_ClearQueue.ps1`) | waiting print jobs of all users | `Hide` |
| Pages of the Settings app (microphone, camera, Bluetooth, scanner, monitor, Windows Hello) | settings of the device | `Hide` |
| Time sync, network adapters, disk check, Intune restart, Defender scan, device logs (the package of the device, `SelfX_Device_CollectLogs.ps1`) | whole device or all users | `Hide` |
| All repairs of the device status (Defender, updates, restart, apps, free up space) | whole device | `Hide` |


**Actions with a web address (`Context` = `Link`):** They open an address from
`Tool_Config.xml` in the web browser. Three actions are included:

| Action | Setting | Default |
|---|---|---|
| Forgot or expired password (`D_Account_PasswordReset`) | `Link_PasswordReset` | `https://passwordreset.microsoftonline.com/` |
| Manage sign-in methods (`D_Account_SecurityInfo`) | `Link_SecurityInfo` | `https://mysignins.microsoft.com/security-info` |
| Set up your out-of-office reply (`D_Outlook_OutOfOffice`) | `Link_OutOfOffice` | empty (not shown) |

- Replace the address if your company uses its own page.
- An empty value or `Off` hides the action.
- An address that does not start with `https://` is invalid. So is an address with a user name, a space, an invisible or formatting character (for example a no-break space or a zero-width
  space) or more than 2000 characters.
  The action is then not shown, and SelfX writes a warning to the log (the Id and the setting, not the value).
- The action runs in the user context; the service is not involved. The user confirms in the dialog first.
- The address comes only from the package. A wrong address or one that only looks like the right one (for example with a letter of
  another alphabet in the host name) leads users to sign in on a foreign page. Check every address with a second account before you
  deploy it.
- A policy cannot set these addresses: they come only from the package. To hide an action for good, enter its Id in the policy
  *Blocked actions* ([Policies](Policies.md)).
- Firewall and proxy: the browser of the user opens the page. Allow outgoing **TCP 443** to the server of the page (for
  `Link_OutOfOffice` the mail server or Exchange Online).

<a id="out-of-office"></a>
**Out-of-office reply (`Link_OutOfOffice`):** The page for automatic replies depends on where the mailboxes are, so the
setting is empty and the action is hidden until you enter an address. SelfX only opens the page. The user signs in there with the work
account and switches the reply on; SelfX sees neither the sign-in nor the text and uses no Graph, no token and no sign-in of its own.

- **Exchange Online:** Microsoft documents no fixed address for the page of automatic replies. Find your address like this: open Outlook
  on the web with a test account, choose *Settings* > *Accounts* > *Automatic replies* (in the classic version *Settings* > *Account* >
  *Automatic replies*, [Microsoft Support](https://support.microsoft.com/office/0c193ab0-b9e1-4058-84be-a5b014242290)) and copy the address from the address bar of the browser. Check it with a second
  account before you deploy it.
- **Own Exchange server:** Outlook on the web runs at `https://<server>/owa`
  ([Microsoft Learn](https://learn.microsoft.com/exchange/clients/outlook-on-the-web/outlook-on-the-web)). Take the address as above, or
  use the start page, for example `https://mail.example.com/owa/`. Then the user opens the automatic replies in the settings.
- In classic Outlook the user can also use *File* > *Automatic Replies*; the confirmation of the action says so.

<a id="settings-pages"></a>
### Pages of the Settings app (`Context` = `Settings`)

Some problems are solved by a switch in the Windows settings, for example when apps may not use the microphone. For these,
an action opens the right page of the Settings app and says in two or three sentences what to do there. SelfX changes nothing
itself and reads no state of the device. The user confirms first; then the page opens for the signed-in user. No script runs,
and the service is not involved. The result says "Page opened", never that the problem is solved.

| Action | Problem | Page (`Settings`) |
|---|---|---|
| `D_Device_Microphone` | The microphone does not work | `privacy-microphone` |
| `D_Device_Webcam` | The camera does not work in apps or the browser (the Teams camera keeps its own action) | `privacy-webcam` |
| `D_Device_Bluetooth` | A Bluetooth device does not connect | `bluetooth` |
| `D_Device_Scanner` | The scanner is missing or not found | `printers` |
| `D_Device_Monitor` | A second monitor is not detected | `display` |
| `D_Account_WindowsHello` | Forgot your PIN, or fingerprint or face does not work | `signinoptions` |

- `Settings` names one page of the fixed list above, exactly as written (case counts, no spaces). SelfX builds the address
  `ms-settings:<page>` in its code. The catalogue cannot name an address, a protocol, a parameter or a program. Any other value hides
  the action, and SelfX writes a warning to the user log. Every page is in the
  [ms-settings list of Microsoft Learn](https://learn.microsoft.com/windows/apps/develop/launch/launch-settings) for Windows 11.
- Not allowed with `Settings`: `Script`, `Link`, `TimeoutSeconds`, `OtherSessions`, `Disruptive`, `Post_Action` and `Environment`.
  `Test-Catalog.ps1` checks this.
- The list is separate from the page of the device status (`windowsupdate-action`, [Repairs](#repairs)).
- All six actions are `TerminalServer` = `Hide`.
- To hide one of them, put its Id into the policy `BlockedActions` ([Policies](Policies.md)). There is no setting of its own.
- PIN of Windows Hello: Windows asks the user to sign in and to confirm a second time. Whether the user can reset the PIN depends on
  the settings of the company ([PIN reset](https://learn.microsoft.com/windows/security/identity-protection/hello-for-business/pin-reset)).
  SelfX does not see or delete anything.

**Pages blocked by the company (`SettingsPageVisibility`):** A company can hide pages of the Settings app with the policy
*Settings Page Visibility* (group policy) or *Page Visibility List* (Intune). Windows then shows the start page of the Settings app
instead ([Microsoft Learn](https://learn.microsoft.com/windows/configuration/settings/page-visibility)). SelfX does not read this
policy. Instead, the result tells the user: "If the page is missing, your IT has blocked it: Help and support." If your company blocks one of these pages, also
block the action with `BlockedActions`.

**Older versions:** A version of SelfX before this change does not know `Context` = `Settings`. With the new catalogue, its window shows
the actions, but "Start" does nothing. The package wizard writes the code version of the package as `MinCodeVersion` into a configuration
package. `Install.ps1 -ConfigOnly` refuses such a package on a device whose installed code has a lower version number than the package.
Do not copy the catalogue to older devices by hand.

Bundled scripts for `System` actions:

| Script | Purpose |
|---|---|
| `SelfX_Intune_RestartService.ps1` | Restart the Intune Management Extension service |
| `SelfX_Device_AirePlaneMode.ps1` | Restart the physical network adapters that are connected or disconnected (cable and Wi-Fi; not disabled, VPN or Hyper-V adapters) and wait until those that were connected are connected again |
| `SelfX_Device_SyncTime.ps1` | Synchronize the clock with the time source (the time configuration stays unchanged) |
| `SelfX_OneDrive_CHKDSK.ps1` | Schedule a disk check for the system drive at the next restart |
| `SelfX_Device_CollectLogs.ps1` | Collect device logs and open an e-mail with the report |
| `SelfX_Printer_ClearQueue.ps1` | Clear a stuck print queue, see [Print queue](#print-queue) |

<a id="print-queue"></a>
### Print queue

The action *The printer does not print or a print job is stuck* (`D_Device_PrinterQueue`, `SelfX_Printer_ClearQueue.ps1`) uses the way that
[Microsoft describes](https://learn.microsoft.com/troubleshoot/windows-server/printing/printer-not-responding): stop the service
`Spooler`, delete the waiting jobs, start the service again.

- **What is lost:** all waiting print jobs of the device, also those of other users. The confirmation says so. A normal user cannot start
  the action while another user is signed in (`OtherSessions` = `Block`, active or disconnected session). Administrators can, and jobs
  of users who have signed out can still be waiting.
- **What is deleted:** only `*.SPL` and `*.SHD` directly in `%SystemRoot%\System32\spool\PRINTERS`, only while the service is stopped.
  SelfX treats this folder as if users could create files in it. The files are therefore deleted by `SelfXService.exe /cleanspool`: it has no path
  argument, opens the folder once, refuses a link in the path and deletes every file through its handle. Sub folders, links and other
  files stay. No job file is read.
- **Another spool folder:** when `DefaultSpoolDirectory` or the `SpoolDirectory` of a printer names another folder, SelfX deletes nothing
  and only restarts the service. The result says so.
- **Service disabled or missing:** SelfX changes nothing. It never changes the start type and never starts a disabled service.
- **Service stopped but not disabled:** SelfX deletes the waiting jobs and starts the service.
- **A stop that hangs:** SelfX waits 60 seconds, deletes nothing and reports a failure. It never ends `spoolsv.exe` by force.
- **A held file:** a program that holds a job file or the folder with a special lock (oplock) can make the deletion wait. SelfX ends its
  delete helper after 75 seconds, starts the service again and reports exit code 21; some jobs may be left.
- **Services that depend on the spooler** are stopped with it and started again when they were running. They have 60 seconds together; when
  this time is over, SelfX starts no further one, writes that to the log and reports exit code 22.
- **Interrupted between stop and start:** when the SelfX service is stopped in this moment or the action is ended by its time limit, the print service
  can stay stopped. Restart the device or run the action again.
- **Not solved by it:** paper jam, empty toner, an unreachable printer, jobs on the print server.
- **Log:** `%ProgramData%\SelfXService\Logs\SelfX_Printer_ClearQueue_<date>.log` has the state of the service before and after and the number of
  deleted files, no names of documents, printers, servers, users or files.
- **Block the action:** enter `D_Device_PrinterQueue` in the policy *Blocked actions* ([Policies](Policies.md)). It then applies to
  administrators too.

| Exit code | Meaning |
|---|---|
| 0 | queue cleared, the service runs |
| 10, 11 | service disabled (10) or not installed (11), nothing changed |
| 12 | another spool folder (or it cannot be read): service restarted, jobs not deleted |
| 20 | service did not stop in time, or a running service that depends on it is disabled and could not be started again; nothing deleted, the service runs |
| 21 | jobs not or not all deleted (for example a file in use), the service runs |
| 22 | the service or a service that depends on it does not run: restart the device. The window names only the print service; the log shows whether it runs (`Spooler after: Running`) and only a dependent service is missing |

The device status has no check of the print service. If you add one (`<Service Name="Spooler" Expected="Running" />`), you can use the
script as its repair; the example is in `Health_Config.xml`. It is never part of *Fix all problems*.

<a id="sign-in-prompts"></a>
### Sign-in prompts

The action *Teams, Outlook or OneDrive keep asking you to sign in* (`D_Account_SignInPrompts`, `SelfX_Account_RepairSignIn.ps1`,
`Context` = `User`) helps when Microsoft programs ask for the work account again and again. It runs with the rights of the user, without
the service. It follows the order that Microsoft recommends:

1. **Check:** SelfX reads from `dsregcmd /status` whether Windows has a sign-in token for the user (primary refresh token) and when it was
   renewed.
2. **Lock and unlock:** when the token is missing or older than four hours, SelfX changes nothing and asks the user to lock the PC with an
   internet connection, wait one minute and unlock it. Windows renews the token then
   ([Microsoft Learn](https://learn.microsoft.com/entra/identity/devices/troubleshoot-primary-refresh-token)).
3. **Repair:** when the token is fresh, or when the user starts the solution again after one minute to 12 hours, SelfX registers the sign-in package
   `Microsoft.AAD.BrokerPlugin` of Windows again for this user
   ([Microsoft Support, error 1001](https://support.microsoft.com/topic/6f63238d-d83c-437c-a929-de72fe819793)). When the package is
   missing or damaged, SelfX does this at the first start.

- **Shown only on joined devices:** the catalogue entry has `<Requires>EntraJoined</Requires>`. The window shows it only on a device that is
  joined to Microsoft Entra ID, also hybrid joined. A device with only an added work account does not count. When Windows does not tell the
  state, the action stays visible and the script checks again. The other value of `Requires` is `DomainJoined`.
- **What stays:** files, passwords, Windows Hello (PIN, passkeys) and the registration of the device. An open sign-in window closes.
- **What is saved:** only the time of the request to lock the PC (`HKCU\Software\SelfX`, `SignInLockHintUtc`). A repair removes it.
- **Log:** the user log has the state and the age of the token and the state of the package. No account, no tenant, no output of `dsregcmd`.
- **Block the action:** enter `D_Account_SignInPrompts` in the policy *Blocked actions* ([Policies](Policies.md)).

| Exit code | Meaning |
|---|---|
| 0 | sign-in package registered again, the token is fresh |
| 1 | failed, the log names the type of the error |
| 3 | the device is not joined to Microsoft Entra ID, nothing changed |
| 10 | the user is asked to lock and unlock the PC first, nothing changed |
| 11 | sign-in package registered again, but the token was still missing, old or of unknown age. If the prompts go on, check the account and the device in Microsoft Entra ID (for example a disabled or deleted device) |

<a id="keyboard-layout"></a>
### Keyboard layout

The action *The keyboard types wrong characters* (`D_Device_KeyboardLayout`, `SelfX_Keyboard_ResetLayout.ps1`, `Context` = `User`) sets the
keyboard of the signed-in user back to the layout of the Windows display language, for example after Windows+Space or Alt+Shift switched
a German keyboard to English (United States) and Y and Z are swapped. It runs with the rights of the user, without the service, and changes
only the own profile (`HKCU`). That is why it is offered on a terminal server too (`TerminalServer` = `Show`).

- **Language:** the display language of the user as it is active now (`GetUserDefaultUILanguage`), never the region or the regional
  format. When a new display language is chosen but takes effect only at the next sign-in, SelfX changes nothing.
- **Target layout:** the first layout of the first entry of the language list that belongs to the display language, whatever keyboard
  it is. German (Switzerland) therefore stays German (Switzerland), and English with a German keyboard keeps the German keyboard. A user
  who has only the US keyboard in the German entry keeps it too. Without such an entry, SelfX takes the default layout of the language from a fixed table
  ([Microsoft Learn: default input profiles](https://learn.microsoft.com/windows-hardware/manufacture/desktop/default-input-locales-for-windows-language-packs)).
  Only layout IDs of the form `0407:00000407` are used. Input method editors (Japanese, Korean, Chinese, Vietnamese) are not set; the
  result then says that SelfX found no layout.
- **What changes:** the language moves to the first place of the language list, the target layout to the first place of its layouts, and
  a default input method of the user (`Set-WinDefaultInputMethodOverride`) that differs is set to it. Layouts of other languages stay
  installed. When the language is already first with the target layout first, SelfX changes nothing (also for a layout of the table).
  When a step fails, SelfX sets the list and the default input method from before again.
- **Module International:** SelfX loads it from the system folder only. Because it loads one of its parts by name, the script first sets
  the module path of its own process to the folders of PowerShell 7 and Windows. Afterwards every command it uses must be the cmdlet of
  Windows; otherwise SelfX reads and changes nothing (exit code 1). The window checks the same before it reads the language list.
- **Running session:** after the script the window makes the layout the active one of the session (`LoadKeyboardLayout` with
  `KLF_ACTIVATE` and `KLF_REORDER`, the way that Windows documents for the program in front). This happens only while the SelfX window is
  in front, while all windows share one input method and only for a layout whose language and keyboard have the same ID
  (`0407:00000407`, for example German, English (United States), French; not German (Austria) `0C07:00000407`, Spanish `0C0A:0000040A` or
  Dutch with US International). A substitute layout of the user (`HKCU\Keyboard Layout\Substitutes`) does not count as switched. When the
  session did not take the layout, the result says that the setting is changed and that Windows+Space switches the keyboard. When Windows
  applies the new setting then was not checked on a device. A program that was already open may take the new layout only after the user
  switches to its window.
- **Set by the IT:** when the policy *Hide the select language group options* (`HideLanguageSelection`, Globalization.admx, group
  policy or Intune `ADMX_Globalization`) is on, or when Windows refuses the change, SelfX changes nothing and says "Your IT has set this."
  Microsoft describes the policy as a user policy (`HKCU`); SelfX reads the same value below `HKLM` too. The policy only hides options and
  does not stop programs; SelfX takes it as a sign that the IT sets the language. Windows has no policy that locks the keyboard list itself. A script of the company that sets the list
  again later (for example an Intune remediation) is not recognized and overwrites the change.
- **Log:** the user log has the language tags and layout IDs before and after. No typed text, no window title.
- **Block the action:** enter `D_Device_KeyboardLayout` in the policy *Blocked actions* ([Policies](Policies.md)).

| Exit code | Meaning |
|---|---|
| 0 | changed |
| 3 | already set; the window may still activate the layout in the session (the result is then a success) |
| 10 | set by the IT (policy or refused change), nothing changed |
| 11 | no display language or no layout that can be set, nothing changed |
| 1 | failure; the settings from before are set again where possible (otherwise the user log says so) |

<a id="disturb-hint"></a>
### Hint before disruptive actions

Some actions can end a meeting or a presentation: they close Teams, Word, Excel or Outlook, restart the network
adapters, or (as a repair of the device status) restart the device. These actions carry `<Disruptive>True</Disruptive>`
in `Issues_List.xml`; the restart repair always has the hint.

Before the confirmation SelfX reads the state of the own Windows session of the user
(`SHQueryUserNotificationState`). It adds the sentence *You appear to be in a meeting or presentation. This action can
interrupt it.* to the confirmation when Windows reports one of these states:

- presentation settings are on (for example after `presentationsettings.exe`),
- a program runs in full screen,
- quiet time.

This is a hint only. Nothing is switched off, blocked or sent to the service, other sessions are not looked at, no
program name is read, and the log names only the action Id. Windows has no documented query for *Do not disturb*, for a
screen share in Teams or for a microphone or camera in use; such a meeting is not recognised unless Windows reports one of
the three states. If the state cannot be read, the confirmation is shown without the hint. `Disturb_Warning` = `False` in
`Tool_Config.xml` switches the hint off.

### Own scripts of the company

Own scripts for actions (`Scripts_to_run`) and own check scripts (`HealthChecks`) are
configuration of your company. You put them into `Sources\Scripts_to_run` or `Sources\HealthChecks`
of the package; the package build lists them in `SelfX.Config.json` and installs them into
`%ProgramFiles%\SelfXService\Config\Scripts_to_run` or `Config\HealthChecks`.

- An own script runs only when the catalog (`Issues_List.xml`) or `Health_Config.xml` names it
  **and** `SelfX.Config.json` lists it with the SHA256 that the file has now. This holds also with
  `Service_FileCheck` = `Audit`. A script without an entry, a changed script and a script behind a
  link are not started.
- A script of the project with the same name always wins (`App\Scripts_to_run`); an own script cannot
  replace it. Give your scripts names of your own (for example with the prefix of your company).
- An own script is in another folder than the helpers of SelfX. Load them from the code folder:

  ```powershell
  $SelfXApp = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'App'
  $SelfXLogScript = Join-Path $SelfXApp 'SelfXLog.ps1'
  if (Test-Path -LiteralPath $SelfXLogScript) { . $SelfXLogScript; Initialize-SelfXLog -Component ([IO.Path]::GetFileNameWithoutExtension($PSCommandPath)) }
  ```


## User interface

The window is built for users without technical knowledge. You can resize it (at least 640 × 480).
SelfX stores size, position, design, language and the status icon setting for each user separately.
Only one window runs per user.

**The design:**

- Calmer look with larger spacing, rounded cards and large buttons.
- A three-step hint under the title: "Select problem – Confirm – Done".
- Status marks with a symbol, not only with color.
- A light and a dark design. `Tool_Theme` sets the default. With `Show_Theme_Button` = `True`, every
  user can choose *Automatic*, *Dark* or *Light*; with `False` only `Tool_Theme` applies.
- Two accents, *Pink* (default) and *Blue*. `Ui_Accent` sets the default, every user can choose under *Settings*. With *Blue* the
  dark design uses night blue areas. A company color (`Brand_Accent_Color`, `Tool_Color`) keeps coloring the window; the choice of
  the user then colors only the status icon and the window icon.
- Own app icon for the window, the taskbar and the shortcuts. The delivered icon (`Repair.ico`) is a pink tile with a white wrench;
  in the window (title bar, Alt+Tab) SelfX shows the wrench in the accent instead, like the status icon. An icon of your own company
  replaces both and does not change with the accent.

**Parts of the window:**

- **Navigation (left):** *Troubleshooting*, *Device status* (with a counter for problems and warnings),
  *System information*, the company logo and at the bottom *Send logs to support*.
- **Troubleshooting:** search, categories and one card per action. An info symbol explains the action.
  If an action runs through the service, the card shows a shield. While an action runs, its button is
  locked. The result appears in the message bar and is logged.
- **Device status:** one card per check, problems first. See [Device status](#device-status).
- **System information:** one card per area (device, Windows, user and management, network, report).
  A double-click copies a value. The last values appear immediately and are refreshed in the background.
  Export as TXT, HTML, CSV or JSON.
- **Navigation, at the bottom:** *Help and support* and *Settings* (language, design, status icon; *About SelfX Service*), each with
  a symbol and a word. The title bar has only the window buttons of Windows.
- **Help dialog:** *Create a ticket* first and highlighted (when the ticket is on). Below it a quiet line for remote
  help (*Open Remote Help* or *Open Quick Assist*, only when the tile is shown), then Copilot Chat, then the contacts you
  entered as quiet rows (hours, phone, e-mail, support agent, website), *Problems with SelfX itself* and *Provided by*.
  Empty values are not shown. Without any contact the dialog asks the user to contact the IT department.

## Remote support: Remote Help or Quick Assist

The remote support tile in the tools starts **Remote Help** if it is installed. Otherwise it starts
Quick Assist. If Remote Help is present, SelfX does not offer Quick Assist. This gives the company
one uniform standard.

The help window offers the same tool as a quiet line below *Create a ticket* (*Open Remote Help* or
*Open Quick Assist*). The line follows the tile: same tool, same start, shown only when the tile is shown
(`Show_SystemInfo_Intune_Actions`, and on a terminal server `TerminalServer_RemoteHelp`).

- **Detection:** SelfX checks whether `%ProgramFiles%\Remote Help\RemoteHelp.exe` exists as a normal
  file (not a link) with a valid signature from "Microsoft Corporation". A file without a valid
  signature counts as not installed. The check runs when the window starts.
- **Deployment:** Remote Help is an Intune add-on with its own license. Deploy it as a Win32 app with
  the install command `remotehelpinstaller.exe /quiet acceptTerms=1`. SelfX cannot check whether a
  user is licensed. The rule is: app installed = Remote Help.
- **Quick Assist:** SelfX starts `quickassist.exe` from the System32 folder if it exists, otherwise the
  address `ms-quick-assist:`, which opens the Microsoft Store app *Quick Assist* (package
  `MicrosoftCorporationII.QuickAssist`). On Windows 11 the tile is shown even if Quick Assist is not installed.
  On a terminal server Quick Assist counts only when the file or the Store app of Microsoft is installed for the user.
- **Start:** only the checked Remote Help file or Quick Assist, in the context of the signed-in user, without
  arguments. No setting names a program or a path.
- **Limit:** SelfX controls only its own tile. Block Quick Assist itself through your policies (for
  example Intune, AppLocker or App Control).
- On Windows 11 there is no setting for this. On a terminal server see `TerminalServer_RemoteHelp`.

<a id="status-icon"></a>
## Status icon

The SelfX icon in the notification area is a wrench in the accent (*Pink* or *Blue*: the choice of the user, else `Ui_Accent`)
with a ring that shows the state in color **and** shape:

| State | Ring |
|---|---|
| OK | green, closed |
| To do soon (warnings only) | yellow, open at the top |
| Problem | red, with a dot that stands free in the ring |
| No result yet | grey, dashed |
| Terminal server without the device status | no ring, only the wrench |

The wrench is lighter on a dark taskbar and darker on a light one (Windows mode in *Settings > Personalization > Colors*). Company
colors and `Brand_Icon` never change the icon: its shapes and colors are code (`SelfX_Styles.xaml`). A new accent chosen in SelfX
shows at once. The tooltip names the state and the number of problems and warnings.

When a check changes to *Error*, a Windows notification appears once. A click opens the device status.
The right-click menu opens SelfX, checks the status, sends logs or hides the icon.

The icon of the window (title bar, Alt+Tab) is the same wrench without a ring, drawn from the same source at 16 to 256 pixels.
It follows the accent while the window is open. The wrench in the title bar has the tone with the higher contrast against the background of
the title bar (the design of the window or `Brand_TitleBar_Color`); Alt+Tab keeps the tone of the taskbar. In the high contrast mode the
wrench and the title text have the text color of the Windows title bar. The taskbar button (running and pinned), the shortcuts, Apps &
Features and `SelfX.exe` show the default icon `Repair.ico`, the pink tile with the white wrench. Known limit: with the accent *Blue* the
taskbar button stays pink, because Windows shows the icon of the program for it, not the icon of the window.

| Setting in `Tool_Config.xml` | Default | Meaning |
|---|---|---|
| `Show_Tray_Icon` | `True` | The icon starts at every sign-in. `False` removes this start. |
| `TerminalServer_Tray` | `Off` | Windows Server only: the icon starts only with `On`. Both settings must allow it. See [Status icon on a terminal server](#terminal-server-tray). |
| `Tray_Notifications` | `True` | Notification on an error. `False` switches them off for everyone. |
| `Tray_Poll_Seconds` | `60` | How often the icon reads the cache (15 to 3600). It runs no check itself. |
| `Tray_Pin_Icon` | `True` | Windows 11 hides new icons in the overflow (arrow). `True` keeps the icon permanently next to the clock (the entry *SelfX Service*, found by the fixed GUID of the icon). A user can switch this off with `HKCU\Software\SelfX\TrayPin = 0`. |

**Per user:** Each user can switch notifications off (`HKCU\Software\SelfX\TrayNotifications`) and hide
the icon (`HKCU\Software\SelfX\TrayIcon`). Problems are still remembered. Replies to the user's own
actions always appear.

**Notice after an update:** An update ends an open SelfX window and does not open it again. The icon stores the
version it last saw per user (`HKCU\Software\SelfX\LastSeenVersion`, plain text, written by the icon). When the
installed version is another one, it shows one notification, *SelfX Service was updated. Open it again if you need it.*,
about 25 seconds after it started, and never opens the window by itself. It shows nothing on the first start with nothing
stored (a new installation for a user who never used SelfX, or the first start of a version that knows this value). The
uninstaller keeps the settings of the users, so after an uninstall and a new installation of a newer version the notice comes.
An older version than the stored one (an older package, or the version of before that a failed update put back) is no update:
no notice, the version is remembered. Versions are compared as numbers; a value with other characters counts as another version.
It shows nothing when `Tray_Notifications` is `False` or the user switched notifications off; the version is remembered in
both cases. With the icon hidden (`TrayIcon` = `0`) the icon ends at once and remembers nothing, so the notice comes late
when the user shows the icon again. The value decides about this one
notification only. The text is `Tray_Updated_Text` in the language files and can be changed with a text override.

The icon needs no administrator rights. It only reads the service cache. When Intune installs or
updates SelfX, the new version starts in every signed-in session.

## Device status

The *Device status* page shows the result of the health checks. It reads the cache of the background
check. The button for checking again starts a new check.

| Status | Meaning |
|---|---|
| **OK** (green) | Everything matches. |
| **Pending** (yellow) | An action is open, for example updates. This is a warning, not an error. |
| **Error** (red) | The check failed. |
| **Unknown** (grey) | Data is missing or the source is not available. This is **not** a passed check. |

Set `Sources\Health_Config.xml` before packaging. Users cannot change it.

**The checks:**

| Check | What is checked |
|---|---|
| IME | Is the service `IntuneManagementExtension` running? If it is missing or stopped, that is an error. |
| Defender | Service, antivirus and real-time protection active, signatures at most 7 days old. A third-party antivirus can cause an error here. |
| Compliance | Intune evaluates compliance in the cloud. With `<Compliance Script="Check-Compliance.ps1" />` SelfX checks the local criteria of a typical policy: registration, BitLocker, Secure Boot, TPM, firewall, Defender and optionally a minimum Windows version. Align `$Require` in the script with your policy. The company portal remains authoritative. |
| Applications | The Win32 apps from the Intune report. A failed installation shows the error code. An app that is not installed yet and whose download has not continued for `StalledMinutes` (default 120) is an error *download stalled since ...*. Excluded apps are not checked. The row reaches every user and the Intune cache also holds the apps of other users, so it names only apps of the device and apps that you name with `<Application Id="..." Name="..."/>`; every other app of a user account is counted as *App of a user account* (with its error code) and is not offered for the retry of one app. |
| Disks | Each fixed drive is an error if it is 90 % used **or** has less than 20 GB free. Both values are adjustable. |
| BitLocker | Every system drive and every fixed data drive must be encrypted and protected. Keys are not collected. |
| Secure Boot certificates | Has Windows replaced the Secure Boot certificates of 2011 (expired between June and October 2026) with those of 2023? Not yet, or with an error = *Pending*. Read only, no repair. See [Secure Boot certificates](#secure-boot-certificates-secureboot). |
| Pending restart | Error when Windows requires a restart. The detail names the cause. |
| Updates to install | Checks only the local Windows Update cache, without a scan and without download. Open updates lead to *Pending*. If the installation of an open update failed at least twice in the last 30 days since its last success, the row also names its KB number (without one, the title), the error code, the number of attempts and the time of the last one. This comes from the local update history. The status stays *Pending*, because Windows Update tries again by itself. |
| Additional services | A service with the expected state (`Running` or `Stopped`). |
| Script checks | Exit code `0` = OK, `1` = error. Anything else is also an error. |

**Switching a check off (`IME`, `Defender`, `BitLocker`, `SecureBoot`):** Not every check fits every organization. Devices before the
Intune Management Extension is installed, devices with the antivirus of another vendor (Defender then runs passive or off) or
without a BitLocker requirement would always show an error. Switch such a check off:

```xml
<IME Enabled="false" />
<Defender Enabled="true" />
<BitLocker Enabled="false" />
<SecureBoot Enabled="true" />
```

| Attribute | Default | Meaning |
|---|---|---|
| `Enabled` | `true` | `false` switches the check off: no row on the *Device status* page, no repair button, the status icon does not count it, the field stays empty in the inventory file, and the type is missing in the line of `Detect-SelfXHealth.ps1` (= not checked). A missing element or attribute = `true`. Any other value than exactly `true` or `false`, or the element more than once, keeps the check on and writes a warning to the log of the check (a wrong value never hides a check). |

`Check-Compliance.ps1` checks the enrollment, BitLocker and Defender itself: when you switch these rows off, adjust `$Require`
there as well, otherwise the compliance row stays *Pending*. The button *Update virus signatures* appears on the compliance row
only when `Check-Compliance.ps1` reports outdated signatures (`Causes="Signatures"` in its `Remediation`). For every other cause
(not enrolled, BitLocker, Secure Boot, TPM, firewall, Defender, old Windows) the card shows what to do (open the Company Portal)
and has no button, because the signature update does not fix these causes. If outdated signatures are one cause among several, the
button stays and the card adds *I cannot fix the other points myself.*

The causes reach the window through one extra line of the script output: `SELFX-CAUSES: <ids>`. The ids are comma-separated, without
spaces, in the fixed order `Enrollment`, `BitLocker`, `SecureBoot`, `Tpm`, `Firewall`, `Defender`, `Signatures`, `OsVersion`,
`Unreadable` (`Unreadable` = a criterion could not be read). The line comes before the result line (`Not met: ...`), which stays
the last line and is the text of the card. A line with an unknown or duplicate id counts as no causes. A script of your own for the
company rules must write this line; otherwise the button stays away as long as the `Remediation` has `Causes`. Without the attribute
`Causes` the repair is offered for every cause. The ids only decide whether the window shows the button: they grant nothing, and the
service does not know them.

The package wizard asks for the three switches (default yes; for a Windows Server package the Intune service is no by default). If
you build with the wizard, set the switches there: the wizard overwrites the values of the file, and an answer file without the
answer uses the default. A changed configuration shows on the device with the next background check (`IntervalMinutes`): until then
the status icon and the window show the old rows, and a full check within 60 seconds of the last one returns the cached result.

**Texts on the status cards:** the service writes a technical English detail for every row (status cache, log, support
page, Intune detection). The window and the tray notice show a sentence in the language of the user instead (texts
`HealthText_*` in the language files, section `SystemInfo`). Technical raw values (for example the BitLocker state)
stay in *System information*, in the support page and in the log. A value that SelfX does not know gives a neutral
sentence for the status. The text of a script check of your own (`Script`, `Compliance`) is shown as the script wrote
it (at most 400 characters), so write it for the user. The service marks the last output line of such a script in the status
cache (field `DetailSource` = `Script`); only a marked text is shown. A text with an absolute path (a drive such as `D:\`
or a UNC path), the error messages of SelfX itself and of .NET, and the exit code are not shown; the card shows the
neutral sentence instead. A status cache written before this field existed has no mark; until the next check the card
shows the neutral sentence.

**Example `Health_Config.xml`:**

```xml
<HealthConfig>
  <IME Enabled="true" />
  <Defender Enabled="true" />
  <BitLocker Enabled="true" />
  <SecureBoot Enabled="true" />
  <Disk UsedPercentError="90" MinimumFreeGB="20" />
  <Updates MaxSearchAgeDays="14" />
  <SearchIndex Enabled="true" MemoryThresholdGB="4" CooldownHours="72" MinimumFreeGB="2" />
  <Applications StalledMinutes="120">
    <Exclude Name="Test application*" />
    <Application Name="Business client" Script="Check-BusinessClient.ps1" TimeoutSeconds="15" />
  </Applications>
  <Services>
    <Service Name="Spooler" Expected="Running" />
  </Services>
  <Compliance Script="Check-Compliance.ps1" TimeoutSeconds="30" />
  <CustomChecks>
    <Check Name="Local support data" Script="Check-SupportData.ps1" TimeoutSeconds="10" />
  </CustomChecks>
</HealthConfig>
```

<a id="secure-boot-certificates-secureboot"></a>
**Secure Boot certificates (`SecureBoot`):** The Secure Boot certificates of 2011 expired between June and October 2026.
A device without the certificates of 2023 still starts and still gets Windows updates, but it gets no new protection for the
start of Windows. The row shows what Windows itself reports in
`HKLM\SYSTEM\CurrentControlSet\Control\SecureBoot\Servicing`:

| `UEFICA2023Status` | `UEFICA2023Error` | Row |
|---|---|---|
| `Updated` | any | *OK* |
| `InProgress` | missing or `0` | *Pending*: Windows is renewing the certificates, a restart may be needed |
| `NotStarted` | missing or `0` | *Pending*: the certificates are out of date, the user tells the support |
| `NotStarted` or `InProgress` | not `0` | *Pending*: the renewal reported an error. Windows tries again; the user restarts the device and tells the support when the message stays. *System information* shows the error code and the event ID (`ErrorEvent`) for the *System* event log |
| missing or another value | any | *Unknown* |

There is no row while Secure Boot is off or not supported; the row *Compliance* names that. The check only reads. SelfX offers no
repair, because the renewal writes to the firmware of the device: plan it with Intune, group policy or a firmware update of the
manufacturer. Microsoft describes the values and the ways in
[Registry key updates for Secure Boot](https://support.microsoft.com/en-us/servicing/os/secure-boot/2025/09/registry-key-updates-for-secure-boot-windows-devices-with-it-managed-updates)
and [Update Secure Boot certificates](https://learn.microsoft.com/troubleshoot/windows-client/windows-security/update-secure-boot-certificates).
When the host manages the certificates of virtual machines, switch the row off there with `<SecureBoot Enabled="false" />`
or with the policy `Health_SecureBoot` ([Policies](Policies.md)).

**Windows search (`SearchIndex`):** The row appears only on Windows 11 clients (build 26200 or later). On
servers, without the service `WSearch` or with it disabled there is no row. A stopped service gives
*Unknown*: the check never starts or stops `WSearch`. The check only reads. The library `App\Search\SelfXSearch.dll`
reads the state of the catalog `SystemIndex` through the documented Windows Search interface. Only the repair
(below) changes the index.

```xml
<SearchIndex Enabled="true" MemoryThresholdGB="4" CooldownHours="72" MinimumFreeGB="2" />
```

| Attribute | Default | Meaning |
|---|---|---|
| `Enabled` | `true` | `false` switches the row off. Any other value than `true` or `false` makes the settings invalid. |
| `MemoryThresholdGB` | `4` | 1 to 64. Private bytes of `SearchIndexer.exe` from which the row is an error while the catalog is idle. |
| `CooldownHours` | `72` | 24 to 720. Time after a repair in which a new repair is blocked. |
| `MinimumFreeGB` | `2` | 1 to 100. Free space on the drive of `%ProgramData%` that a repair needs. |

An invalid value gives the row *Unknown* ("The settings ... are not valid") and no repair is offered.

| Status | When |
|---|---|
| **OK** | The catalog is idle, or busy without a recent repair, and the memory is below the limit. |
| **Pending** | The catalog is building its index (state 1 to 5) and the memory is high, or the last repair of SelfX is within `CooldownHours` and the catalog is still being rebuilt (state 2 or 3). SelfX waits. |
| **Error** | The catalog is idle and the memory is at or above the limit. |
| **Unknown** | The service is not running, the state or the memory cannot be read, the library is missing, or the settings are invalid. |

**A repair that is blocked at the moment:** If a repair is assigned to a row, its button stays visible. When
the repair is not possible right now, the button is disabled and the reason is shown below the text. The
reasons are a fixed list: the index is busy, the device runs on battery, the last repair is within
`CooldownHours`, there is too little free space, or the state of the catalog is not available. The time of
the last repair is the value `LastResetUtc` in `HKLM\SOFTWARE\SelfX\SearchIndex` (only the repair writes
it; an invalid value or one in the future counts as cooldown). This is a general field `FixBlocked` of a row
(with `FixBlockedUntil` for the cooldown). A blocked repair and the repair of the Windows search are never
part of *Fix all problems*.

**Repair "Rebuild search":** The bundled `Health_Config.xml` assigns `SelfX_Search_ResetIndex.ps1` to the row
(`When="NotOK"`, `TimeoutSeconds="240"`, `OtherSessions="Block"`, `TerminalServer="Hide"`). The user confirms a
text of its own (files and mails stay, the search is incomplete for a while, it can take a few hours); Enter does
not confirm, Escape cancels. The service runs the script as SYSTEM without parameters. The script checks every
requirement again itself with the same functions as the row and changes nothing when one is not met: Windows 11
client, `Enabled`, `WSearch` present, not disabled and running, memory at or above `MemoryThresholdGB`, library
present with the right SHA256, catalog idle, mains power, cooldown over, enough free space. Another signed-in user
is checked by the service (`OtherSessions="Block"`). When everything is met, the script writes `LastResetUtc`
first, then calls `ISearchCatalogManager::Reset` for `SystemIndex` (at most 60 seconds), then restarts `WSearch`:
`Stop-Service -NoWait` and at most 60 seconds for *Stopped*, a start and at most 60 seconds for *Running* (when Windows has started `WSearch` itself in the meantime, it only waits). It never
ends the process by force and never starts a disabled service. SelfX deletes no file of the index. Afterwards the
row is *Pending* while the catalog is rebuilt; the search in the Start menu, Explorer and Outlook is
incomplete for minutes to hours. Event 10024 of Windows Search (filter host) is normal during that time.

| Exit code | Meaning | Message in the window |
|---|---|---|
| 0 | Rebuild started, `WSearch` runs again | the search now rebuilds its index in the background |
| 10, 11 | not a Windows 11 client; row switched off, `WSearch` missing, disabled or not running, state not readable | general error text with the way to a ticket |
| 12 | on battery | text of `OnBattery` |
| 13 | cooldown | the search was rebuilt only a short time ago |
| 14 | memory below the limit | the search works normally again, nothing was changed |
| 15 | catalog not idle | text of `IndexBusy` |
| 16 | too little free space | text of `LowDisk` |
| 20 | `LastResetUtc` could not be written, or `Reset` failed or did not answer within 60 seconds (HRESULT in the log and in event 4015) | general error text with the way to a ticket |
| 21 | `SelfXSearch.dll` missing or changed | text of `Unavailable` |
| 22 | `WSearch` did not stop or start within 60 seconds after the reset (event 4015) | the search runs again after a restart of the device; way to a ticket |

To end a cooldown early, an administrator deletes the value `LastResetUtc`. `Uninstall.ps1` removes the key
`HKLM\SOFTWARE\SelfX\SearchIndex`. To switch the repair off, remove its `Remediation` line; to switch the row off,
set `Enabled="false"`.

`%ProgramData%\SelfXService\Cache\Health.json`. Only SYSTEM and administrators can read this file. Settings in
the element `Background` of `Health_Config.xml`:

```xml
<Background Enabled="true" IntervalMinutes="15" PauseOnBattery="true" MaxCpuPercent="75" StartDelaySeconds="120" />
```

| Attribute | Default | Meaning |
|---|---|---|
| `Enabled` | `true` | `false`: no background check. SelfX then checks when it is opened. |
| `IntervalMinutes` | `15` | Time between two checks (5 to 1440). |
| `PauseOnBattery` | `true` | No checks while on battery. |
| `MaxCpuPercent` | `75` | If the load is higher, the check is postponed by 2 minutes (10 to 100; 100 = no limit). |
| `StartDelaySeconds` | `120` | Waiting time after the service starts, so that sign-in is not slowed down (0 to 3600). This is the earliest time of the first check; it is due only one interval after the last full check (a background check or a full check of a user; after the start of the service the time of the last status), so after a restart the first check can come later. A single check of one row does not count and does not delay the background check. The service log then says once *Background health check not due yet* with the time of the next check. |

**Inventory file (optional):** With `<Inventory Enabled="true" />` the service appends one JSON line to
`%ProgramFiles%\SelfXService.Inventory\SelfX.Inventory.json` after every full check: status per check type and failed
apps with their error code, without names and detail texts. A log collector such as the Azure Monitor Agent can
send it to Log Analytics. The file has the same rights as the cache. On Windows Server nothing is written while
`TerminalServer_Health` is `Off`. Details: [Monitoring](Monitoring.md).

```xml
<Inventory Enabled="false" MaxSizeKB="1024" />
```

| Attribute | Default | Meaning |
|---|---|---|
| `Enabled` | `false` | `true`: write the inventory file. Any other value or a missing element: no file. |
| `MaxSizeKB` | `1024` | Size limit (64 to 10240). A larger file is renamed to `SelfX.Inventory.json.old`; an older `.old` is deleted. |

**Own check scripts:** Store them in `Sources\HealthChecks` (installed into `Config\HealthChecks`,
see [Own scripts](#own-scripts-of-the-company)). Only simple file names are allowed, no
subfolders and no paths. Check scripts may **only read**. They must never restart, sign out, change
settings, ask for input or start processes in the background. Review and sign them before deployment.
Do not put credentials into them. The exit code determines the status. Time limit: 1 to 30 seconds per
script.

**Note on apps:** The Intune cache is an internal detail, not an official inventory. It can be outdated.
A successful installation does not prove that an app works. For important apps, create your own checks.

## Repairs

The checks only read. For a row to show the *Fix* button, store a repair script in
`Sources\Scripts_to_run` (an own script is installed into `Config\Scripts_to_run`, see
[Own scripts](#own-scripts-of-the-company)) and add it to `Health_Config.xml`:

```xml
<Remediations>
  <Remediation Id="IME" Script="SelfX_Intune_RestartService.ps1" />
  <Remediation Id="Service" Name="Spooler" Script="SelfX_Printer_ClearQueue.ps1" When="NotOK" OtherSessions="Block" TerminalServer="Hide" TimeoutSeconds="420" />
  <Remediation Id="Compliance" Script="SelfX_Defender_UpdateSignature.ps1" When="NotOK" Causes="Signatures" />
</Remediations>
```

| Attribute | Meaning |
|---|---|
| `Id` | Kind of check, for example `IME`, `Defender`, `Disk`, `Updates`, `PendingReboot`. |
| `Name` | Optional. The exact technical name of the row. Without `Name` the repair applies to all rows of this kind. |
| `Script` | Script in `Scripts_to_run`. Required unless `Settings` is set. |
| `Settings` | Instead of `Script`: the button only opens a page of the Settings app **as the signed-in user**. Nothing runs as SYSTEM and the service is not asked. The value is a page of a fixed list in the code of SelfX (today only `windowsupdate-action`, the page *Check for updates*); SelfX builds the address `ms-settings:<page>` itself. Any other value stops the status collection with an error. Never together with `Script`, `UserScript`, `TimeoutSeconds` or `OtherSessions`; never part of *Fix all problems*. |
| `When` | `NotOK`: offer only while the row is not OK. `Always` (default): always offer. With `NotOK` the service also refuses the repair for a normal user (answer `ERROR NotNeeded`, message in the window) unless the status cache lists the row as not OK and that row itself was checked in the last 60 minutes (its own time in the cache, not the time of the file); elevated administrators and a script that is also a `System` action of the catalogue are not restricted. For the row `Applications`, "not OK" means only `Error` (a failed app or a stalled download) or `Pending`: with `Unknown` (no IME cache yet, installations still running) neither the window nor the service offers the app retry. |
| `Causes` | Optional, only for `Id="Compliance"`, only with `Script`, never with `Settings`. The repair is offered only when `Check-Compliance.ps1` reports at least one of these causes (line `SELFX-CAUSES`). Values: `Enrollment`, `BitLocker`, `SecureBoot`, `Tpm`, `Firewall`, `Defender`, `Signatures`, `OsVersion`, comma-separated without spaces, no duplicates. Bundled: `Signatures`. An invalid value stops the collection of the device status, as with the other attributes. Without the attribute the repair is offered for every cause. |
| `TimeoutSeconds` | Time limit, 1 to 7200 seconds. Default 900. |
| `OtherSessions` | `Block` as for actions. The bundled configuration sets it for `PendingReboot`, `Applications` and `SearchIndex`. |
| `TerminalServer` | Required: `Show` or `Hide` as for actions. `Hide` also hides the `UserScript` part. All bundled repairs are `Hide`. |
| `UserScript` | Optional. A first part that SelfX runs **as the signed-in user** before `Script`. The service never runs it. It must be a script with `Context : User` and must not be the same file as `Script`. A repair with `UserScript` has its own confirmation and is never part of *Fix all problems*. |

**How a repair runs:** The user confirms. The service checks whether the script is in the protected list
and runs it as SYSTEM. Users cannot pass their own scripts, paths or arguments. After the repair, SelfX
checks only the affected row again. The result of that check counts, not the exit code of the script.

**Bundled repairs:**

- **Defender signatures** (`SelfX_Defender_UpdateSignature.ps1`): updates the antivirus signatures.
  Needs a reachable update source.
- **Updates** (`Settings="windowsupdate-action"`): the button *Open Windows Update* opens the page
  *Check for updates* of the Settings app for the signed-in user. Windows Update searches, downloads and
  installs there; the update policies of the device apply. SelfX installs nothing itself and the service
  is not involved. Microsoft Store app updates are no longer started by SelfX. When the Settings app is
  restricted by policy (*Settings Page Visibility*), Windows decides what the user sees. A required
  restart appears in the row *Pending restart*.
- **Restart** (`SelfX_Device_Restart.ps1`): the user gets a warning. Windows restarts about 30 seconds
  after confirmation. The restart is never part of *Fix all problems*.
- **App retry** (`SelfX_Apps_RetryInstall.ps1`): resets the cached result and the retry plan of a failed
  Intune app and restarts the Intune Management Extension (`OtherSessions="Block"`). No app is uninstalled.
  The card lets the user retry **one** app: a failed app or an app whose download is stalled
  (`StalledMinutes` of `<Applications>`, 30-1440, default 120; a stalled download is a download file
  `Content\Incoming\<app id>_<revision>.bin` of the Intune Management Extension that has not changed for
  that time). The window sends only the ID of the app (`APPRETRY <app id>`); the service accepts it only
  when its own reading of the local IME cache lists the app as not installed, and the script resets only
  the entries of this app while it is still failed or stalled (otherwise it changes nothing and does not
  restart the Intune Management Extension). *Fix all problems* still retries all failed apps.
  With the bundled `When="NotOK"` the button appears only for a failed app or a stalled download, not while the
  row is *Unknown*. Without the Intune Management Extension service (device not enrolled yet) the script changes
  nothing and ends with exit code 3: the window shows *Not needed any more* with "The Intune service is not
  installed on this device.", without a ticket offer.
  `TerminalServer="Hide"`: Intune installs no apps on Windows Server.
  The cache also holds the apps of other users, and the output and the script log of the action reach the report of the user who
  started it. The output therefore gives only the number (*Installation retried for N app(s).*), the log gives per app the ID, whether the
  key is a device key or a user key, the state and the error code; neither holds an app name or a user object ID. An error gives only the type
  of the exception, never a registry path. Administrators see the app names in the Intune admin center.
- **Free up space** (`SelfX_Device_FreeSpaceUser.ps1`, then `SelfX_Device_FreeSpace.ps1`): on the row of drive
  `C:` while it is not OK. The user sees one confirmation that lists what is deleted. Then:
  1. As the user: empties the own recycle bin (cannot be undone), deletes the own temporary files, and deletes
     the own Teams cache only while Teams is closed. Teams is never closed; when it runs, its cache is kept
     and SelfX says so.
  2. As SYSTEM: `Dism.exe /Online /Cleanup-Image /StartComponentCleanup` with fixed arguments (never
     `/ResetBase`, so installed updates can still be uninstalled), the Delivery Optimization cache
     (`Delete-DeliveryOptimizationCache`, pinned files stay), and entries older than `MinimumAgeDays` in
     `Windows\Temp` and in the Intune content folders (`Content\Incoming`, `Content\Staging`,
     `Windows\IMECache`). The old entries are deleted by `SelfXService.exe /cleanold:`: it opens every
     entry once without following a link and deletes it through that handle, only below these four fixed
     folders. The Intune folders are skipped while `AgentExecutor.exe` or `msiexec.exe` runs or when
     something there changed during the last `ImeQuietMinutes`. This is a heuristic; Windows has no query
     for "no installation runs".
     Users can write to `Windows\Temp`. An entry that another program holds is kept and does not stop the
     deletion. The helper stops by itself after 240 seconds per folder and leaves the rest for the next run. In
     rare cases a held file makes the deletion itself wait; the script then ends the helper after 300 seconds and
     goes on with the next folder. SelfX then says that not everything worked, and the log names the folder.

  At the end SelfX shows the free space before and after. It can take up to an hour (DISM). It is never
  part of *Fix all problems*. On another system drive than `C:`, change `Name` of the remediation.
  Thresholds in `Health_Config.xml`:

  ```xml
  <DiskCleanup MinimumAgeDays="7" ImeQuietMinutes="60" />
  ```

  | Attribute | Default | Meaning |
  |---|---|---|
  | `MinimumAgeDays` | `7` | Only entries older than this are deleted in `Windows\Temp` and in the Intune content (1 to 365). |
  | `ImeQuietMinutes` | `60` | The Intune content is skipped when something there changed during this time (1 to 1440). |

  An invalid value stops the SYSTEM part before anything is deleted. A file counts as old only when its
  creation, write and change time are all older than `MinimumAgeDays`.

## Device logs for support

With *Send logs to support*, SelfX collects all logs needed to analyze a device problem. Then an
e-mail to support opens. Classic Outlook attaches the report; with another mail program the folder with the report
opens and the user attaches the file (a `mailto:` link cannot carry a file). **Nothing is sent automatically.** The user
describes the problem and sends the e-mail themselves.

**Process:**

1. The user confirms. The service runs `SelfX_Device_CollectLogs.ps1` as SYSTEM.
2. The script creates the report in `%ProgramData%\SelfXService\Reports\<user SID>`, as `.zip` (default) or `.txt`
   (`DeviceLogs_Compress`).
3. The folder is protected: full control for SYSTEM and administrators, read only for the requesting user.
   The service deletes reports older than 7 days once a day.
4. The user interface copies the report into the [folder of the user](#folder-of-the-user) and opens the e-mail. With
   the ticket on, the recipient is the address the ticket goes to (the matching assignment, otherwise `Ticket_Mail`);
   with the ticket off it is `Support_Mail` (see [Help window](#help-window)).
5. Which mail program opens:
   - *Classic Outlook:* recipient, subject, text and the report as attachment.
   - *`outlook.exe /a`* (classic Outlook without its programming interface): the report as attachment; the user adds the
     recipient.
   - *New Outlook or another mail program:* recipient, subject and a text that does not claim an attachment. Explorer
     opens the folder with the report selected; the user attaches it. A text that is too long for the link is shortened
     by whole lines and ends with a note that names the file.
6. The result shows the [run ID](#run-id) of the collection for every outcome; the support finds the report of that run
   with it.

<a id="folder-of-the-user"></a>
**Folder of the user (ticket file and copy of the report).** SelfX puts the file of the ticket
(`TicketInfo-<device>-<time>.txt`, the whole text of the ticket) and the copy of the report
(`DeviceLogs-<device>-<time>.zip` or `.txt`) into a folder in the user's own *Downloads* folder: `SelfX Reports` in English,
`SelfX-Berichte` in German (UI key `Report_Folder_Name` of the window language). The result names only the file and
*Downloads › SelfX Reports*, never the whole path of the profile.

- The folder is used only when the *Downloads* folder is a local folder on a fixed drive (no network path, no network
  or removable drive) inside the profile of the user, when neither *Downloads*, nor a folder between the profile and it,
  nor the folder below it is a junction or a link, when *Downloads* is not inside a OneDrive folder (the report holds logs
  and should not be synchronized), when the user owns the folder and when no other account has a right on it.
  Otherwise SelfX uses `%LOCALAPPDATA%\SelfX\Reports` (with the same checks), says "a SelfX folder in your user profile"
  and writes the reason (not the path) to the user log. A *Downloads* folder that was moved out of the profile (for example
  to `D:\Downloads`) is therefore not used: there other accounts can often read new folders.
- Rights: SelfX creates the folder with rights for the user, SYSTEM and the administrators only, not inherited from above.
  An existing folder where another account has a right (also a rule that only new files would inherit) is not used. Everything
  runs with the rights of the signed-in user; no SYSTEM process writes there.
- Files that an earlier version wrote into a folder that SelfX now refuses stay there with their rights; SelfX does not
  delete or change them. Delete them by hand when the folder can be read by other accounts.
- Files are written as new files; SelfX never follows a link there. When the user creates the next ticket or report, SelfX
  deletes its own files of these two name patterns that are older than 14 days, in this folder and in the former folder
  `%LOCALAPPDATA%\SelfX\Reports`; never other files, folders or files of another account, and nothing through a link.
  There is no timer and no cleanup at start. A folder with the name of a language chosen earlier stays as it is.
- The ticket file holds the whole text of the ticket, with the description of the user.
- When neither *Downloads* nor the fallback can be used, the mail program is not opened: the result says that SelfX could not
  create a folder for the file, the user log names the reason. Error messages are shown and logged without paths.
- Uninstall does not remove the folder: it is data of the user.

**What a normal user sees:** The report is shortened per user. Administrators with elevated rights get the
complete report. Normal users see:

| Area | Administrator | Normal user |
|---|---|---|
| Sessions, profiles, processes | all | only their own |
| Device registration account, identifiers | yes | no (only type and status) |
| Process command lines | yes | no (only name and start time) |
| Content of Intune and Windows Update logs | yes | no (only file name, size, time) |
| Text of events | yes | no (only time, ID, level, provider) |
| E-mail addresses and names of other users | unchanged | replaced |
| SelfX device logs | yes | no |
| Own SelfX user logs | yes | yes |
| Own actions (`Own-Actions.txt`) | no (the administrator report holds the full logs) | yes, only the own actions, filtered |
| Problem report (`SelfX-Problembericht.md`) | yes, for the own account, filtered | yes, filtered |
| `SelfXService.Requests.log`, the older files `.old`, `.2.old`, `.3.old` of both service logs, and run files of `Logs\Runs` (debug mode) | yes, unfiltered (run files: last `DeviceLogs_Days` days, 1 MB each, within 30 MB) | no |

In user mode, e-mail addresses and foreign SIDs are replaced before writing, also in places that are not
explicitly shortened. The omitted areas are noted in the report.

**The event log summary** (section 8) shows errors and warnings of the last `DeviceLogs_Days` days,
counted by provider and event ID. The message text is deliberately left out, because it may contain
names, paths and addresses.

**SelfX logs in the report:** The service adds, as SYSTEM, the logs from `%ProgramData%\SelfXService\Logs`
(only for administrators, without user folders). SelfX adds the logs of the signed-in user in the window.
On a PC these come from `Logs\Users\<SID>`; when that folder has no log of the period, SelfX takes the user's own logs
from `%LOCALAPPDATA%\SelfX\Logs` instead (the fallback of the log, see [Place of the user log](#terminal-server-log-place)), with the
same checks: no link, only files of the user, filtered like the rest.
User folders are never read as SYSTEM. Otherwise a user could redirect reads to protected files through
links.

**Own actions of a normal user.** The collector (SYSTEM) adds two parts to the report of a normal user. The user is the one
that the service read from the pipe client (`SELFX_CALLER_SID`); a request cannot name another one.

- *Own actions* (`SelfX-Logs\Own-Actions.txt` in the `.zip`, a section in the `.txt`): with the debug mode on, the run files
  from `Logs\Runs` whose head line `Caller SID` equals the SID of the user (at most 20 actions of the last 7 days, 200 output lines
  each, 1 MB per file). The assignment comes from the content that the service wrote, never from a file name; a file
  whose name and content disagree, a link or a file of another user, of a background run or of a status check is skipped. Without the debug
  mode there are no run files: the section then holds the end lines and refusals of the own actions from `SelfXService.log` and
  `SelfXService.Requests.log` with their older files (time, script, result, run ID, reason code of a refusal; at most 30; the whole output of
  an action from the request log) and the lines of the script logs that carry one of these run IDs. When the service
  ended processes of an action after PowerShell had ended, its line (or its run file) shows `R33: <n> processes ended`. The service writes
  the SID of the caller into these lines, before the account name (`for <SID>`, `from <SID>`); the collector compares only this SID. Lines
  without a SID are never assigned; a fixed line in the section says so. A run ID is used only when
  the service assigned it to this user. `Logs` and `Logs\Runs` are read only when they are folders (no link) that only SYSTEM and
  administrators own and may change; otherwise a fixed line says that nothing was read.
- *Problem report* (`SelfX-Problembericht.md`): fixed fields (SelfX version from `SelfX.Code.json`, Windows build, mode, trust mode, action IDs
  of all catalogue entries that start the script, script, exit code, run ID, reason code, times) and the last 80 filtered log lines of the
  chosen action. The rule, for both sources: the newest action that failed (exit code not 0, time-out, refused), otherwise the newest one;
  status checks never. A fixed line in the report says so and that the run ID can differ from the one in a ticket. Fields are escaped and
  checked; the log lines stand in an indented code block, so no line can become a heading, a link or HTML. An elevated administrator gets
  the problem report for the actions of the own account too (filtered), but no `Own-Actions.txt`.

Both parts pass the privacy filter (`Sources\SelfXPrivacy.ps1`), the same basis that the text for Copilot Chat uses: profile paths (also with
`/` and with spaces) become `%USERPROFILE%` or `C:\Users\<user>`, account names of three or more characters, `DOMAIN\name`,
`<device>\name` and UPNs placeholders, SIDs *User-1*, *User-2* (the same SID always gets the same name within a report), IPv4, IPv6 and MAC
addresses, the server of a UNC path, host names of the own DNS domain, Bearer tokens, JWT form, `password=`, `secret=`, `...key=` (up to a
space) and connection strings (`Server`, `Host` and `Database` only together with another part). The device name stays. Each line is limited
to 4000 characters and 2 seconds per pattern, all lines of one report to 30 seconds; a line that the filter cannot process is replaced, and
after the 30 seconds a fixed line ends the part; an unfiltered line is never written.
<a id="privacy-filter-limits"></a>**The filter is not complete.** It is a list of patterns, not of allowed words. These stay in the text: the name of a person in free
text, a server name without a domain outside a UNC path, host names on a device without a primary DNS suffix, host names of other domains
and tenant addresses without `@`, GUIDs (tenant, device), a short secret without a key name in front of it. A value that looks like a hash can
be removed by mistake.

**Actions that read the whole device.** Two actions run as SYSTEM for every user and read data of all users of the device. Their output and
script log are part of the report of the user who started them, so they name nothing of other users: *Retry app installations*
(`SelfX_Apps_RetryInstall.ps1`, see above) and *Defender quick scan* (`SelfX_Defender_QuickScan.ps1`). The quick scan covers the whole device;
its output says how many threats Defender found and points to Windows Security, and its log holds only the number, never a
threat name or a file path. Errors of both actions give only the type of the exception.

Folder rights and the place of the report do not change.

**Exit codes of the collection script:** `0` report created, `1` error, `2` requesting user unknown.

<a id="network-measurements"></a>
## Network measurements

Optional and off by default. The file `Network_Test_Config.xml` adds the **connection check** to the *System
information* page in the network area. It answers the question of every support call: is it the Wi-Fi or the
router, the internet, the Microsoft services for device management, or the company network (VPN)?

- **Four rows** with a traffic-light symbol: *Local network (Wi-Fi, router)*, *Internet*, *Microsoft services
  (Intune, Entra ID)*, *Company network*, and a fifth row for the [network drives](#network-drives) when you switch
  that stage on. Each shows *reachable*, *partly reachable*, *not reachable* or
  *not measured*.
- **One sentence** that says what is probably wrong, for example "The internet cannot be reached.", "The internet
  works, the company network cannot be reached: check the VPN." or "Everything can be reached.".
- **Details** per target: name lookup time and the time to open a TCP connection. The default gateway is
  measured with a ping.

The rows and the sentence are part of *Copy*, *Export*, the support report and the ticket.

```xml
<Network_Test_Config>
  <Settings Enabled="True" Gateway="True" Microsoft="True" HostNames="True" Drives="False" Samples="3" TimeoutMs="2000" />
  <Targets>
    <Target Label="Intune service" Host="manage.microsoft.com" Port="443" Group="Microsoft" />
    <Target Label="VPN gateway" Host="vpn.example.org" Port="443" Group="Company" Kind="Vpn" />
    <Target Label="File server" Host="files.example.org" Port="445" Group="Company" Kind="Intranet" />
  </Targets>
</Network_Test_Config>
```

| Setting | Meaning |
|---|---|
| `Enabled` | `True` switches the measurements on. Default: `False`. |
| `Gateway` | `True`: measure the response time to the default gateway (group *Local*). |
| `Microsoft` | `True` (default): measure the targets of the group *Microsoft*. `False` leaves the group out. |
| `HostNames` | `True` (default): the rows show host name and port. `False`: only the result is shown, so that internal host names do not appear in *Copy*, *Export* and the ticket. |
| `Drives` | `True`: one more stage checks the file servers of the network drives, see [Network drives](#network-drives). Default: `False`. |
| `Samples` | Measurements per value (1 to 5, default 3). |
| `TimeoutMs` | Waiting time per measurement (200 to 5000 ms, default 2000). |

| Target attribute | Meaning |
|---|---|
| `Label` | Display name (letters, digits, `.`, `_`, `-`, space; up to 40 characters; no label twice). |
| `Host` | A DNS name or an IPv4 address, without `https://`, without path, without port. |
| `Port` | Optional (1 to 65535). With a port the time to open a TCP connection is measured too. An IPv4 address needs a port. |
| `Group` | Which row the target belongs to: `Local` (printer, local device), `Internet` (a public address), `Microsoft` (Microsoft service) or `Company` (company network). Without a group the target is measured and shown, but it does not count for the result. |
| `Kind` | Only with `Group="Company"`: `Vpn` (reachable through VPN: the hint says "check the VPN") or `Intranet` (reachable at the location: the hint asks to check the network connection at the location). |

At most **12 targets** are read. The file is delivered with four targets in the group *Microsoft* (TCP 443):
`manage.microsoft.com` (Intune), `login.microsoftonline.com` and `graph.windows.net` (Entra ID sign-in and
directory) and `enterpriseregistration.windows.net` (device registration). The source is the Microsoft Learn
article *Network endpoints for Microsoft Intune* (checked on 2026-11-27); Microsoft changes the list from time
to time, so compare it before you rely on it. Switch the group off with `Microsoft="False"`.

**How the sentence is chosen:** the router does not answer and the internet is not reached: *Wi-Fi or router*.
The internet is not reached: *internet*. The internet works and the Microsoft services are not reached:
*Microsoft services* (check a firewall or proxy). The internet works and the company network is not reached:
*check the VPN* (`Kind="Vpn"`) or *check the network connection at the location* (`Kind="Intranet"`). Some
firewalls drop ping: a gateway that does not answer while the internet works is **not** reported as "router
down". The *Internet reachable* test of the system information counts as one Internet target.

**Choosing targets:** You decide what is measured. A **company name** shows whether the VPN or the location
works. Use only addresses your organization operates or that Microsoft documents. Users cannot add or change
targets.

**Security:** Targets come only from the file, which only administrators can change. `Host`, `Port`, `Group`
and `Kind` are checked strictly. The device only sends a name query, ping packets to the gateway and connection
attempts to the targets (opened and closed at once). No data is transferred and no throughput is measured. The
whole run stops after **15 seconds**; targets that were not reached by then are shown as *not measured*. The
file is readable by every user on the device: do not put secret names into it. The wizard writes it from the page
*Connection check* (see [Package wizard](Guided-Setup.md)).

**Check before deployment:** `tools\Test-SelfXNetworkMeasure.ps1` shows the settings, the targets with group and
kind and invalid entries. With `-Run` it performs the measurements once on the current device and prints the
rows and the sentence.

<a id="network-drives"></a>
### Network drives

The row *Network drives* of the *System information* page always shows the letters of the network drives of the user.
It includes drives that a group policy or a logon script connected, and remembered drives that are not connected at the
moment; these are marked, for example `P: (not connected)`. Two settings add more. Both are off by default:

| Setting | File | Effect |
|---|---|---|
| `SystemInfo_Drive_Paths` = `True` | `Tool_Config.xml` | The row shows letter and network path, for example `H: \\files.example.org\home`. Works without the connection check. |
| `Drives="True"` | `Network_Test_Config.xml` | One more stage of the connection check: can the file server of each drive be reached on TCP port 445? Needs `Enabled="True"`. With `HostNames="True"` (default) its rows name the servers, also while `SystemInfo_Drive_Paths` is off. |

**What the stage does:** SelfX looks up the name of the server and opens one TCP connection to port 445. It closes the
connection at once and sends nothing through it. It does not sign in (no Kerberos, no NTLM), starts no SMB session and
opens no share and no file. Drives on the same server share one connection. At most 8 servers are contacted, each with the
waiting time `TimeoutMs`, within the 15 seconds of the whole run. The stage runs last and waits at most for the rest of
that time; a server that was not reached or not fully waited for in time is shown as *not measured*. Your own targets before it can
take the run over the 15 seconds by one waiting time, because their limit is checked before each measurement.

**What the user sees:** the stage *Network drives* after *Company* and one row per drive (*File server of H:*). When the
internet and the company network work but no file server answers, the sentence says so. Without a network drive there is
no stage and no row.

**Firewall:** allow outgoing **TCP 445** from the devices to the file servers, also through the VPN, and the replies of
these connections (a stateful firewall does that by itself). Limit the rule to the file servers. Never open TCP 445 to the
internet. Name lookup needs DNS (port 53) to your DNS servers, as before.

**Ticket and Copilot Chat:** the ticket names the servers only as `<server 1>`, `<server 2>`; the same server has the same
number. The name of the share stays. When the rest of the path contains an `@`, and for drives of SSHFS-Win
(`\\sshfs\user@server`), the ticket shows only the letter. The text for Copilot Chat contains neither the network drives nor the result of the
check. When the user writes the name of one of these servers in the description, it becomes `<server 1>` as well.
One exception: when a server is named like an everyday word (for example `mail`, `office` or `backup`), the plain word stays in the
description; `\\mail`, `mail.example.org` and `mail:445` are replaced. The words are a fixed list in `CopilotPrompt.ps1`. *Copy*
and *Export* on the *System information* page contain the real names; with `HostNames="False"` the rows of the check show
no names at all. Not replaced in the ticket: text that the user writes, and targets that you enter in
`Network_Test_Config.xml` yourself.

**Limits:**

- An answer on port 445 says that the server can be reached. It does not say that the user may open the share.
- DFS: a path that starts with the own domain (`\\example.org\dfs\...`, compared with `USERDNSDOMAIN` and `USERDOMAIN`) leads to a
  domain controller first. SelfX does not contact it and shows *not checked*; the drive does not count for the result. The check
  cannot see the file server behind it. A DFS root on a single server, another domain, and a device whose sign-in does not set
  these two names are not recognised: there the check reaches the server of the name, not the one behind it.
- A WebDAV drive is recognised by `@` in the server name (`\\server@SSL\...`) or by the folder `DavWWWRoot`. A WebDAV drive
  without both looks like a file server and is checked on TCP 445.
- Drives of WebDAV, Remote Desktop, Citrix, VMware, VirtualBox, WSL and SSHFS-Win are listed but not checked. A server that offers
  SMB only over QUIC or on another port is shown as not reachable.
- Windows keeps the drives per sign-in session. When SelfX is started as administrator, drives of the normal session can
  be missing. SelfX then shows no *not connected*, because it could be wrong.
- *Not connected* is what Windows reports: a remembered drive that was not restored. A drive whose server fails during the session
  can still count as connected; the check of the file servers shows that.

**Switching off:** the window reads the settings at every start. It then leaves out stored rows with server names whose setting is
off now. The file `%LOCALAPPDATA%\SelfX\SystemInfo.json` of the user is written again after the next collection. The status icon
collects once an hour. It reads `SystemInfo_Drive_Paths` only when it starts, so until the next sign-in it can write the paths into
that file again; the window does not show them. It reads `Drives` at every collection.

**Policy:** `SystemInfo_Drive_Paths` and `Network_Drives` can only be set to `Off` ([Policies](Policies.md)).

<a id="ticket"></a>
## Ticket by e-mail

Optional and off by default (`Ticket_Enabled` = `False`). When the function is on, the help dialog shows
the row *Report a problem* with the button *Create ticket*.

**Process (without elevated rights):**

1. The user describes the problem (up to 3000 characters).
2. SelfX **always** adds the device information: device name, Windows version, SelfX version and the
   details from System information and Device status. The user cannot deselect them.
3. The e-mail is **only shown**. The user checks it and sends it themselves.

**Handover to the mail program:**

- *Classic Outlook:* recipient, subject, text and the file `TicketInfo-<device>-<time>.txt` (the whole text of the
  ticket) as attachment.
- *New Outlook or another mail program:* recipient, subject and text, no attachment (a `mailto:` link cannot carry a
  file). Explorer opens the [folder of the user](#folder-of-the-user) with the file selected; the user attaches it. Some
  mail programs do not open a link of more than about 1,800 characters. Then SelfX leaves out the device information as a
  whole, then shortens the description by whole lines from the end (a single long line at the last word boundary that
  fits); the description stays a closed block and the fixed fields always stay. A note at the end of the text
  says that it was shortened and names the file with the whole text.

**Subject structure:** `[<Ticket_Subject_Tag> <type>] <device>`, for example `[SelfX Incident] PC-0815`. With a device
category it is `[<Ticket_Subject_Tag> <type>] <category> - <device>`. The type is one word in the language of the window
(*Incident*, *Störung*, *Incidencia* ...). This helps with filters.

When an assignment of `Ticket_Config.xml` matched, the subject names it after the device name: the group tag of the device for a
`GroupTag` rule (also with `Category`), or the first `OU=` part of the OU of the device for an `OU` rule, for example
`[SelfX Incident] PC-0815 – DE-IT1-BER` or `[SelfX Incident] PC-0815 – Berlin` for `OU=Berlin,OU=Clients,DC=contoso,DC=com`.
Without a matching rule (default recipient, an address set on the device or the address of the organization from the policy) and
on a terminal server nothing is added. The name of an Entra group is never used. The value is only one plain name: letters and
digits of any language, `.`, `_`, `-` and spaces, at most 64 characters; an OU name with other characters (for example `&`, `%` or
an escaped comma) is left out. The subject never names the action or the run ID; those are fields of the text.

**Text of the e-mail:** The labels (*Time*, *Computer*, *Windows build*, *SelfX version*, *Run ID* and the others), the
headings *Description of the user* and *Device information* are in the language of the window, in German for example
*Zeitpunkt*, *Computer*, *Windows-Build*, *SelfX-Version*, *Vorgangsnummer*, *Nutzerbeschreibung* and
*Geräteinformation*. The time is the local time of the PC with the offset from UTC, in the date format of the window
language, for example `01.12.2026 19:52 Uhr (UTC+01:00)`; there is no setting for it. The description of the user and the
device information each stand in a block: a line with a random code (for example `────────── 4F7A2C9E ──────────`;
the code has 8 characters from 0-9 and A-F), an empty line, the text with every line indented by four spaces, an empty
line and the same line with the code again:

```text
Description of the user:
────────── 4F7A2C9E ──────────

    Outlook does not start.
    Since Monday.

────────── 4F7A2C9E ──────────
```

Before the description, the block *Already tried* lists the solutions the user started since the window was opened: at most the 8 newest,
one line each with the time, the name, the result, a *No* to *Did that help?* and the run ID of a run as SYSTEM. The user sees the list in
the ticket dialog and can leave it out. Solutions of a problem the user marked as solved are not in it. There is no setting for it. A
mail program that takes only a short text gets the list only while it leaves room for the description; the file always has it.

```text
Already tried:
- 14:05 Teams does not start: That worked. Did that help? No.
- 14:07 Restart the network connection: That did not work. Run ID K7M2QX4P.
```

Which solution SelfX names after a *No* is fixed in the code (`$Script:SelfXNextSolutions` in `SelfXFlow.ps1`) and goes by the text group
(`Plain`) of the catalogue entry. SelfX names only entries that your catalogue offers on this device. Own entries without one of these text
groups lead to the ticket.

The code is chosen after the text is known and never occurs in it, so a typed text cannot rebuild the closing line and
cannot add fields of its own. A line that looks like a closing line, or a fake field such as `Computer: EVIL`, stands
indented inside the text, too, and is easy to see in the block. A ticket system that shows Markdown shows the block
literally as code: a link, an image or HTML in the text, for example in the name of a Wi-Fi from the device
information, is not run. There are no Markdown fences. The indentation costs about 150 characters for a device block of
about 40 lines. The mail with the file as attachment (classic Outlook) is not limited by it; with a mail program that
needs a shorter text, the device block is left out as a whole first. Filters of a ticket system that read the English labels must be
adapted for the other languages.

**Who receives the e-mail.** The order, from highest priority:

1. **Registry values per device:** `TicketMail` (and optionally `TicketCc`) in
   `HKLM\SOFTWARE\SelfX\Support`, set by hand by an administrator. Then the help window shows no phone and no
   hours of an assignment. The scripts of the package wizard never set them.
2. **Assignments in `Ticket_Config.xml`.**
3. **`Ticket_Mail`** in `Tool_Config.xml`, otherwise **`Support_Mail`**.

How assignments work for several teams, and how to set them up with Intune or Active Directory, is explained in
[Multiple organizations](#multi-org).

Every address must be exactly one plain address. Invalid values are skipped. The recipient is shown in the
dialog. The user cannot change it.

**Assignments in `Ticket_Config.xml`.** An assignment is exactly one group tag or exactly one OU, optionally
with a device category, and always one support mailbox. A category alone is no assignment. The package wizard
writes the file; by hand it looks like this:

```xml
<Unit Id="U1" Mail="ber@example.com" Phone="+1 555 0101" Hours="Mon-Fri 08:00-17:00" />
<Unit Id="U2" Mail="kiosk@example.com" />
<Rule Source="GroupTag" Match="DE-BER" Category="Kiosk" Unit="U2" />
<Rule Source="GroupTag" Match="DE-BER" Unit="U1" />
<Rule Source="OU" Match="OU=Hamburg,OU=Sites" Unit="U1" />
```

- `Unit` holds the contact: recipient (required), optional `Cc`, `Phone` (digits, space and `+ ( ) . / -`, 3 to 30
  characters) and `Hours` (free text up to 60 characters). Phone and hours are only shown in the
  [help window](#help-window) of the matching devices. An invalid phone or hours is not shown and noted in the log.
- `Rule` is one assignment. `Source` is `GroupTag` or `OU`. `Match` is the exact value (case is ignored). For an
  OU it is one or more whole components of the distinguished name: `OU=Berlin` matches `OU=Berlin` and the OUs
  below it, never `OU=Berlin-Nord`. Instead of `Match`, experts can use a `Regex` (searched anywhere in the value,
  up to 300 characters, 200 ms time limit).
- `Category` (optional) narrows the rule: the device category must match as well. **A rule with a category wins
  over the same rule without one**, wherever it stands: SelfX checks all rules with a category first, then the
  others; in each group the first match in the file wins.
- Invalid entries are skipped and noted in the SelfX log. `Source="Category"` is refused.
- The ticket names why it went to this mailbox in the field *Assignment* (*Zuordnung* in German), for example
  `Assignment: U1, Rule 2 (GroupTag)`. The shape `<Id>, Rule <n> (...)` is a technical value and stays English in every
  language. An address set for the device in the registry gives the sentence *address set on this device* in the language
  of the window (in German `auf diesem Gerät festgelegte Adresse`); without a match the field is left out.
- **Check before deployment:** `tools\Test-SelfXTicketRouting.ps1 -GroupTag ... -Category ... -OU ...` shows
  which rule results, with or without category, and warns about assignments that are listed twice. The script
  sends nothing.

**Mailboxes:** Use only shared functional mailboxes. `Ticket_Config.xml` is on every device and can be read by
every user. Addresses that not everyone should see belong in the registry values per device.

**Security:** Recipient and copy come only from the administrator-controlled files and the registry. Fields
are cleaned: no line breaks in the subject and fixed lengths. Free text and device information are placed
in code blocks, so that a ticket system does not run commands from them. Test before switching it on
whether your ticket system handles this. The log records only the result, never the text.

<a id="multi-org"></a>
## Multiple organizations

Use this when several IT teams, sites or organizations share one SelfX package and each wants the tickets of its
own devices. With one organization you need nothing of this: the ticket goes to `Ticket_Mail` or `Support_Mail`.
Without assignments, one group policy per organizational unit or one Intune profile per device group can set the address of
each organization ([Policies: several organizations](Policies.md#several-organizations)); it comes before the assignments.

**The model in one sentence:** an *assignment* is exactly one group tag **or** exactly one OU, optionally plus one
Intune device category, and always one support mailbox.

| Part | Required | Example |
|---|---|---|
| Group tag (Autopilot) **or** OU (hybrid devices) | one of the two | `DE-BER` or `OU=Hamburg` |
| Device category (Intune) | optional | `Kiosk` |
| Support mailbox | yes | `ber@contoso.example` |
| Cc, phone, support hours | optional | `+49 30 5555 100`, `Mon-Fri 08:00-17:00` |

A category alone is no assignment. An assignment with a category wins over the same one without.

**What changes per assignment, what stays the same.** Per assignment: recipient, Cc, phone and support hours. They
apply to the ticket e-mail, the help window and the e-mail with the device logs. Everything else stays the same for
all devices of the package: name of the organization, tool name, logo, colors, wiki, Copilot and `Support_Mail`
(which is then only the contact for problems with SelfX itself). There is no branding per organization.

### How SelfX finds the mailbox

SelfX does not ask Entra ID, Active Directory or Microsoft Graph. It only reads two local values in `HKLM`. So it
needs no token and no app registration, and users cannot change the result.

```mermaid
flowchart LR
  A[Entra device: group tag or category] --> B[Dynamic device group]
  B --> C[Intune platform script, SYSTEM]
  C --> D["HKLM\SOFTWARE\SelfX\Support"]
  E[AD computer account in an OU] --> F[Group Policy client of Windows, with contact to a DC]
  F --> G["HKLM\...\Group Policy\State\Machine"]
  D --> H[SelfX]
  G --> H
  H --> I[Support mailbox]
```

*The picture: Intune writes group tag and category through a script; Windows itself writes the OU when it applies
Group Policy. SelfX reads both and picks the mailbox.*

| Value | Where SelfX reads it | Who writes it | Good for |
|---|---|---|---|
| Group tag | `HKLM\SOFTWARE\SelfX\Support`, value `GroupTag` | one Intune platform script per group tag (package wizard) | Autopilot and cloud devices |
| OU | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Group Policy\State\Machine`, value `Distinguished-Name` (without the computer name) | Windows, when it applies Group Policy | hybrid devices that see a domain controller regularly |
| Category | `HKLM\SOFTWARE\SelfX\Support`, value `Category` | one Intune platform script per category (package wizard) | only as an addition to group tag or OU |

The group tag of Autopilot is the attribute `OrderID` of the Entra device. Entra has no other "device tags".

**The order of the decision** (only on Windows 11 and only with `Ticket_Enabled` = `True`):

1. `TicketMail` / `TicketCc` set by hand in `HKLM\SOFTWARE\SelfX\Support`. Then no phone and no hours are shown.
2. Assignments **with** a category, in the order of the file. The first match wins.
3. Assignments **without** a category, in the order of the file. The first match wins.
4. `Ticket_Mail` of `Tool_Config.xml`.
5. `Support_Mail` of `Tool_Config.xml`.

On a terminal server SelfX never uses assignments; there `TerminalServer_Support_Mail` applies.

<a id="multi-org-ou"></a>
### Where SelfX gets the OU from

SelfX does not connect to a domain controller. Windows writes the value when it applies the computer policy: at
start-up and in the background every 90 minutes plus up to 30 minutes
([Microsoft Learn](https://learn.microsoft.com/windows/client-management/mdm/policy-csp-admx-grouppolicy#grouppolicyrefreshrate)).
For that Windows needs contact to a domain controller (in the office or through VPN). After that the value also
stays when the device has no contact. Microsoft does not document this key officially; it has been stable for
many Windows versions.

| Situation | What SelfX sees |
|---|---|
| Policy applied with contact to a DC | the current OU |
| Home office without VPN | the last known OU |
| Computer account moved to another OU | the old OU until Windows applies the policy again with DC contact |
| Entra joined only, or policy never applied | no OU: SelfX goes on with the next step of the order |

> **Recommendation:** use the OU only for devices that see a domain controller regularly (on site or with
> Always On VPN). For devices that work long without a DC, and for cloud devices, use the group tag: Intune sets
> it over the internet. For hybrid devices in mixed operation create both assignments.

**Example:** notebook NB-0815 moves from `OU=Berlin` to `OU=Hamburg`, but its user works without VPN for two weeks.
SelfX still sees `OU=Berlin` and sends tickets to Berlin. Fix: connect the VPN, run `gpupdate /target:computer` and
check again. `gpresult /r /scope computer` shows when the policy was last applied. With an assignment by group tag
the ticket is right as soon as the Intune script has run.

The OU is compared in whole parts of the distinguished name: `OU=Hamburg` matches `OU=Clients,OU=Hamburg,…`, never
`OU=Hamburg-Nord`. Write the OU as it is in the `distinguishedName` of the device; escaped characters such as `\,`
are compared as written.

### Set it up

**Cloud devices (Autopilot):**

1. In the package wizard turn on the ticket and answer *Yes* to *Do tickets of other organisations or locations have to
   go to other mailboxes?*. Then add the assignments.
2. The wizard writes `Ticket_Config.xml`, one script per group tag (`Set-SelfXGroupTag-<tag>.ps1`) and one per
   category (`Set-SelfXCategory-<category>.ps1`), and names the rule of the dynamic group for each script.
3. Create the dynamic device groups and the platform scripts as described in
   [Installation](Installation.md#ticket-routing-with-intune).
4. Check the result (below).

**Hybrid devices:** add OU assignments in the wizard. An OU needs no script; only categories do. Wait until Windows
has applied the policy, then check.

### Example: Contoso

| Assignment | Mailbox |
|---|---|
| group tag `DE-BER` | `ber@contoso.example` |
| group tag `DE-BER` + category `Kiosk` | `kiosk@contoso.example` |
| OU `OU=Hamburg` | `hh@contoso.example` |
| OU `OU=Hamburg` + category `Kiosk` | `kiosk-hh@contoso.example` |

Before you deploy, check it with `tools\Test-SelfXTicketRouting.ps1`. It reads the file and sends nothing:

```text
PS> .\Test-SelfXTicketRouting.ps1 -ConfigPath .\Ticket_Config.xml -OU 'OU=Clients,OU=Hamburg,DC=contoso,DC=example' -Category Kiosk
File: .\Ticket_Config.xml
Units: 4, rules: 4
Unit:  U4
To:    kiosk-hh@contoso.example
Cc:
Phone:
Hours:
By:    Rule 2 (OU+Category), with category
Ticket: Assignment: U4, Rule 2 (OU+Category)

PS> .\Test-SelfXTicketRouting.ps1 -ConfigPath .\Ticket_Config.xml -Category Kiosk
File: .\Ticket_Config.xml
Units: 4, rules: 4
No rule matches: the e-mail goes to Ticket_Mail (or Support_Mail) of Tool_Config.xml.
```

| Device | Mailbox | Phone in the help window |
|---|---|---|
| group tag `DE-BER` | `ber@contoso.example` | yes, if set |
| group tag `DE-BER`, category `Kiosk` | `kiosk@contoso.example` | yes, if set |
| OU below `OU=Hamburg` | `hh@contoso.example` | yes, if set |
| OU below `OU=Hamburg`, category `Kiosk` | `kiosk-hh@contoso.example` | yes, if set |
| only category `Kiosk` | `Ticket_Mail` / `Support_Mail` | no |

### Check and troubleshoot

On the device: `Get-ItemProperty 'HKLM:\SOFTWARE\SelfX\Support'` and
`Get-ItemPropertyValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Group Policy\State\Machine' -Name 'Distinguished-Name'`.
The SelfX log names the result, never the address: `Ticket recipient: assignment of the device: U3, Rule 4 (OU)` or
`Ticket recipient: default recipient`. Invalid entries appear as warnings starting with `Ticket_Config.xml:`.

| Symptom | Cause | What to do |
|---|---|---|
| Tickets go to the default mailbox | no value in the registry, or no assignment matches | check both registry keys and run `Test-SelfXTicketRouting.ps1` with the values |
| Tickets go to the wrong team | groups of one kind overlap | a device has one group tag and at most one category; make the groups distinct |
| The category has no effect | script missing or wrong group | check the value `Category`; check the group rule `device.deviceCategory -eq "…"` |
| Old team after a move to another OU | OU is outdated (see [above](#multi-org-ou)) | VPN, `gpupdate /target:computer`, or use the group tag |
| OU is empty | device is Entra joined only | use the group tag |
| Tickets of a new device go to the default mailbox | the device has no group tag yet (script not run, or `OrderID` does not match the group rule) and no OU | check the device in the dynamic group and the script assignment; see [Installation](Installation.md#ticket-routing-with-intune) |
| Phone and hours are missing | `TicketMail` is set by hand in the registry | remove `TicketMail` / `TicketCc` if the assignment should apply |
| Old value after a change of group tag or category | a script sets its value and never removes it | remove the old value; see [Installation](Installation.md#ticket-routing-with-intune) |
| A value is ignored | invalid value (letters, digits, space, `. _ -`, up to 64 characters) | correct the value; umlauts are not allowed |

**Limits:** no branding per organization; no assignments on a terminal server; the OU only for hybrid devices and
only as current as the last policy run; group changes in Entra take a while; the ticket function must be on.

**Security:** use shared functional mailboxes only. `Ticket_Config.xml` can be read by every user; put addresses
that not everyone should see into the registry (then without phone and hours). Only administrators and SYSTEM can
write the two registry keys. SelfX checks every value when it reads it. The user sees the recipient and sends the
e-mail; a wrong value can only lead to a wrong recipient, never to more rights.

<a id="wiki"></a>
## Company wiki

Optional and off by default (`Wiki_Enabled` = `False`). When the function is on and `Wiki_Url` is valid, SelfX
shows a *Company wiki* button in the navigation. One click opens the address in the default web browser of the
user, for example a page with tips and tricks of your company. SelfX sends no data.

| Setting | Meaning |
| --- | --- |
| `Wiki_Enabled` | `False` (default) or `True`. |
| `Wiki_Url` | Address of the wiki. `https://` only, no user name or password, at most 2000 characters. If it is invalid, the button is not shown and a warning is written to the log. |
| `Wiki_Name` | Optional. Name on the button, up to 40 characters. Empty = the text "Company wiki" in the language of the user. |

The button runs in the user context; the service is not involved. The wizard (`tools\New-SelfXPackage.ps1`)
asks for the three values.

<a id="copilot"></a>
## Copilot Chat

Optional and off by default (`Copilot_Enabled` = `False`). When the function is on, the help dialog shows
the row *Ask Copilot Chat* with the button *Prepare text* (below the ticket when the ticket is on). **Not on a terminal server:** on Windows Server SelfX
never offers Copilot Chat, also with `Copilot_Enabled` = `True` (a warning is written to the log), so that no
facts of a server reach Copilot Chat. The package wizard does not ask for it for a package for Windows Server. Copilot Chat is the chat function in Microsoft 365.
**SelfX uses no interface and no token.** The user pastes the text into Copilot Chat themselves.

**Process:**

The dialog has three steps with the display "Step 1 of 3" and is not modal to the browser: it stays open while the
user works there.

1. *Describe:* The user describes the problem in their own words (optional, up to 1000 characters) and chooses
   *Next*. SelfX builds the text.
2. *Check:* SelfX shows the finished text in a preview. The user can read and change it (*Back* returns to step 1).
   *Copy and open Copilot* copies the text and opens the address from `Copilot_Url`.
3. *Paste into Copilot:* The dialog shows what to do in the browser (sign in with the company account, click into
   the input field, Ctrl+V, send, only follow steps that are understood, type no commands). *Copy text again* copies
   the text again, *Open Copilot again* opens the same checked address again (nothing else is opened). *Help with
   problems* explains three cases: Copilot does not open, Copilot asks for a sign-in or is not available, pasting does
   not work. SelfX does not check whether Copilot can be reached and makes no network access of its own.

Then the dialog asks *Did that help?* *Yes, problem solved* closes the dialog. *No, create a ticket* closes it and
opens the ticket dialog (only with `Ticket_Enabled` and a valid ticket address; otherwise the button reads *No, contact
support* and the dialog shows the address of the support from the help window, or opens the help window when there
is none). The ticket then has the note "Copilot Chat was tried" (shown as the field `Copilot Chat: tried`; can be
switched off) and the description of step 1 (check mark *Include my description*, on; cleaned like every other
ticket description). The answer of Copilot is never taken over or saved. The log names only events without
content: prompt prepared (size), copied, opened, copied again, opened again, helped yes/no, ticket from Copilot Chat.

**Entry points** (only with `Copilot_Enabled`, a valid `Copilot_Url` and mode Client): the help window (below the
ticket, with the hint "Quick help before you create a ticket"), the navigation button, the message bar after a failed
action ("Not solved? Ask Copilot") and the page *Device status* when at least one card shows an error or a warning
("Fix soon"). A missing script, a missing report and an unreachable service are not failed actions and show no
offer. The dialog can start at step 2 with a given description; it is cleaned like a typed one.

**What the text contains:** Windows version and build, SelfX version and language, days since the last restart,
drives (percent used, GB free), the device status and the type of network connection (LAN, Wi-Fi, mobile,
VPN) as well as the type of proxy.

**What the text does not contain:** device name, user name, domain, e-mail addresses, IP and MAC addresses,
serial numbers, logs, the VLAN ID (it is shown in *System information* and in the ticket, not in the text for
Copilot), the [network drives](#network-drives). If such data appears in the description, SelfX replaces it with placeholders (for
example `<email>`). Detection is not complete. Therefore the user sees the text before copying. The text is
limited to 6000 characters.

Limits of the placeholders:

- Names that the user types into the description (for example of a colleague) are not replaced. Step 1 asks the
  user not to write names.
- A version number with four parts up to 255 in a row (for example 4.18.2.1 or 1.2.3.4.5) looks like an IPv4
  address and is replaced by `<ip>` as a whole. Version numbers such as 1.463.553.0 stay.
- On a PC without a domain (workgroup) the computer name is replaced by `<device>`, not by `<domain>`.
- The rows of the device status are English, also when the window shows another language, so that Copilot
  reads them the same way on every device.

| Setting | Meaning |
|---|---|
| `Copilot_Enabled` | `False` (default) or `True`. |
| `Copilot_Url` | Address that is opened. Default `https://copilot.cloud.microsoft`. Must start with `https://`, must not contain credentials and may have at most 500 characters. |
| `Copilot_Audience` | `User` (default): simple answers. `Admin`: technical answers for IT staff. |
| `Copilot_Include_AppNames` | `True` (default): names of faulty company apps may appear in the text (only apps of the device and apps named in `Health_Config.xml`; apps of user accounts are not named). `False`: only without names and error codes. |
| `Copilot_Clear_Clipboard` | `False` (default) or `True`: SelfX clears the clipboard later. See below. |
| `Copilot_Clear_Clipboard_Seconds` | 30 to 600, default 180. |
| `TerminalServer_Copilot` | Only `Off` (default): Copilot Chat is never offered on Windows Server. Any other value is `Off` and a warning is logged. |

**Clear the clipboard (optional):** With `Copilot_Clear_Clipboard` = `True`, SelfX starts a timer when copying.
After it expires, SelfX clears the clipboard, but only if the text of this copy operation is still in it.
SelfX reads no other content for this. If the user has copied something else in the meantime, it stays unchanged.

Limits you should know:

- SelfX cannot detect whether the user has pasted the text. Therefore the time of 180 seconds leaves room for
  sign-in and verification in Copilot Chat.
- If the user closes SelfX earlier, SelfX clears the clipboard on closing, with the same check (only while the text
  of this copy is in it). Paste the text into Copilot Chat before closing SelfX. If another program holds the
  clipboard at that moment, SelfX tries once more and then closes without clearing (warning in the log).
- The clipboard history (Win+V) is not cleared. Per Windows request the text does not get there in the first
  place. This does not replace a DLP solution.

**Adjust the instruction to Copilot:** The instruction is in the language files under `Copilot_Prompt_User` (for
users) and `Copilot_Prompt_Admin` (for IT staff). The placeholder `{DATA}` must appear exactly once. The text may
have at most 3000 characters. If it does not follow this, SelfX uses the built-in text.

**Security:** The address comes only from `Tool_Config.xml`, which only administrators can change. SelfX makes no
network connection and calls no service. The text is created from local values. The log records only audience,
length and host, never the text. Decide before switching it on whether your policies allow users to paste text
from SelfX into Copilot Chat.

<a id="logs"></a>
## Logs and retention

SelfX writes logs to `%ProgramData%\SelfXService\Logs`. There is one file per script and day, `<script>_<date>.log`.
Each line has the local time of the device:

```text
2026-11-06 13:29:56.522 | Info    |  52068 | SelfX 3.1.1 opened: language de (setting de), page ''.
2026-11-06 13:30:04.426 | Warning |  52068 | Message (Warning): Windows restarts in about 30 seconds. ...
```

| Folder | Content | Readable by |
|---|---|---|
| `Logs` | Scripts as SYSTEM, `SelfXService.log` (audit trail of the service), `SelfXService.Requests.log` (requests, refusals, whole output of the actions), `Install.log`, `Uninstall.log` | SYSTEM and administrators |
| `Logs\Users\<SID>` | Scripts of the user: window, status icon, user actions (on a PC; on a terminal server only as a fallback) | the user, SYSTEM and administrators |
| `%LOCALAPPDATA%\SelfX\Logs` | The same logs of the user on a terminal server (fallback on a PC); see [Place of the user log](#terminal-server-log-place) | the user and administrators (rights of the profile); SYSTEM never reads there |
| `Logs\Runs` | Run files of the [debug mode](#debug-mode) (only while an administrator switched it on) | SYSTEM and administrators |

The window logs its start, every action and every message shown. The result of every action and language
changes are logged too. The logs contain no passwords and no secrets.

**One message, one entry:** every entry starts with its time. A message with a line break continues on the next
line, indented under the text of the entry. Control characters (including the escape character of a terminal; the tab stays) and
the line and paragraph separators of Unicode are replaced by `?`, as in `SelfXService.log`. So no text that gets
into a log, for example from an error message, can fake an entry of its own. The same function does this for the
window, the status icon and every script.

**Retention:** Files older than `Log_Retention_Days` (default **90** days) are deleted:

- The service deletes old logs in `Logs` once a day.
- Each user deletes old files in their own folder, at most once a day. The service never deletes there,
  because a deletion as SYSTEM must not follow a link that a user created.

`Uninstall.ps1` keeps the logs. With `-RemoveLogs` they are deleted.

**Finding an action as SYSTEM:** use the run ID. What it is and how it leads from a ticket to the run: [Run ID](#run-id). A refused request has a reason code at the start of its line in `SelfXService.Requests.log` (`[R15] ...`). List of the codes: [Architecture](Architecture.md#pipe-protocol).

**Two service logs:** `SelfXService.log` is the audit trail: lines of the service, the start and end line of every action as SYSTEM
with at most 8 lines (256 characters) of its output, and the problems of the checks before a start. `SelfXService.Requests.log`
holds what requests cause: refusals (20 lines a minute, the rest counted), errors of requests and connections, the status checks of the
window and the whole output of every action. A user can start at most 20 System actions per hour (then `BUSY`, R39); each problem of
the checks before a start reaches `SelfXService.log` at most once per reason code and hour, and both limits are kept over a restart
(`Cache\AuditLimits.json`). Each file rotates at
5 MB and keeps three older files (`.old`, `.2.old`, `.3.old`; at most 40 MB together). Details and arithmetic:
[Architecture](Architecture.md#two-service-logs).

**Windows event log:** The service also writes events to its own log *SelfX* (Event Viewer: *Applications and
Services Logs*): security events, actions as SYSTEM (started, succeeded, failed) and health rows that change to
*Error*. Every signed-in user can read this log, so it contains no user names and no detail texts. The SID of
the user who started an action is written only with `EventLog_CallerSid` = `True`; switch it on only when your
SIEM needs it and your rules for personal data allow it. `Uninstall.ps1` removes the log. IDs and fields:
[installation guide](Installation.md#windows-event-log).

<a id="run-id"></a>
## Run ID

A run ID is the number that ties one run of a script as SYSTEM to everything it left behind: the ticket of the
user, the logs and the Windows events. With it you find that one run, even when several users or several runs
of the same day are in the log. You do not have to compare times.

**What it is.** The service makes a run ID of 8 characters (for example `K7M2QX4P`) every time it starts a script
as SYSTEM. It draws the characters at random from `23456789ABCDEFGHJKMNPQRSTVWXYZ` (no 0, 1, I, L, O, U). It is not a
counter and holds no name, no SID, no time and no device. It grants nothing: no request carries one and the service
never reads one. The window only gets it back for `RUN` and `APPRETRY`. User actions have none. Technical details:
[Architecture](Architecture.md#pipe-protocol).

**Where the user sees it.** After a failure or a time-out the row of the result shows it. *Send logs to support*
shows it for every outcome, so the support can find the report of that run. A ticket that the user
opens from this result (also through *Ask Copilot*, then *No, create a ticket*) carries it in the field `Run ID`, with
the name of the solution or of the line of the device status, for example `Run ID: K7M2QX4P (Restart the network connection)`.
A ticket from the help window or the navigation, or after a user action, has no such field. Every ticket can also list what the user
tried since the window was opened (*Already tried*); there the run ID stands behind each run as SYSTEM.

**From the ticket to the run.** Take the number from the ticket, then:

1. `SelfXService.log` in `%ProgramData%\SelfXService\Logs` has a start line and an end line of the run. They name the script,
   who asked, the time, the exit code and the run time, and the times of the file or signature check. When the output was longer
   than 8 lines or 256 characters, the whole output is in `SelfXService.Requests.log` below `Output of run K7M2QX4P ...`.
2. Every line that the script itself wrote starts with `[Run K7M2QX4P]`. They are in the script log
   `<script>_<date>.log` in the same folder and show what the script did and where it failed.
3. The events 4010 (start), 4011 (success) and 4012 (failure) in the Windows log *SelfX* carry the number in their
   last field. In a SIEM, filter on that field (fields: [Installation](Installation.md#fields-for-a-siem)).
4. The window wrote its own log line for the result in `Logs\Users\<SID>`; it ends the same way, with `run K7M2QX4P`.

The machine logs in `Logs` need an administrator. The events can be read by every user.

```powershell
# Start and end line of the run in the service log, and its whole output in the request log (as administrator).
$runId = 'K7M2QX4P'
Select-String -LiteralPath (Join-Path $env:ProgramData 'SelfXService\Logs\SelfXService.log') -Pattern "run $runId" -SimpleMatch
Select-String -LiteralPath (Join-Path $env:ProgramData 'SelfXService\Logs\SelfXService.Requests.log') -Pattern "Output of run $runId" -SimpleMatch -Context 0, 40

# What the script wrote: every script log of the folder (as administrator).
Get-ChildItem -LiteralPath (Join-Path $env:ProgramData 'SelfXService\Logs') -Filter '*.log' -File |
    Select-String -Pattern "[Run $runId]" -SimpleMatch

# The three events of the run.
Get-WinEvent -FilterHashtable @{ LogName = 'SelfX'; Id = 4010, 4011, 4012 } |
    Where-Object { $_.Properties[$_.Properties.Count - 1].Value -ceq $runId } |
    Select-Object TimeCreated, Id, @{ Name = 'Script'; Expression = { $_.Properties[1].Value } }
```

**What it is not.** It is not the number of your ticket system. The background check and `HEALTH` have run IDs too,
but only in the logs, never in a ticket. It does not replace the device logs that *Send logs to support* collects.

<a id="debug-mode"></a>
## Debug mode

When an error cannot be found with the normal logs, an administrator can switch on a debug mode of the service for a
limited time.

**Switch it on.** Set the value `DebugUntilUtc` (text, `REG_SZ`) in `HKLM\SOFTWARE\SelfX\Diagnostics` to a time in UTC in
the form `yyyy-MM-ddTHH:mm:ssZ`, for example `2026-12-05T16:00:00Z`. Example script for Intune:
[Debug mode with Intune](Installation.md#debug-mode-with-intune).

- The installation creates the key with the rights of the trust anchor (owner Administrators; SYSTEM and Administrators may
  change it, users may read it; rights not inherited); the uninstallation removes it. Only the value needs to be set.
- The service uses the key only when SYSTEM and Administrators are the only accounts that own it or may change it (the same
  check as for the trust anchor). Otherwise debug mode stays off and the service writes event 4018.
- It lasts at most 72 hours after the last change of the key; a later time is cut. After the time it ends by itself. To end
  it earlier, delete the value. An update of SelfX leaves a key that is as expected untouched. When the installation removes foreign
  values or a sub key, the value stays and the 72 hours start again from that moment. When it has to repair the owner or the
  rights, it also deletes the value (debug mode off): another account could have written it. A last change of the key that lies more
  than 5 minutes after the clock of the device (the clock was turned back) is invalid: debug mode stays off.
- On and off are the events 4016 and 4017 in the log *SelfX* ([Windows event log](Installation.md#windows-event-log)).
- A policy can switch it on too: `DebugUntilUtc` in `HKLM\SOFTWARE\Policies\SelfX` ([Policies](Policies.md#the-values)). There the
  72 hours count from the first time the service sees the value.
- No request to the service and no file of the package can switch it. It is not a setting of `Tool_Config.xml`.

While it is on:

| What | Where | Limit |
|---|---|---|
| One run file per action as SYSTEM: standard and error output, exit code, SID of the caller, times | `Logs\Runs\<time>-<run id>-<script>.log` | 1 MB per file, 200 files, 14 days |
| One trace line per request to the service: kind of request, length, answer, reason code, time | `SelfXService.Requests.log` | 20 lines per minute, the rest in one summary line |
| The service sets `SELFX_DEBUG` = `1` for the scripts, and `Write-SelfXLog` knows the level `Debug`. The scripts that come with SelfX write no lines of this level yet; own scripts of the company can use it. | `Logs\<script>_<date>.log` | as every log |

The background check gets no debug mode. A run that started in debug mode keeps it until it ends. Old run files are
deleted once a day, also after the debug mode has ended. The service logs keep their size in debug mode (5 MB per file, three
older files each, in every mode); the older files stay with `Log_Retention_Days`. Only SYSTEM and Administrators can read `Logs\Runs`; when the folder is a link or another account has
a right on it, no run file is written (one line in `SelfXService.log`).

The limit of 200 run files counts all runs, from every user: many runs push older files out. The start and the end of every
run stay in `SelfXService.log`.

*Send logs to support* takes only the last 2 MB of each log file. For an elevated administrator it also takes `SelfXService.Requests.log`,
the older files of both service logs and the run files of `Logs\Runs` (unfiltered, see [Device logs for support](#device-logs-for-support)). A normal user gets neither; the
report of a normal user holds only the own actions, filtered.

Size: a run takes about 1 KB in `SelfXService.log` (about 1.5 KB with output outside ASCII). The trace adds at most 2.6 KB per
minute to `SelfXService.Requests.log`, 11.2 MB in 72 hours; that file and its three older files (5 MB each) hold it. On the disk
that is at most 40 MB for both service logs and 200 MB for run files.

**For users: detailed logging.** In *Settings* every user can switch on *Detailed logging (24 hours)*. Then the window and
the status icon of this user also write the level `Debug` into the user's own logs in `Logs\Users\<SID>`, which the user can
read anyway: one line per request to the service (kind of the request, the script of an action, kind of the answer, exit
code, duration), the change of a page and the answer of an action (status, exit code, duration). The values of a request
(the name of a check, the ID of an app) and the text of an answer are never written. The switch is stored in
`HKCU\Software\SelfX` (`VerboseLogUntilUtc`) and ends by itself after 24 hours. It never switches the service, writes nothing
to `HKLM` and changes nothing in `Logs\Runs`. On a terminal server it works the same way. A policy
(`User_Verbose_Log_Allowed` disabled, [Policies](Policies.md#the-values)) greys the switch out for every user.

**Never in a log, also not in debug mode:** contents of user files, the clipboard, tokens, passwords and the text of a
rejected request. New fields: a run file holds the run ID, the script, the SID of the caller, elevated or not, start and
end time (UTC), the result, the time of the checks, the process start, the run time, the number of processes that the
service ended after PowerShell had ended (only when there were any, reason code `R33`) and the output (`out` and `err`,
every line cleaned like the service log). A trace line holds the kind of request (`PING`, `STATUS`, `HEALTH`, `RUN`,
`APPRETRY` or `other`), its length, the kind of answer, the reason code and the time.

<a id="branding"></a>
## Branding

The company logo, icon and colors are in the section `Branding` of `Tool_Config.xml`. Copy the images before
packaging to `SelfX Service\Sources\Branding` (installed into `%ProgramFiles%\SelfXService\Config\Branding`). A value
that starts with `Branding\` is looked up in `Config\Branding`; another relative value is a default image of
SelfX in `App` (for example `Repair.ico`, `logo.png`); a full path is used as it is. A relative value with
`..` is ignored. An image directly in `Sources` (outside `Branding`) has no file class and stops the package
build. All keys are optional.

The bundled `Tool_Config.xml` contains **placeholders**: the logo "YOUR LOGO" and the contacts `support@example.com`
and `+1 555 0100`. Replace them with your values before packaging, or empty them to hide them. The company colors and
`Tool_Color` are empty: SelfX shows its accent (`Ui_Accent`, default *Pink*).

| Key | Default | Meaning |
|---|---|---|
| `Brand_Logo` | empty (no logo) | Logo at the top of the navigation. PNG, JPG, BMP, GIF or ICO. A transparent PNG suits both designs best. |
| `Brand_Logo_Height` | `40` | Height in the navigation (16 to 120 pixels). |
| `Brand_Icon` | `Repair.ico` | Icon of the window, the taskbar and the shortcuts. A 256 × 256 pixel `.ico` gives a sharp image. The delivered `Repair.ico` is a pink tile with a white wrench (taskbar button, shortcuts, Apps & Features); with this value the icon in the window (title bar, Alt+Tab) is the SelfX wrench in the accent (it changes with the accent). Any other value is shown as it is. The status icon always shows the SelfX wrench. |
| `Brand_Accent_Color` | empty (uses `Tool_Color`, then `Ui_Accent`) | Company color as `#RRGGBB` for buttons and selection of the window. SelfX chooses the text color automatically. Never used for the status icon. |
| `Brand_TitleBar_Color` | Mica | Color of the title bar as `#RRGGBB`. Windows draws it behind the window buttons and chooses light or dark button symbols itself. Empty = Mica, or the window background where Mica is off (high contrast, transparency effects off, remote session). On Windows without `DWMWA_CAPTION_COLOR` (Windows Server 2022) and without `SelfXNative.dll` the window paints the color itself and it does not reach under the window buttons. |
| `Brand_Run_Button_Color` | accent color | Color of the start buttons and of *Fix*. |
| `Brand_Info_Button_Color` | accent color | Color of the "More information" symbols. |

```xml
<Brand_Logo>Branding\contoso.png</Brand_Logo>
<Brand_Logo_Height>48</Brand_Logo_Height>
<Brand_Icon>Branding\contoso.ico</Brand_Icon>
<Brand_Accent_Color>#E20074</Brand_Accent_Color>
<Brand_TitleBar_Color>#3A0021</Brand_TitleBar_Color>
```

SelfX keeps every area in the configured color. Only text and symbols in a company color (accent, *More information*) and the
border of the start buttons are made lighter or darker when they would not be readable (WCAG AA: 4.5:1 for text, 3:1 for
borders); text on a colored area is white or black, whichever is readable. With a contrast theme of Windows SelfX uses only the
colors of Windows and no company color.

**Accent of the window, in this order:** `Brand_Accent_Color` (a valid `#RRGGBB`), else `Tool_Color` (a named color; an unknown
name keeps the former Cyan), else the accent *Pink* or *Blue*: the choice of the user (`HKCU\Software\SelfX`, value `Accent`; only
`Pink` or `Blue`, anything else counts as not set), else `Ui_Accent`, else *Pink*. The status icon uses only the accent, never a
company color. Note: `Tool_Color` has named colors of its own, also called `Pink` and `Blue`; they are other shades and not the
accents of `Ui_Accent`. A set `Tool_Color` always wins over `Ui_Accent`.

## Languages

The base language is German. With `Tool_Language` = `Auto`, SelfX follows the display language of Windows.
Users can choose a language themselves under "Settings" at the bottom of the navigation. The texts are in
`Sources\Languages\<language>.xml`. There are files for 24 languages, among them German, English, French, Spanish,
Italian, Dutch, Polish, Turkish, Arabic (right to left) and Chinese.

English is the reference and the fallback. The other languages were machine-translated.
**Have them checked by native speakers before a rollout.**

**Form of address.** German addresses the user with *Du*, and SelfX speaks about itself in the first person
("I"). One German text is the exception: the note at the end of a shortened ticket or report e-mail (`Mail_Cut_Text`) uses *Sie*, because it stands in the e-mail to the support. Every other language keeps one form in all of its texts, so that a text never mixes two forms:

| Rule | Languages |
|---|---|
| Polite form | French (*vous*), Spanish (*usted*), Italian (*Lei*), Portuguese (the third person, *o seu*), Dutch (*u*), Russian (*вы*), Ukrainian (*ви*), Turkish (*siz*), Indonesian (*Anda*, and *saya* for SelfX), Hindi (*आप*), Urdu (*آپ*), Persian (*شما*), Bengali (*আপনি*), Chinese (*您*), Korean (ending *-ㅂ니다*, not *-해요*), Vietnamese (*bạn* for the user, *tôi* for SelfX), Japanese (*です/ます*) |
| Informal form | Polish (*ty*). The Polish files use it in all texts, as Polish business software usually does. |
| No difference | English, Thai, Arabic, Swahili |

`Test-LanguageFiles.ps1` checks the rule with a word list per language (pronouns, possessives and the verb forms that
were found). It does not understand grammar: a new text can still be wrong. Japanese is not checked: its politeness is in
the verb endings, which a word list cannot judge. Write a text override of your own in the
form of its language. The notice in the bar of the window (`Reboot_Alert`) says the same in every language: restart the
device every day.

**Which language applies?** SelfX checks in this order:

1. The user's choice. *Automatic* means: continue with step 2. The choice is ignored if
   `Show_Language_Setting` = `False`.
2. `Tool_Language` in `Tool_Config.xml`.
3. The parent language. `de-CH` uses `de.xml`, `pt-BR` uses `pt.xml`.
4. If nothing matches, `de.xml` applies.

If a text is missing in the chosen language, it appears in English. A label therefore never stays empty.

**Structure of a language file:**

| Section | Content |
|---|---|
| `UI` | Texts of the window, dialogs, messages, device status and status icon. `{0}` and `{1}` are placeholders. |
| `SystemInfo` | Labels of the system information. |
| `Catalog/Categories` | Names of the categories. |
| `Catalog/Actions` | `Name`, `Explanation` and `Alerte_MSG` for each action `Id`. |
| `Catalog/Plain` | One `Group` per script (and `Fix_<Id>` per repair button of `Health_Config.xml`) with the fields `What`, `Why`, `Keeps`, `Loses` (`Nothing="true"` when nothing can be lost), `Duration`, `Running`, `Success`, `Failure`; optional `What_TerminalServer`, `Finding`, `NotNeeded`. A user action or a System action of the list of solutions that ends with exit code 3 shows its `NotNeeded` text as *Not needed any more* (nothing changed, no ticket); without a `NotNeeded` text exit code 3 is a failure (a System action with a special repair keeps its own codes). The same holds for the *Fix* button of the Intune service row (`Fix_IME`, the example repair `IME` of `Health_Config.xml`). The actions for a missing app end this way: see [Apps that are not installed](#apps-that-are-not-installed). Voice: "I" is SelfX, "you" is the user; one sentence has at most 14 words. |
| `Catalog/Search` | One `Entry` per action `Id` (and `Fix_<Id>`) with 6 to 40 `Keyword` elements: how a person without IT knowledge describes the problem, for example *Teams will not start* or *no sound*. Written per language, not translated word by word. A search word is plain text of 2 to 60 characters without control characters, format characters (except U+200C and U+200D), markup (`<`, `>`) and duplicates. It only fills the search; it never starts anything. |

**Apps that are not installed:**

<a id="apps-that-are-not-installed"></a>

The actions for an app end with exit code 3 and the window shows *Not needed any more* with the `NotNeeded` text of the
group, when the app is missing. Nothing is closed, started, removed or written then. SelfX asks no network and starts no
program to find out; it reads the file system, the registry (Office only) and the process list of the own session.

| Action (script) | The app counts as installed when |
|---|---|
| Teams (`SelfX_Teams_ResetCache.ps1`) | a Teams process runs in the own session, or `%LOCALAPPDATA%\Packages\MSTeams_8wekyb3d8bbwe`, `%APPDATA%\Microsoft\Teams` or `%LOCALAPPDATA%\Microsoft\Teams\current\Teams.exe` exists |
| Word, Excel, classic Outlook (`SelfX_Word_Reboot.ps1`, `SelfX_Excel_Reboot.ps1`, `SelfX_Excel_NewInstance.ps1`, `SelfX_Outlook_Reboot.ps1`, `SelfX_Outlook_TeamsAddIn.ps1`, `SelfX_Outlook_CleanAutoComplete.ps1`) | the app runs in the own session, or a valid program path is found (App Paths, or `InstallRoot` of the Office version, below Program Files; see `SelfXOffice.ps1`). The new Outlook is not classic Outlook. |
| Chrome (`SelfX_Browser_ClearChromeCache.ps1`) | a `chrome` process runs, or `chrome.exe` exists below Program Files or in `%LOCALAPPDATA%\Google\Chrome\Application`, or `%LOCALAPPDATA%\Google\Chrome\User Data` exists |
| Firefox (`SelfX_Browser_ClearFirefoxCache.ps1`) | a `firefox` process runs, or `firefox.exe` exists below Program Files or in `%LOCALAPPDATA%\Mozilla Firefox`, or a `Mozilla\Firefox\Profiles` folder exists below `%LOCALAPPDATA%` or `%APPDATA%` |
| OneDrive (`SelfX_OneDrive_Reboot.ps1`, `_Reset.ps1`, `_Run.ps1`) | `OneDrive.exe` exists in the path of the running process, in `%LOCALAPPDATA%\Microsoft\OneDrive` or below Program Files (`Microsoft OneDrive`) |
| Office license data (`SelfX_Office_ResetLicence.ps1`) | a license token folder exists (`%LOCALAPPDATA%\Microsoft\Office\Licenses` or `<version>\Licensing`); otherwise nothing is closed |
| Intune service (`SelfX_Intune_RestartService.ps1`, System; *Restart Intune service* and *Sync Intune* in the list of solutions, and the *Fix* button of the Intune service row when the repair `IME` is turned on) | the service `IntuneManagementExtension` exists |

The restart actions for Word, Excel and classic Outlook, and the Outlook add-in action, start the app when it is installed but not
running (the checked program path, no argument), so the text of the group is true: after the add-in action the add-in is enabled and
Outlook runs. When only the new Outlook runs, classic Outlook is started and the new Outlook is not touched.
The Outlook add-in action writes no registry key or value without classic Outlook. A Teams that is installed but was never
started on the device has no data folder and is shown as not installed. Firefox from the Microsoft Store keeps its profiles below
`%LOCALAPPDATA%\Packages\Mozilla.Firefox_...`: when it does not run, the action reports it as not installed (it would have
removed nothing there). Edge has no such check (Edge is part of Windows).

**Add a new language:**

1. Copy `en.xml` to `<language>.xml`, for example `cs.xml`.
2. Set `Culture`, `Name` and `NativeName` on the root element. For right-to-left scripts set
   `FlowDirection="RightToLeft"`.
3. Translate the texts. Keep element names, identifiers and placeholders.
4. Check the file:

   ```powershell
   & '.\SelfX Service\Test-LanguageFiles.ps1' -Culture cs
   ```

   The check reports missing keys, broken placeholders and unknown catalog entries.

A language file of your own (a culture that SelfX does not bring) is configuration: it is installed into
`%ProgramFiles%\SelfXService\Config\Languages`. SelfX offers it next to the bundled languages
(`App\Languages`). A file of your own with the name of a bundled language is ignored; the bundled file wins.

To change a single text for your company, for example the main title, do not edit a bundled language file. Use a text
override (next section).

### Change single texts (text overrides)

The bundled language files (`App\Languages`) are code: they come with every release, and a changed file would no longer match
`SelfX.Code.json`. Your own wording therefore goes into an optional **text override** (configuration): the file
`Texts\<language>.xml` in `Sources` of the package, installed to `%ProgramFiles%\SelfXService\Config\Texts`. A change needs a new
configuration, not a new code version, and a new release of SelfX does not overwrite it.

Example `Texts\de.xml` (only the texts to change):

```xml
<?xml version="1.0" encoding="utf-8"?>
<SelfX_Language Culture="de">
	<UI>
		<Main_Title_Text>Haben Sie ein Problem mit Ihrem Gerät? Wir helfen.</Main_Title_Text>
		<Action_Success_Text>Erledigt: {0}</Action_Success_Text>
	</UI>
	<Catalog>
		<Categories><Category Id="Device">Geräte</Category></Categories>
	</Catalog>
</SelfX_Language>
```

How it works:

- The file has the format of a language file, but only holds the texts that you change. The sections are `UI`, `SystemInfo` and
  `Catalog` (`Categories`, `Messages`, `Actions` with `Name`, `Explanation`, `Alerte_MSG`). The identifiers are the ones of
  `en.xml` and `de.xml`.
- SelfX loads the bundled file first, then the override. The name of the override is the culture of the **bundled file that was
  loaded**: a user of `de-CH` gets `de.xml` and therefore `Texts\de.xml`. An override only changes its own language, so create one
  file per language that you want to change (an English override does not change German texts).
- `Culture` must equal the file name. Other attributes of the root element (`NativeName`, `FlowDirection`) are ignored.
  An override cannot add a language and cannot replace a bundled file; for an own language use `Languages\<language>.xml`.
- A text is used only when all of this is true; otherwise SelfX keeps the bundled text:
  - it is not empty and not longer than **1500 characters**;
  - it has **no markup**: no `<` and no sequence such as `&amp;` or `&#60;` in the text that is shown (a plain `&` is fine, in the XML file you
    write it as `&amp;`; a `>` is allowed);
  - it has no control characters;
  - it has the **same placeholders** as the bundled text (`{0}` stays `{0}`, `{1:D2}` stays `{1:D2}`), and `SystemInfo_Export_Filter` keeps its
    number of `|` separators;
  - its identifier is given once.
- The Copilot prompts (`Copilot_Prompt_User`, `Copilot_Prompt_Admin`) cannot be overridden.
- `Flow_Confirm_EscHint` (the hint below a confirmation) marks the key and the answer with `[b]...[/b]`, for example
  `[b]Esc[/b] cancels. Nothing happens without your “[b]Yes[/b]”.` These two parts are shown bold. A text without exactly two marked
  parts is shown plain, without the marks.
- `Explanation` of an action: the first line is the short text in the list. *What does this solution do?* shows the plain-language
  texts of the action; the further lines of `Explanation` appear below them, so a longer explanation of your own stays visible.
- An identifier that no bundled file knows is **ignored** and written to the log of the user (`Logs\Users\<SID>`, see
  [Logs and retention](#logs-and-retention)). The log names the identifier and the reason, never the text.
- The file must be valid XML without a DTD, at most 512 KB, and not a link. Otherwise SelfX does not use it at all.
- The files in `Texts` are listed in `SelfX.Config.json` like your other configuration files. Nothing else may be in the folder
  (the package build stops on a file that is not named `<culture>.xml`).

Check your override before you build the package. The check uses the same code as SelfX and reports what SelfX would ignore:

```powershell
& '.\SelfX Service\Test-LanguageFiles.ps1' -Culture de
```

Errors are files and texts that SelfX would not use (invalid file, markup, wrong placeholders, too long); warnings are unknown
identifiers and an override without a bundled language file of the same name.

## Delivering changes safely

1. Back up the current XML files and scripts.
2. Check that all XML files remain valid.
3. Check that every script you add is in the package.
4. Test actions and confirmation texts on a test device, as a standard user.
5. Run the tests (see the [installation guide](Installation.md#step-4-test)).
6. Deliver changes only as a **new package version** (see the [installation guide](Installation.md#step-2-create-the-package)).

SelfX does not download configuration from the network. Every change is traceable in the package.
