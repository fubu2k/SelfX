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
  `SelfX-Service-<version>-policy.zip`, in the payload archive and in `tools\Policy` of the repository. They are not installed
  on the devices.
- **Computer only.** Every setting is a computer policy (`HKLM`). There is no user policy.
- **Order.** Policy before file: a value of the policy replaces the value of `Tool_Config.xml`, `Health_Config.xml` or
  `Network_Test_Config.xml`. A value that is not configured keeps the value of the file.
- **Checks.** Every value is checked like the value of the file (type, range, length, form). An invalid value is dropped and the
  value of the file applies; the log names the setting, never the value.
- **Protection.** SelfX uses the key only when SYSTEM and Administrators are the only accounts that own it or may change it (the
  same check as for the trust anchor). A group policy creates it like that. For the Intune import this is not yet tried on a
  device. Otherwise no policy applies at all and the service writes event 4019.
- **No policy, no block.** With event 4019, or when the key cannot be read, no value of the policy applies, also no blocked
  action: blocked actions are allowed again, as without a policy. While Windows writes the policy again, this can hold for a
  moment (see [Check and troubleshoot](#check-and-troubleshoot)).
- **Only settings.** A policy never adds a script, a path, a picture or an action. It can only block actions (also for
  administrators) and only switch a terminal server setting off.
- **When it applies.** The window reads the policy each time it opens, the status icon at sign-in, the service with every request
  and every 15 seconds. No new installation is needed. Exceptions: `Show_Tray_Icon` starts the status icon only when the
  installation created its autostart entry (`Show_Tray_Icon` of the package and, on a terminal server, `TerminalServer_Tray`).
- **Users see it.** As soon as the policy sets a value or blocks an action, *Settings* says *Some settings are managed by your
  organization*. *Settings* are always shown in the navigation. A greyed-out switch says *Managed by your organization*.
- **Default or fixed.** `Tool_Language`, `Tool_Theme`, `Ui_Accent` and `Show_Tray_Icon` are defaults: users can still change
  language, design, color and the status icon while that setting is shown. To fix the language, also switch off
  `Show_Language_Setting`. `Show_Theme_Button` disabled hides design and color, but a choice that a user saved before stays in
  effect for that user. `User_Verbose_Log_Allowed` disabled is fixed: the switch is greyed out.
- **Uninstall.** The uninstallation does not remove `HKLM\SOFTWARE\Policies\SelfX`: the key belongs to the group policy or to
  Intune. `ProgramData\SelfX\Cache\Policy.debug.txt` goes with the folder `Cache`.

## Active Directory: central store

1. Unpack `SelfX-Service-<version>-policy.zip`.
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

Each organization or site gets its own support address:

- **Active Directory:** one group policy per organizational unit.
- **Intune:** one profile per device group.

In it set *Support address of the organization* (`Ticket_Org_Mail`), optionally a copy (`Ticket_Org_Cc`), and the phone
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
| Support | `Support_Hours`, `Support_Phone_number`, `Show_Support_Phone`, `Support_Mail`, `Support_Teams`, `Support_Website`, `Provider_Name`, `Provider_Url`, `TerminalServer_Support_Mail` | as in the file; addresses: one plain address; links: https only |
| Ticket | `Ticket_Enabled`, `Ticket_Mail`, `Ticket_Org_Mail`, `Ticket_Org_Cc`, `Ticket_Subject_Tag` | as in the file |
| Window | `Tool_Name`, `Tool_Language` (`Auto` or one of the 24 languages), `Tool_Theme`, `Ui_Accent` (`Pink` or `Blue`), `Brand_Accent_Color`, `Default_Solution_Mode`, `Disturb_Warning`, `Show_Status_Page`, `Show_SystemInfo_Tab`, `Show_SystemInfo_Intune_Actions`, `Show_Support_Button`, `Show_Reboot_Warning`, `Show_Computer_Name_MainGUI`, `Show_Computer_Name_title_bar`, `Show_About_Button`, `Show_Theme_Button`, `Show_Language_Setting` | as in the file; a choice of the user (language, design, color) stays possible while its setting is shown |
| Status icon | `Show_Tray_Icon`, `Tray_Notifications`, `Tray_Pin_Icon`, `Tray_Poll_Seconds` (15-3600) | as in the file |
| Copilot Chat | `Copilot_Enabled`, `Copilot_Url`, `Copilot_Audience`, `Copilot_Include_AppNames`, `Copilot_Clear_Clipboard`, `Copilot_Clear_Clipboard_Seconds` (30-600) | as in the file; never on a terminal server |
| Company wiki | `Wiki_Enabled`, `Wiki_Url`, `Wiki_Name` | as in the file |
| Device status | `Health_IME`, `Health_BitLocker`, `Health_Defender`, `Health_Inventory` | yes/no; off = no row, no repair, not counted |
| Network | `Network_Enabled`, `Network_Microsoft` | yes/no; own targets stay in the file |
| Logs | `Log_Retention_Days` (1-3650), `DeviceLogs_Days` (1-60), `DeviceLogs_Compress`, `EventLog_CallerSid`, `User_Verbose_Log_Allowed`, `DebugUntilUtc` | see below |
| Actions | `BlockedActions` (sub key, list) | action Ids, at most 200 |
| Terminal server | `TerminalServer_Health`, `TerminalServer_RemoteHelp` | only `Off` |

Notes:

- **Blocked actions.** Enter Ids of the catalogue `Issues_List.xml`, for example `D_Defender_QuickScan`; case does not matter. A
  blocked Id blocks its script as a whole: the window hides every entry of it, and the service refuses it for every user, also for
  administrators (log code `R35`). Link actions are hidden by their Id. An Id that no entry of the catalogue carries blocks
  nothing; the logs name it.
- **Repairs of the device status.** Only actions of the catalogue can be blocked. A repair of the device status is blocked only
  when a blocked catalogue entry names the same script: the window then offers no button for it and leaves it out of *Fix all
  problems*. In the delivered package no repair has a catalogue entry, so `BlockedActions` blocks none of them. Example: a company
  that adds the repair `IME` (`SelfX_Intune_RestartService.ps1`) to `Health_Config.xml` blocks it with `Q_Intune_Restart` or
  `D_Intune_Sync`. A whole check, with its repair, is switched off with `Health_IME`, `Health_BitLocker` or `Health_Defender`.
- **Health checks.** Switching off BitLocker or Defender hides a security state in SelfX only. Intune compliance does not change.
- **Detailed logging.** `User_Verbose_Log_Allowed` disabled greys out the switch *Detailed logging (24 hours)* of every user; an
  earlier choice is ignored.
- **Debug mode.** `DebugUntilUtc` works like the value in `HKLM\SOFTWARE\SelfX\Diagnostics` ([Debug mode](Configuration.md#debug-mode)).
  The 72 hours count from the first time the service sees the value, because group policy and Intune write the key again and
  again. Set a new time to start again. The service keeps that time in `ProgramData\SelfX\Cache\Policy.debug.txt` (SYSTEM and
  administrators only); when it cannot write it, debug mode stays off. A new 72 hours start with a new value, when an administrator
  deletes the file, and with a new installation (the uninstallation empties `Cache`); an update keeps the file. When the file
  exists but cannot be read, or is not in its fixed form, debug mode of the policy stays off and the service log says why; delete
  the file to start again.

## What a policy never sets

The catalogue and its scripts, repairs and own checks, paths and pictures (`Brand_Logo`, `Brand_Icon`, `About_Logo`),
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
- **A blocked action** is in `SelfXService.log` with `[R35]`. An Id of `BlockedActions` that the catalogue does not have is named
  once in `SelfXService.log` and in the log of the window (*no catalog entry carries*).
- **Blocks without a policy.** Event 4019 and a key that cannot be read lift every block. The registry part of group policy
  deletes and writes its values again when it applies a changed policy (by default every 90 minutes plus up to 30 minutes, and
  only after a change; see [Group Policy processing](https://learn.microsoft.com/windows-server/identity/ad-ds/manage/group-policy/group-policy-processing#how-group-policy-processing-works)
  and [Group policy processing considerations](https://learn.microsoft.com/windows/security/operating-system-security/network-security/windows-firewall/tools#group-policy-processing-considerations)).
  In that moment a blocked action may be allowed once. A block narrows what users see and start; it adds no right that is not
  there without a policy (every System action is meant to be safe for every user).
- **Limit:** a local administrator can write the key. That is outside the protection of SelfX (see
  [The limit: local administrator](Architecture.md#the-limit-local-administrator)); even then a policy can only set the values of
  this list.

Not yet tried on a device: the rights of the key that Intune creates with an imported template (test R4-17), and the list
*Blocked actions* through the Intune import.
