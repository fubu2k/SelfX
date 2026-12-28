# Policies (group policy and Intune)

**English** | [Deutsch](de/Policies.md)

With a policy you change settings of **SelfX Service** on many devices without a new package: in Active Directory with a group
policy, in Intune with the ADMX import. The policy is written to `HKLM\SOFTWARE\Policies\SelfX` and comes before the
configuration files of the package. It is written for administrators.

## Contents

1. [How it works](#how-it-works)
2. [Active Directory: central store](#active-directory-central-store)
3. [Intune: import the template](#intune-import-the-template)
4. [Several organizations](#several-organizations)
5. [The values](#the-values)
6. [What a policy never sets](#what-a-policy-never-sets)
7. [Check and troubleshoot](#check-and-troubleshoot)

## How it works

- **Files.** `SelfX.admx` with `en-US\SelfX.adml` and `de-DE\SelfX.adml`. They are in the release file
  `SelfX-Service-<version>-admx.zip`, in the payload archive and in `tools\Policy` of the repository. They are not installed
  on the devices. The release file also holds `LICENSE.md`, the licence of SelfX Service.
- **Computer only.** Every setting is a computer policy (`HKLM`). There is no user policy.
- **Order.** Policy before file: a value of the policy replaces the value of `Tool_Config.xml`, `Health_Config.xml` or
  `Network_Test_Config.xml`. A value that is not configured keeps the value of the file.
- **Checks.** Every value is checked like the value of the file (type, range, length, form). An invalid value is dropped and the
  value of the file applies; the log names the setting, never the value.
- **Protection.** SelfX uses the key only when SYSTEM and Administrators are the only accounts that own it or may change it (the
  same check as for the trust anchor). A group policy creates it like that. For the Intune import this is not yet tried on a
  device. Otherwise no policy applies at all and the service writes event 4019.
- **No policy, no block.** With event 4019 no value of the policy applies, also no blocked action: blocked actions are allowed
  again, as without a policy. When the key cannot be read, the values of the files apply, but an action that the service read as
  blocked before stays blocked, also while Windows writes the policy again (see [Check and troubleshoot](#check-and-troubleshoot)).
- **Only settings.** A policy never adds a script, a path, a picture or an action. It can only block actions (also for
  administrators) and only switch a terminal server setting, the support agent, the paths of the network drives and their check off.
- **When it applies.** The window reads the policy each time it opens, the status icon at sign-in, the service with every request
  and every 15 seconds. No new installation is needed. The status icon follows a change of `Show_Status_Page` or
  `Show_Theme_Button` after the next sign-in.
- **Users see it.** As soon as the policy sets a value or blocks an action, *Settings* says *Some settings are managed by your
  organization*. *Settings* are always shown in the navigation. A greyed-out switch says *Managed by your organization*.
- **Default or fixed.** `Tool_Language`, `Tool_Theme`, `Ui_Accent` and `Show_Tray_Icon` are defaults: users can still change
  language, design, color and the status icon while that setting is shown. To fix the language, also switch off
  `Show_Language_Setting`. To fix design and color, also switch off `Show_Theme_Button`: then only `Tool_Theme` and `Ui_Accent`
  apply, in the window and the status icon; a choice that a user saved before is ignored (it is not deleted and applies again when
  the setting is switched on). `User_Verbose_Log_Allowed` disabled is fixed: the switch is greyed out.
- **Enabled, disabled, not configured.** A yes/no setting writes 1 when enabled and 0 when disabled; not configured keeps the value
  of the package. A text, number or choice setting writes its value when enabled; disabled and not configured write no value, so the
  value of the package applies (tests R4-11, R4-13 and R4-25 with the local group policy editor; Intune not yet tried). The number
  fields offer the value of the package (`Log_Retention_Days` 90, `DeviceLogs_Days` 7, `Tray_Poll_Seconds` 60,
  `Copilot_Clear_Clipboard_Seconds` 180). `Wiki_Name` not configured shows the text of the language file.
- **Status icon.** `Show_Tray_Icon` enabled: the icon starts at sign-in when the installation created its autostart entry, and
  otherwise as soon as the user opens SelfX. Disabled: the icon does not start; an icon that is already running ends at sign-out.
  On a terminal server `TerminalServer_Tray` of the package decides as well. The policy does not create or remove the autostart
  entry (`SelfXTray` under `HKLM\...\CurrentVersion\Run`): the installation sets it from the package. `TerminalServer_Tray` is not a policy value: only the package sets it. When the policy is disabled
  and the entry is there, SelfX still starts at sign-in, reads the policy and ends at once without an icon. `Show_Status_Page`
  disabled also takes the device status from the icon: a neutral icon, only the name as text, no status in its menu, no
  notifications about problems; a double click opens the start page. The notice after an update stays.
- **Colors.** `Brand_Accent_Color` comes before the accent *Pink* or *Blue* in the window; the status icon keeps *Pink* or *Blue*.
  The colors of the title bar, of the start and repair buttons and of the information symbols (`Brand_TitleBar_Color`,
  `Brand_Run_Button_Color`, `Brand_Info_Button_Color`) and `Tool_Color` stay in the package; without them the buttons and symbols
  follow the company color and the title bar the window background. A high contrast theme uses the colors of Windows.
- **Uninstall.** The uninstallation does not remove `HKLM\SOFTWARE\Policies\SelfX`: the key belongs to the group policy or to
  Intune. `ProgramData\SelfXService\Cache\Policy.debug.txt` goes with the folder `Cache`.

## Active Directory: central store

1. Unpack `SelfX-Service-<version>-admx.zip`.
2. Copy `SelfX.admx` to `\\<domain>\SYSVOL\<domain>\Policies\PolicyDefinitions`.
3. Copy `en-US\SelfX.adml` to `PolicyDefinitions\en-US` and `de-DE\SelfX.adml` to `PolicyDefinitions\de-DE`. Create a
   language folder when it is missing.
4. In the Group Policy Management Console: *Computer Configuration > Policies > Administrative Templates > SelfX Service*.

Without a central store: copy the same files to `C:\Windows\PolicyDefinitions` of the computer that edits the policy (also for a
local policy with `gpedit.msc`). Source: [Create and manage the Central Store](https://learn.microsoft.com/troubleshoot/windows-client/group-policy/create-and-manage-central-store).

## Intune: import the template

1. Intune admin center: *Devices > Manage devices > Configuration > Import ADMX > Import*.
2. ADMX file: `SelfX.admx`. ADML file: `en-US\SelfX.adml` (Intune takes only English). *Create*. Wait until the status is
   *Available*.
3. *Create > New policy*, platform *Windows 10 and later*, profile type *Templates > Imported Administrative templates (Preview)*.
4. Choose the settings below *SelfX Service*, then assign the profile to **device groups**.

Limits of the import (Microsoft Learn, [Import custom ADMX and ADML templates](https://learn.microsoft.com/intune/device-configuration/settings-catalog/import-custom-admx-templates)):

- The import is a **public preview**.
- At most 20 ADMX files, each at most 1 MB; one ADML file per ADMX file, English only.
- A combo box cannot be imported; `SelfX.admx` has none.
- `SelfX.admx` needs no `Windows.admx`: it uses no namespace of Windows.
- `Software\Policies\SelfX` is a registry place that the import allows
  ([ADMX policy ingestion](https://learn.microsoft.com/windows/client-management/win32-and-centennial-app-policy-configuration#overview)).
- A new version of `SelfX.admx` with the same settings cannot be uploaded over the old one: delete the profiles that use it,
  delete the old template, then import the new one.

## Several organizations

A template holds each setting once, so the editor shows one *Support address of the organization*. Several organizations do not
get several fields: they get several policies. Each policy holds the values of one organization and goes to the devices of that
organization only. A device sees exactly one of them. The local group policy editor (`gpedit.msc`) edits only the one local
policy of the device you sit at; it is for tests, not for several organizations.

**Active Directory (one organizational unit per organization):**

1. In the Group Policy Management console (`gpmc.msc`) create one group policy object per organization, for example *SelfX - Org A*,
   *SelfX - Org B* and *SelfX - Org C*.
2. Edit each one: *Computer Configuration > Administrative Templates > SelfX Service > Ticket*: *Ticket by e-mail* = Enabled and
   *Support address of the organization* = the shared mailbox of that support team; optionally *Copy address of the organization*,
   and under *Support* the phone number and hours of that team.
3. Link each object only to the organizational unit of its organization.
4. Settings that are the same for all (name, colors, blocked actions and so on) go into one more object at the parent unit.

**Intune (devices tagged in Microsoft Entra ID):**

1. Create one dynamic device group per organization. With the group tag of Windows Autopilot (stored as `OrderID`):
   `(device.devicePhysicalIds -any (_ -eq "[OrderID]:OrgA"))`; an extension attribute of the device works too
   ([dynamic membership rules](https://learn.microsoft.com/entra/identity/users/groups-dynamic-membership#rules-for-devices),
   [Autopilot device groups](https://learn.microsoft.com/autopilot/enrollment-autopilot#create-a-windows-autopilot-device-group-using-intune)).
2. Create one profile *Imported Administrative templates (Preview)* per organization with the values of that team.
3. Assign each profile to its group only. A device must be in only one of these groups; two profiles that set the same value for
   one device are a conflict, and the value is not set reliably.

In each policy or profile set *Support address of the organization* (`Ticket_Org_Mail`), optionally a copy (`Ticket_Org_Cc`), and the phone
number and hours of that site (`Support_Phone_number`, `Support_Hours`).

`Ticket_Org_Mail` and `Ticket_Org_Cc` work only while the ticket is on (`Ticket_Enabled`). With the ticket off, `Support_Mail`
applies; set it in the same profile when each site needs its own address.

Order of the address for the ticket, the help window and the device logs e-mail, with the ticket on:

1. an address set by hand for the device (`TicketMail` in `HKLM\SOFTWARE\SelfX\Support`),
2. the address of the organization from the policy,
3. the assignments of `Ticket_Config.xml` ([Multiple organizations](Configuration.md#multi-org)),
4. `Ticket_Mail`, then `Support_Mail`.

Use one plain address of a shared mailbox. On a terminal server the fixed `TerminalServer_Support_Mail` applies.

## The values

All values are below `HKLM\SOFTWARE\Policies\SelfX`. Yes/no values are `REG_DWORD` 1 or 0 (enabled or disabled), numbers are
`REG_DWORD`, all other values `REG_SZ`. The meaning of a setting is in [Configuration](Configuration.md#important-settings).

| Group | Values | Allowed |
|---|---|---|
| Support | `Support_Hours`, `Support_Phone_number`, `Show_Support_Phone`, `Support_Mail`, `Support_Agent`, `Support_Website`, `Provider_Name`, `Provider_Url`, `TerminalServer_Support_Mail` | as in the file; addresses: one plain address; links: https only; `Support_Agent`: only `Off` (the agent ID comes only from the package) |
| Ticket | `Ticket_Enabled`, `Ticket_Mail`, `Ticket_Org_Mail`, `Ticket_Org_Cc`, `Ticket_Subject_Tag` | as in the file |
| Window | `Tool_Name`, `Tool_Language` (`Auto` or one of the 24 languages), `Tool_Theme`, `Ui_Accent` (`Pink` or `Blue`), `Brand_Accent_Color`, `Default_Solution_Mode`, `Disturb_Warning`, `Show_Status_Page`, `Show_SystemInfo_Tab`, `SystemInfo_Drive_Paths` (only `Off`), `Show_SystemInfo_Intune_Actions`, `Show_Support_Button`, `Show_Reboot_Warning`, `Show_Computer_Name_MainGUI`, `Show_Computer_Name_title_bar`, `Show_About_Button`, `Show_Theme_Button`, `Show_Language_Setting` | as in the file; a choice of the user (language, design, color) stays possible while its setting is shown |
| Status icon | `Show_Tray_Icon`, `Tray_Notifications`, `Tray_Pin_Icon`, `Tray_Poll_Seconds` (15-3600) | as in the file |
| Copilot Chat | `Copilot_Enabled`, `Copilot_Url`, `Copilot_Audience`, `Copilot_Include_AppNames`, `Copilot_Clear_Clipboard`, `Copilot_Clear_Clipboard_Seconds` (30-600) | as in the file; never on a terminal server |
| Company wiki | `Wiki_Enabled`, `Wiki_Url`, `Wiki_Name` | as in the file |
| Device status | `Health_IME`, `Health_BitLocker`, `Health_Defender`, `Health_SecureBoot` (from 3.2.1), `Health_Inventory` | yes/no; off = no row, no repair, not counted |
| Network | `Network_Enabled`, `Network_Microsoft`, `Network_Drives` | yes/no; `Network_Drives`: only `Off` (no check of the file servers of the network drives); own targets stay in the file |
| Logs | `Log_Retention_Days` (1-3650), `DeviceLogs_Days` (1-60), `DeviceLogs_Compress`, `EventLog_CallerSid`, `User_Verbose_Log_Allowed`, `DebugUntilUtc` | see below |
| Actions | `BlockedActions` (sub key, list) | action Ids, at most 200 |
| Terminal server | `TerminalServer_Health`, `TerminalServer_RemoteHelp` | only `Off` |

Notes:

- **Blocked actions.** Enter Ids of the catalogue `Issues_List.xml`, for example `D_Defender_QuickScan`; case does not matter. A
  blocked Id blocks its script as a whole: the window hides every entry of it, and the service refuses it for every user, also for
  administrators (log code `R35`). Link and Settings actions are hidden by their Id. An Id that no entry of the catalogue carries blocks
  nothing; the logs name it.
- **Repairs of the device status.** Only actions of the catalogue can be blocked. A repair of the device status is blocked only
  when a blocked catalogue entry names the same script: the window then offers no button for it and leaves it out of *Fix all
  problems*. In the delivered package no repair has a catalogue entry, so `BlockedActions` blocks none of them. Example: a company
  that adds the repair `IME` (`SelfX_Intune_RestartService.ps1`) to `Health_Config.xml` blocks it with `Q_Intune_Restart` or
  `D_Intune_Sync`. A whole check, with its repair, is switched off with `Health_IME`, `Health_BitLocker` or `Health_Defender`.
  The service follows the same switch: while a check is off (by the policy or by `Enabled="false"` in `Health_Config.xml`), it
  starts no repair of that check for any user. The same holds for `Health_SecureBoot`; its check has no repair in the
  delivered package. A value of these four that is set but not valid, or a policy key that cannot be read, also counts as off for the
  service.
- **Health checks.** Switching off BitLocker, Defender or the Secure Boot certificates hides a security state in SelfX only. Intune
  compliance and the certificates of the device do not change. While `Health_SecureBoot` is off, the service does not write event 4025.
  SelfX up to 3.2.0 ignores `Health_SecureBoot`.
- **Detailed logging.** `User_Verbose_Log_Allowed` disabled greys out the switch *Detailed logging (24 hours)* of every user; an
  earlier choice is ignored.
- **Debug mode.** `DebugUntilUtc` works like the value in `HKLM\SOFTWARE\SelfX\Diagnostics` ([Debug mode](Configuration.md#debug-mode)).
  The 72 hours count from the first time the service sees the value, because group policy and Intune write the key again and
  again. Set a new time to start again. The service keeps that time in `ProgramData\SelfXService\Cache\Policy.debug.txt` (SYSTEM and
  administrators only); when it cannot write it, debug mode stays off. A new 72 hours start with a new value, when an administrator
  deletes the file, and with a new installation (the uninstallation empties `Cache`); an update keeps the file. When the file
  exists but cannot be read, or is not in its fixed form, debug mode of the policy stays off and `SelfXService.log` says why. When it
  says *not in the fixed form*, an administrator deletes the file to start again. An empty file counts as missing: the service writes
  a new record and the 72 hours start then.

## What a policy never sets

The catalogue and its scripts, repairs and own checks, paths and pictures (`Brand_Logo`, `Brand_Icon`, `About_Logo`), the agent ID of `Support_Agent`,
`Service_FileCheck`, `Service_Privileges`, the trust anchor, `TerminalServer_Tray`, `TerminalServer_Copilot`, `AdminOnly` of
`TerminalServer_Health`, `On` of `TerminalServer_RemoteHelp`, the shortcuts, the assignments of `Ticket_Config.xml`, network
targets, the target of the internet check and the links of catalogue actions (`Link_*`). These stay in the checked
configuration of the package.

The values of `HKLM\SOFTWARE\SelfX\Support` (group tag, category, an address of the device) stay where they are: they describe one
device; a policy describes a group.

## Check and troubleshoot

- **What applies:** `reg query HKLM\SOFTWARE\Policies\SelfX /s`.
- **Log of the window:** `Logs\Users\<SID>\SelfX_<date>.log` names the applied values (*Policy ... value(s) applied*) and every
  dropped value with the reason.
- **Event 4019** in the log *SelfX*: the key can be changed by another account; no policy applies. Correct the rights
  (SYSTEM and Administrators full control, users read).
- **A blocked action** is in `SelfXService.Requests.log` (the log of the requests) with `[R35]`, or with `[R41]` while the list is written again (see below). An Id
  of `BlockedActions` that the catalogue does not have is named once in `SelfXService.log` and in the log of the window (*no catalog
  entry carries*).
- **Blocks without a policy.** Event 4019 lifts every block at once. The registry part of group policy deletes the values
  of `BlockedActions` and writes them again each time it applies the policy (the list of `SelfX.admx` replaces the old values, it is
  not additive): after a change, by default every 90 minutes plus up to 30 minutes (see [Group Policy processing](https://learn.microsoft.com/windows-server/identity/ad-ds/manage/group-policy/group-policy-processing#how-group-policy-processing-works)
  and [Group policy processing considerations](https://learn.microsoft.com/windows/security/operating-system-security/network-security/windows-firewall/tools#group-policy-processing-considerations)),
  and with `gpupdate /force` also without a change, because `/force` reapplies all policy settings
  ([gpupdate](https://learn.microsoft.com/windows-server/administration/windows-commands/gpupdate)). So the service takes a reading of
  the list as final only when Windows last wrote the registry key `BlockedActions` at least 60 seconds before. When `BlockedActions` or
  the whole policy key is missing, the service takes that as final only when it has found it missing for 60 seconds without a break
  (it reads the policy at least every 15 seconds; without `BlockedActions` the policy key must also be unchanged for 60 seconds).
  Until then every Id that the service read in the list before stays blocked: while the list is empty, only partly written, missing
  or cannot be read, the action stays blocked for every user, also for administrators, and the log line has `[R41]`. An Id that you
  remove from the policy is allowed once the device has not written the list for 60 seconds (about a minute and a half at most when
  you remove the whole list). When the clock of the device is set back, the last change lies in the future and the Ids stay blocked
  until the clock passes it by 60 seconds. The service keeps the Ids in memory: when it starts
  exactly while the list is written again, it knows them from the next reading that finds them. A window that opens in that moment
  may show the action; the service refuses it. A block narrows what users see and start; it adds no right that is not there without
  a policy (every System action is meant to be safe for every user).
- **Limit:** a local administrator can write the key. That is outside the protection of SelfX (see
  [The limit: local administrator](Architecture.md#the-limit-local-administrator)); even then a policy can only set the values of
  this list.

Not yet tried on a device: the rights of the key that Intune creates with an imported template (test R4-17), and the list
*Blocked actions* through the Intune import.
