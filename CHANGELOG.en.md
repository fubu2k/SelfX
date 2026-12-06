# Changelog

**English** | [Deutsch](CHANGELOG.md)

What changes from one version of SelfX Service to the next. The history of each file is in its header.

The version is the one line of `SelfX Service\Version.txt`. `Detection.ps1` must contain the same value, otherwise
Intune does not detect the update (the packaging checks this). A release gets the tag `v<version>`; the release
workflow checks that tag and `Version.txt` match.

## 3.1.2 (unreleased)

### Service and security

- The data folder `%ProgramData%\SelfX` is prepared in one step by the delete helper of the package (`SelfXService.exe /securedata:`),
  on one handle of the folder that does not follow a link, so no link can be swapped in between. A missing folder is created with its
  final owner (Administrators) and rights (SYSTEM and administrators full control, not inherited). An existing folder is kept only when
  it is a real folder that SYSTEM, the administrators or TrustedInstaller own and that no other account may change; then owner and
  rights are set first and the content is cleaned after that (links and entries of other owners are deleted, `Logs\Users` stays).
  Before, the folder was cleaned while users could still write to it, so a folder that a user created there (for example `Reports`)
  could survive the installation and SYSTEM later worked in it.
- Changed behaviour: a data folder that is a link or a file, that another account owns (also the own account of an administrator, for
  example after taking ownership) or that another account may change is deleted with its content (logs, reports, cache, inventory) and
  created new. When such a folder is in use by another program, the installation stops with an error.
- SYSTEM uses `ProgramData\SelfX`, `Logs`, `Reports` and the report folder of a user only when it is a real folder that SYSTEM, the
  administrators or the own account own and that no other account may change. Otherwise the logs of SYSTEM and of elevated
  administrators (`SelfXLog.ps1`) write nothing, the detection (`Detection.ps1`) writes no log line, and the device logs report ends
  with an error. The cleaning of old reports leaves such a folder of another user alone. Not tried on a device: installation and update
  over a data folder of another owner or over a folder in use, and the checks of `Test-InstallBinaries.ps1` that need administrator
  rights (the tests without administrator rights passed).
- `Uninstall.ps1 -RemoveLogs` deletes `%ProgramData%\SelfX` with the delete helper of the service, before the install folder is
  removed, and no longer by path at the end. A user can create that folder (for example again before the next try after exit code
  1618) and could swap a folder in it for a junction while it was deleted. Without the helper (install folder already gone) the
  folder stays. `Uninstall.log` then ends before the folder is deleted.
- The service reads and starts only a private copy of the installation, `%ProgramFiles%\SelfX\System\App` and `System\Config`,
  which only SYSTEM and administrators can open. Before, every user could read the files that the service checks and starts, so a
  user could open one of them in a way that nobody else could read it (or lock a part of it), and then no SYSTEM action started for
  any user. `Install.ps1` writes the copy with its final rights from the first moment and checks it with the same lists as `App` and
  `Config`; the service checks before every start that no other account can open anything in it (event 4005 otherwise).
- Changed behaviour: the installation takes about twice the disk space (each file is there twice). The window, the status icon and
  the users keep using `App` and `Config`. A configuration package (`-ConfigOnly`) also exchanges `System\Config`; on an
  installation without `System` (before 3.1.2) it stops without a change: install the full package first. Detection reports SelfX
  as not installed when the private copy is missing or holds another version, so Intune installs the full package again.
  `Uninstall.ps1` also removes the new work folders `SelfX.SystemConfigStage` and `SelfX.SystemConfigOld`.
- Not tried on a device: installation, update from 3.1.1, `-ConfigOnly`, uninstallation and Autopilot with the private copy, and a
  lock of a second signed-in user on a file of `App` or `Config` while an action starts (the tests without administrator rights
  passed, the lock test with the account of the test).

## 3.1.1 (2026-12-05)

The first release of SelfX Service as a product of its own: a calm, guided window for users, a package wizard that
explains every field, a hardened local service and one Intune package. SelfX runs on-premises with Intune integration.
Terminal servers are supported as a preview.

