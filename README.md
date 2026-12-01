# SelfX Service

**English** | [Deutsch](README.de.md)

[![CI](https://github.com/fubu2k/SelfX/actions/workflows/service-ci.yml/badge.svg)](https://github.com/fubu2k/SelfX/actions/workflows/service-ci.yml) [![Release](https://img.shields.io/github/v/release/fubu2k/SelfX)](https://github.com/fubu2k/SelfX/releases) [![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE.md)

SelfX Service helps people without technical knowledge to fix common Windows problems
themselves: with Teams, Office, OneDrive, Outlook, Windows Update and the network.
They open one window, pick the problem and let the tool repair it, before they
call the support. It is made for Windows 11 devices that are managed with Intune.
It works fully offline and needs no backend. Terminal servers with Windows Server
2022 or 2025 are supported too; they are installed without Intune
([Installation](docs/Installation.md#windows-server-terminal-server)).

It is installed machine-wide. It runs actions either as the signed-in user or,
through the local **SelfXService** Windows service, with SYSTEM rights. No network access, SCCM or Intune is
needed to fix a problem. See [Features](#features-of-selfx-service).

SelfX has no central backend, push messaging or centralized task reporting.

This repository ([fubu2k/SelfX](https://github.com/fubu2k/SelfX)) is a fork of
[wbaeck/SelfX](https://github.com/wbaeck/SelfX) and is developed **only for
SelfX Service**. SelfX Standard (per user) and SelfX Admin of the upstream
projects are not part of this fork; use the upstream repositories if you need
them. The work in this fork concentrates on the security, the tests and the
deployment of SelfX Service: see
[Security hardening in this fork](#security-hardening-in-this-fork) and the
[Changelog](CHANGELOG.en.md). Current version: **3.1.0**.

## Download and test in 10 minutes

1. Open the [latest release](https://github.com/fubu2k/SelfX/releases/latest) and download all of its files into one folder.
2. Check the files. Run this in PowerShell in that folder. Every line must start with `OK`:

   ```powershell
   Get-Content -LiteralPath .\SHA256SUMS.txt | ForEach-Object {
       if ($_ -match '^([0-9a-f]{64})  (\S+)$') {
           $hash = (Get-FileHash -LiteralPath $Matches[2] -Algorithm SHA256).Hash.ToLowerInvariant()
           '{0}  {1}' -f $(if ($hash -eq $Matches[1]) { 'OK    ' } else { 'FAILED' }), $Matches[2]
       }
   }
   ```

   If a line says `FAILED`, do not use the file.

3. Choose one way:
   - **Test quickly:** use `SelfX-Service-<version>.intunewin` with the default configuration (sample company *Contoso*). Upload `SelfX-Service-<version>.Detection.ps1` as the detection script in Intune.
   - **Make your own package:** unzip `SelfX-Service-<version>-payload.zip` and double-click `tools\Start-SelfXPackageWizard.cmd` (a window; the console version `tools\New-SelfXPackage.ps1` does the same for automation). It asks a few questions (logo, support contact, ticket address) and writes your own `.intunewin`, the detection script and a short Intune guide. It needs the Microsoft Win32 Content Prep Tool (`IntuneWinAppUtil.exe`).

More details: [Installation](docs/Installation.md) and [Guided setup](docs/Guided-Setup.md).

## Screenshots

The screenshots were taken with SelfX Service 3.1 and show sample data (fictional organization
*Contoso*, contacts on example.org) and the placeholder logo of the delivered configuration.

**Troubleshooting:** actions in plain language, with search, categories and an
explanation for each action.

![Troubleshooting page with the status banner and common problems, light appearance, pink accent](docs/images/selfx-home-light-pink-en.png)

**Device status:** the results of the background checks, problems first, with
a **Fix** button where a repair is available.

![Device status page with problems and warnings, dark appearance, pink accent](docs/images/selfx-device-status-en.png)

**System information:** everything the support team asks for, in one place,
ready to copy or export.

![System information page with the connection chain and device data, light appearance, blue accent](docs/images/selfx-system-information-en.png)

**Dark appearance and color variant:** *Automatic* follows the dark or light mode of Windows;
each user can also choose *Dark* or *Light* and the color *Pink* or *Blue* in the settings.

![Troubleshooting page, dark appearance, blue accent](docs/images/selfx-home-dark-blue-en.png)

**Confirmation before an action:** SelfX explains what happens, what stays unchanged and
what can be lost. Nothing runs without your *Yes*.

![Confirmation of an action with what happens, what stays unchanged, what can be lost and how long it takes](docs/images/selfx-confirm-inline-en.png)

**Result in the row:** after *Yes* the row shows the steps and the result. When something did not work, the next step is right there:
create a ticket or try again.

| It worked | It did not work |
|---|---|
| ![Result of a solution: That worked, with the steps confirmed, running and result](docs/images/selfx-result-success-en.png) | ![Result of a solution: That did not work, with the error code and the buttons Create ticket and Try again](docs/images/selfx-result-failed-en.png) |

**Help in the navigation:** with `Ticket_Enabled` the button *Open a ticket with IT support* appears, with `Copilot_Enabled` also *Ask Copilot Chat* (both off by default).

**Adaptive window:** in a narrow window the navigation shows only icons and the
cards rearrange.

**Status icon next to the clock:** a wrench in the accent with a ring that shows the device status in color and
shape; the
menu opens SelfX, checks the status or sends the logs.

![Menu of the status icon next to the clock](docs/images/selfx-tray-icon-en.png)

| Help and support contacts | Settings |
|---|---|
| ![Help dialog with sample support contacts](docs/images/selfx-help-en.png) | ![Settings dialog with language, appearance, color and status icon](docs/images/selfx-settings-en.png) |

## Features of SelfX Service

### For the user

- **Troubleshooting page**
  - One card per action with a short description in plain language.
  - Search field, category buttons (Device, Intune, Office, OneDrive, Outlook,
    Teams, Browser) and a switch between the *simplified* view (a few general
    actions) and the *detailed* view (one action per symptom, for example
    *Teams is stuck on "Loading Microsoft Teams"*).
  - An info button explains what the action does. Every action asks for
    confirmation and tells the user what will happen (for example "Teams will
    close").
  - While an action runs, its button shows a rotating icon and *Running…*. The
    result appears in the message bar. A shield marks actions that run with
    administrator rights through the service.
- **Included actions**
  - Teams: clear the cache and restart.
  - Word and Excel: close the application and start it again.
  - OneDrive: start, restart or reset the client; check the disk for locked
    files (chkdsk).
  - Outlook: restore the *Teams meeting* button.
  - Microsoft Store: reset the Store.
  - Network: clear the DNS cache; restart the network adapters.
  - Device: empty the recycle bin and the temporary files when the device is
    slow.
  - Browsers: clear the cache of Chrome and Firefox.
  - Intune: restart the Intune service and force a synchronization.
  - Support: send the device logs to the support.
  - Administrators can add their own actions in an XML file.
- **Device status page**
  - One card per check with the state OK (green), Pending (yellow warning),
    Error (red) or Unknown (gray), problems first. A counter on the navigation
    shows the number of open points.
  - **Fix** repairs a problem after confirmation:
    - update the Defender signatures;
    - install pending Windows updates and Microsoft Store app updates;
    - try again to install company apps that failed;
    - restart the device, with its own warning.
  - **Fix all problems** runs all repairs at once, except the restart. The arrow
    button checks a single status again.
- **System information page**
  - Device, Windows, user and Intune/Entra ID management, and network details
    (LAN, Wi-Fi, VPN, internet, IP, DNS, MAC).
  - Optional connection check: four rows (local network, internet, Microsoft
    services, company network) and one sentence that says what is probably wrong,
    for example "check the VPN". The administrator sets the targets.
  - Double-click a line to copy it. Copy all, or export as TXT, HTML, CSV or JSON.
  - Shown immediately from the last collection and refreshed in the background.
- **Send logs to support**
  - The service collects all logs needed to analyze a device problem (event
    logs, Intune / Autopilot / ESP, apps, updates, SelfX logs) as SYSTEM.
  - SelfX then opens a new e-mail to the support with the report attached
    (`.zip`). The user describes the problem and sends it; nothing is sent
    automatically.
- **Help dialog (?)**
  - Support hours, phone number, e-mail, Teams chat and website / ticket
    system, each with a button to start it.
- **Settings (bottom of the navigation)**
  - Language: 24 languages; German is the default, *Automatic* uses the
    Windows display language (German if it is not available). Texts that are
    missing in a language are shown in English.
  - Appearance: *Automatic*, *Dark* or *Light*.
  - Status icon on or off; Windows notifications about problems on or off.
  - All choices are stored per user.
- **Status icon next to the clock**
  - Wrench with a ring: green closed, yellow open at the top, red with a free dot, gray dashed.
  - Tooltip with the number of problems and warnings.
  - One Windows notification when a new problem is found, for example low disk
    space.
  - Menu: open SelfX, show the device status, check now, send logs, switch
    notifications, hide the icon.
- **Modern, adaptive window**
  - Resizable, with a compact navigation in narrow windows.
  - Remembers size and position.
  - Right-to-left layout for Arabic, Persian and Urdu.
  - Own taskbar icon.
  - Only one window per user: a second start brings the open window to the front.

### For IT administrators

- **Local Windows service, fully offline.**
  - `SelfXService` runs as SYSTEM.
  - It only runs the scripts listed as system actions in the catalogue
    (whitelist); the user cannot pass a path or code to the service.
  - No central server, no cloud credentials on the client.
- **Background health checks**
  - Default every 15 minutes (5–1440).
  - Paused on battery and postponed while the processor is busy; the first
    check is delayed after start-up.
  - The result is cached, so SelfX and the status icon show it immediately.
- **Checks**
  - Intune Management Extension service.
  - Microsoft Defender (protection on, signatures up to date).
  - Local compliance criteria (BitLocker, Secure Boot, TPM, firewall, Defender,
    OS version).
  - Company apps from the local IME cache.
  - Disk capacity (default: error at 90% used or below 20 GB free).
  - BitLocker on all fixed volumes.
  - Pending restart.
  - Windows updates to install (local cache, no online scan).
  - Additional services with their expected state.
  - Your own read-only check scripts.
- **Configurable repairs:** map any check to a repair script and choose whether
  the **Fix** button is shown always or only when the check is not OK.
- **Free up space:** on a full system drive, one button empties the user's
  recycle bin and temporary files (and the Teams cache while Teams is closed),
  then cleans the component store, the Delivery Optimization cache and old files
  in `Windows\Temp` and of the Intune Management Extension as SYSTEM. SelfX lists
  what is deleted before it starts and shows the free space before and after.
- **Logging**
  - All scripts log to `%ProgramData%\SelfX\Logs`; each user's logs go to their
    own, protected folder.
  - Housekeeping deletes logs older than 90 days (configurable).
- **Branding**
  - Company logo, icon, accent color, title bar, button and info colors.
  - Tool name, shortcuts and support contacts.
  - The delivered configuration contains placeholders (`Branding\company_logo.png`,
    `example.com`); replace them before packaging.
- **Settings for each feature**
  - Administrators can show or hide pages, buttons, the language and appearance
    settings, the status icon and its notifications.
  - All texts are in language files (`Languages\<culture>.xml`), so they can be
    changed or translated.
- **Intune deployment**
  - One Win32 app package, built with `tools\New-SelfXIntuneWin.ps1`.
  - Install, uninstall and detection scripts. Raise `Version.txt` and
    `$ExpectedVersion` of `Detection.ps1` for every release, otherwise Intune
    does not roll out the update.
  - The service and the starter are .NET 10 programs (self-contained, LTS) that
    are built once on a build machine (`tools\Build-SelfXBinaries.ps1`, with
    ready AppLocker hash rules). `Install.ps1` checks them by SHA256 before it
    changes anything on the device; nothing is compiled on the device.
  - An update or uninstall closes the running SelfX windows and status icons;
    after the installation the status icon starts right away for all signed-in
    users.
- **Tested:** nine test suites (user interface, health checks, device logs,
  action scripts, language files, catalogue, uninstall, service pipe,
  installer programs). They mock every command that changes the device; the pipe
  test starts only the pipe listener of the service under a test name. GitHub
  Actions runs all of them, and a security-focused script analysis, for every
  pull request.

The details are described in [Configuration](docs/Configuration.md) and
[Installation](docs/Installation.md); the [User manual](docs/User-Manual.md)
explains SelfX for the users.

## Security hardening in this fork

SelfX Service can start scripts with SYSTEM rights for every signed-in user, so
it is treated as a security-critical program. The service was reviewed in
November 2026 and hardened in versions 2.6.10 and 2.6.11; the details are in the
[Changelog](CHANGELOG.en.md) and in the
[security model](SelfX%20Service/README.en.md#security-model) of the package.

- **Only approved actions.** The service runs only scripts that are listed with
  `Context=System` in the installed catalogue. Users can never pass a path,
  code or arguments. `Test-Catalog.ps1` checks the catalogue for every release.
- **Protected pipe.** The service limits connections (8 per user, 64 in total),
  gives every request one 5-second deadline, pauses between requests of the
  same user and cleans the text it logs. The SelfX window checks that the pipe
  is served by the real service.
- **Several users on one device.** The device logs report contains only the
  data of the requesting user, unless an elevated administrator asks for it.
  Actions that would disturb others (restart, Windows updates, disk check,
  restart of the network adapters) are not available to a normal user while
  another user is signed in (`OtherSessions`). On a terminal server (Windows Server; SelfX
  takes this from Windows) actions that affect the whole device are hidden, and the
  service refuses them.
- **Careful file handling.** SYSTEM does not read logs from folders that users
  can change, and the uninstallation does not follow junctions.
- **Controlled build and deployment.** The .NET 10 programs are built once
  (reproducible, NuGet packages only from nuget.org with required repository signature), checked by hash during
  installation and allowed with AppLocker hash rules. No compiler runs on the
  device.
- **Automatic checks.** Every pull request compiles the service and runs the
  tests and a script analysis.

Report vulnerabilities privately as described in [security policy](SECURITY.en.md).

## Documentation

- [Package wizard](docs/Guided-Setup.md): guided configuration up to the Intune package
- [Installation](docs/Installation.md), including the release checklist of SelfX Service
- [Configuration](docs/Configuration.md)
- [Monitoring](docs/Monitoring.md): device status in Intune Remediations and Log Analytics
- [Architecture](docs/Architecture.md): file classes, file lists, trust modes and their limits
- [User manual](docs/User-Manual.md)
- [Package notes of SelfX Service](SelfX%20Service/README.en.md)
- [Changelog](CHANGELOG.en.md)
- [Security policy](SECURITY.en.md)

## Repository layout

| Directory | Contents |
|---|---|
| `SelfX Service` | The package: installer, local Windows service (C# source), action catalogue with User and System actions, WPF application, scripts and tests |
| `tools` | `New-SelfXIntuneWin.ps1`, which builds the Intune package with Microsoft's signed Win32 Content Prep Tool (see [Building the Intune packages](docs/Installation.md#step-2-create-the-package)), and `Build-SelfXBinaries.ps1`, which builds the .NET 10 programs of SelfX Service (see [Building the programs](docs/Installation.md#step-2-create-the-package)) |
| `NuGet.config` | The package source of the build: only nuget.org, repository signature required, owner Microsoft (see [NuGet.config](NuGet.config)) |
| `docs` | Installation, configuration, architecture and user manual (English); `docs/de` contains the German versions, `docs/images` the screenshots |
| `.github` | GitHub Actions workflow (compile, tests, script analysis), `CODEOWNERS`, Dependabot configuration |
| `build` | Not committed. Output of `New-SelfXIntuneWin.ps1`: `SelfX-Service-<version>.intunewin`; and of `Build-SelfXBinaries.ps1`: `SelfX.AppLocker.xml` |

Review each action script and its execution context before deploying it. Actions
are started as hidden PowerShell processes and may change device state or
terminate applications.

## Upstream and credits

SelfX was created by **Damien Van Robaeys** ([Syst & Deploy](https://www.systanddeploy.com))
as a tool that helps users solve common IT issues on their own. **Wolfgang Baeck**
([wbaeck/SelfX](https://github.com/wbaeck/SelfX)) built SelfX Service on it: the
local Windows service, the merged action catalogue, the health checks, the status
icon, the languages and the Intune packaging. This repository is a fork of his
project. The original project is here:

- Original repository: [damienvanrobaeys/SelfX](https://github.com/damienvanrobaeys/SelfX)
- Introduction of the tool: [blog post on Syst & Deploy (August 2022)](https://www.systanddeploy.com/2022/08/selfx-tool-allowing-users-to-solve.html)

Many thanks to Damien for the idea, the original WPF interface, the XML action
catalogue and the troubleshooting scripts. Many thanks to Wolfgang Baeck: this
fork would not exist without his SelfX Service, his clear structure, his
documentation and his tests, which made the security work possible. The
security hardening, the additional tests, the built .NET 10 programs and the CI were
added in this fork (see the [Changelog](CHANGELOG.en.md)). The license of the
original project is kept in [license](LICENSE.md); authors and sources are in [notice of authors and sources](NOTICE.en.md).

The System information tab is based on the idea and data points of the
[System Information Tool](https://github.com/JayRHa/windows-system-information)
by Jannik Reinhard (MIT License, Copyright (c) 2026 Jannik Reinhard). SelfX
reimplements the collection in `SelfX Service\Sources\SystemInfo.ps1`.

The Intune package is built with Microsoft's
[Win32 Content Prep Tool](https://github.com/microsoft/Microsoft-Win32-Content-Prep-Tool).
The executable is not included in this repository; the build script verifies
its Microsoft Authenticode signature before use.