### Before the first roll-out

1. **Windows 11 25H2** (build 26200) or newer. On older versions the installer stops without a change. Add the
   requirement rule in Intune.
2. **PowerShell 7 as MSI** (7.6 LTS; Microsoft publishes no MSI from 7.7 on), machine-wide in the default folder, as its
   own Win32 app and as a dependency of SelfX. Not the MSIX or Store version. Without PowerShell 7 SelfX is still
   installed, so Autopilot is not affected, but no script starts. Details: [Installation](docs/Installation.md#requirements).
3. **Build your package** with the package wizard from `SelfX-Service-<version>-payload.zip`. You need no .NET SDK;
   nothing is compiled on the devices.
4. **Upload** the `.intunewin` and the detection script that the wizard writes.
5. **AppLocker or App Control:** allow the programs with the hash rules of the build, or with publisher rules for a
   signed package.

Defaults to know: the language follows Windows (`Tool_Language` = `Auto`), the color is *Pink* (`Ui_Accent`), the hint
before disruptive actions is on (`Disturb_Warning`), ticket, Copilot Chat and company wiki are off. Shortcut and entry
under Apps & features are named *SelfX Service*.

### For users

- **Calm, guided window** with rounded cards, light and dark appearance and the colors *Pink* or *Blue*. The start page
  says how the device is doing; a search finds common problems.
- **Confirm first:** every solution says in its row what happens, what stays, what can be lost and how long it takes.
  Nothing runs without *Yes*. The result stays in the row with the next step: *Create a ticket*, *Try again* or *Ask
  Copilot*.
- **More than 60 solutions**, among them Defender quick scan, Office licence reset, Outlook auto-complete, no sound, a
  window outside the screen, a second Excel instance, Citrix Workspace restart, Group Policy update, and password reset
  and security info as links. An action for an app that is not on the device says *Not needed any more* and changes
  nothing.
- **Device status** in plain words, with a **Fix** button where a repair exists, *Fix all problems* with one
  confirmation, *Free up space* with the freed size, *Rebuild search*, and the retry of a single company app.
- **System information** with the connection chain and, where Windows sets one, the VLAN ID of the network adapter.
- **Help window:** support contacts, ticket by e-mail, Copilot Chat in three guided steps, Remote Help or Quick Assist.
  The user sees every e-mail and sends it; SelfX sends nothing by itself.
- **Ticket and device logs:** written in the language of the window, with the run ID of a failed System action.
  Without classic Outlook the texts say that the user attaches the file. Files go to *Downloads › SelfX Reports* and are
  removed after 14 days.
- **Status icon** next to the clock with its own entry *SelfX Service* in the taskbar settings; a short notice after an
  update.
- **Accessible:** keyboard, screen readers, text size, contrast themes and display scaling; 24 languages (machine
  translations outside German and English). *Detailed logging (24 hours)* can be switched on by every user.

### For IT

- **Package wizard** (window and console): builds `.intunewin`, detection script and a short Intune or server guide in
  one run. Every field has an explanation. Optional second package with only the configuration
  (`Install.ps1 -ConfigOnly`).
- **Policies:** group policy or Intune can set settings without a new package (`SelfX.admx` with `en-US` and `de-DE`,
  release file `SelfX-Service-<version>-policy.zip`): support contacts, ticket, pages, design, checks, logs and a list
  of blocked actions. A policy never adds a script, a path or an action. See [Policies](docs/Policies.md).
- **Tickets to the right team:** one assignment is one OU or one Autopilot group tag, optionally with an Intune device
  category, and has its own mailbox. See [Multiple organizations](docs/Configuration.md#multiple-organizations).
- **Monitoring:** device status in Intune Remediations (`tools\Intune\Detect-SelfXHealth.ps1`), an inventory file for
  Log Analytics and the Windows event log *SelfX* with run IDs and reason codes. See [Monitoring](docs/Monitoring.md).
- **Debug mode** for a limited time (at most 72 hours), switched by an administrator through a protected registry key or a
  policy. See [Debug mode](docs/Configuration.md#debug-mode).
- **Checks can be switched off:** the Intune service, Defender and BitLocker in `Health_Config.xml`, for devices that do
  not need them.
- **Terminal servers (preview):** Windows Server 2022 and 2025 as session host. SelfX offers only actions for the own
  session, the status icon is off by default, and users send the logs of their own session. The user log stays in the
  profile for Citrix Profile Management and FSLogix. Installed without Intune.

### Installation and update

- **PowerShell 7 first:** `Install.ps1`, `Uninstall.ps1` and `Collect-DeviceLogs.ps1` are started with Windows
  PowerShell 5.1 and go on in PowerShell 7 after a check of path, rights, version and Microsoft signature. Without a
  usable PowerShell 7 they stay in Windows PowerShell 5.1. The Intune install command does not change.
- **Update with a way back:** the new version is copied and checked first, then exchanged by renames. When a step fails,
  the version of before comes back; an interrupted update is finished or undone by the next run.
- **Clear exit codes for Intune:** 0 success, 1618 transient failure (Intune tries again), 1 every other failure.
- The installer stops before any change when `-InstallFolder` is no full path or names a system folder or a folder with
  other content.
- Update and uninstallation close open windows and status icons first.
- Releases are built by the release workflow with `tools\SelfXRelease.Common.ps1`: payload archive
  `SelfX-Service-<version>-payload.zip`, the policy archive, an SBOM and `SHA256SUMS.txt`.

### Service and security

- The service runs only scripts that are listed as System actions in the installed catalogue. Users never pass a path,
  code or arguments.
- Before every start the service checks the rights of the installation and the files against their lists. Code (`App`)
  and configuration (`Config`) have their own file lists. Trust by hash or by signature; AppLocker and App Control for
  Business (WDAC) are supported.
- The pipe accepts only local users, limits connections and requests per user and gives every request one deadline.
  Health checks have their own slot and do not block repairs.
- **One job object per run:** processes a System script leaves behind are ended with the run.
- **Several users on one device:** disturbing actions are blocked while another user is signed in, also in a
  disconnected session. The device logs report contains only the user's own data and own actions; a privacy filter
  replaces names, addresses and secrets.
- `SeLoadDriverPrivilege` stays only for the restart of the network adapters.
- No third-party DLL on the device. The programs are built once (.NET 10, self-contained) and checked by hash; NuGet
  packages come only from nuget.org with a required signature.
- Every package carries the licence texts (`App\Licenses`, `Licenses` in the configuration package).

### Documentation

- README, installation, configuration, package wizard, policies, monitoring, code signing, architecture and user manual
  in English and German, with screenshots.
- New sections on the run ID, the debug mode, multiple organizations, terminal servers with Citrix and FSLogix, and the
  PowerShell 7 requirement.

### Known limits

- **Terminal servers** are a preview until they have been tested on a server (Windows Server, Citrix VDA, FSLogix,
  Citrix Profile Management).
- **Not yet tried on a device:** the Intune import of `SelfX.admx` and a group policy of a domain, the roll-out of an
  update through Intune, Autopilot / ESP with the PowerShell 7 restart, two signed-in users on one device, and screen
  readers on every page.
- Translations outside German and English are machine-made and not checked by native speakers.
- The taskbar button of the window shows the pink default icon, also with the accent *Blue* (Windows takes the program
  icon). Title bar and Alt+Tab follow the accent.
- The OU of a ticket assignment is as current as the last Group Policy run with contact to a domain controller. A value set
  by an assignment script stays when a device loses its group tag or category.
- The text for Copilot Chat does not replace names that the user types into the description.
- An app counts as installed when its program or data folder exists. A new Teams that was never started is shown as not
  installed.
- The PowerShell 7 that Microsoft plans to ship with Windows as an MSIX package is not used by SelfX.

### Origin

SelfX was created by Damien Van Robaeys; Wolfgang Baeck built SelfX Service on it
([wbaeck/SelfX](https://github.com/wbaeck/SelfX)). See the [README](README.md#upstream-and-credits).
