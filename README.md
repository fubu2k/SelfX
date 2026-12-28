# SelfX Service

**English** | [Deutsch](README.de.md)

[![CI](https://github.com/fubu2k/SelfX/actions/workflows/service-ci.yml/badge.svg)](https://github.com/fubu2k/SelfX/actions/workflows/service-ci.yml) [![Release](https://img.shields.io/github/v/release/fubu2k/SelfX)](https://github.com/fubu2k/SelfX/releases) [![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE.md)

SelfX Service helps people fix common problems on their Windows PC themselves: Teams, Office, OneDrive,
Outlook, Windows Update, the network and more. They open one window, pick what is wrong and confirm. SelfX
does the rest and says in plain words what happened.

SelfX runs on-premises on each Windows 11 device, with Intune integration for deployment and management.
It needs no cloud backend of its own.

![Troubleshooting page with the status banner and common problems, light appearance, pink accent](docs/images/selfx-home-light-pink-en.png)

## Who it is for

- **People at work** who want their PC to work again, without IT knowledge and without waiting for the support.
- **IT teams** who want fewer simple tickets and better tickets when a problem remains. SelfX ships as one Intune
  package that you configure with a guided wizard.

## How it looks

SelfX has a light and a dark look. You switch between them in the settings, and there you also pick the accent
color, pink or blue. The picture at the top shows the light look with pink. Here is the dark look with blue:

![Troubleshooting page in the dark look with a blue accent](docs/images/selfx-home-dark-blue-en.png)

| Confirm first | It worked | It did not work |
|---|---|---|
| ![Confirmation of an action with what happens, what stays unchanged, what can be lost and how long it takes](docs/images/selfx-confirm-inline-en.png) | ![Result of a solution: That worked, with the steps confirmed, running and result](docs/images/selfx-result-success-en.png) | ![Result of a solution: That did not work, with the error code and the buttons Create ticket and Try again](docs/images/selfx-result-failed-en.png) |

The window is what users see. The package wizard is for IT teams: it builds the Intune package, and each of its
pages explains the fields it asks for.

| Device status | Package wizard with explanations |
|---|---|
| ![Device status page with problems and warnings, dark appearance, pink accent](docs/images/selfx-device-status-en.png) | ![Package wizard, page Support with the explanation of a field opened](docs/images/selfx-wizard-support-help-en.png) |

More pictures are in the [user manual](docs/User-Manual.md) and in the [package wizard guide](docs/Guided-Setup.md).

## What SelfX does

**For users**

- **Guided help:** more than 40 solutions for over 70 common problems, in plain language, with search. Before anything runs, SelfX says what happens, what
  stays and what can be lost. Nothing runs without *Yes*.
- **Device status:** background checks (updates, disk space, Defender, BitLocker, company apps and more) with a
  **Fix** button where a repair exists.
- **System information:** what the support asks for, in one place, ready to copy or export.
- **Help when it did not work:** send the device logs, open a ticket by e-mail, ask Copilot Chat or, if the company
  set one up, open its support agent in Microsoft 365 Copilot. The user sees every e-mail and sends it; SelfX sends
  nothing by itself.
- **Status icon** next to the clock, 24 languages, light and dark appearance, keyboard and screen reader support.

**For IT**

- **One package for Intune**, built with the package wizard. Every field has an explanation, so you need no extra
  documentation to fill it in.
- **Local service** for repairs that need administrator rights. Users never need an administrator account.
- **Your branding:** name, logo, colors, support contacts, company wiki.
- **Group policy or Intune:** change settings or block actions with the administrative template `SelfX.admx`,
  without a new package.
- **Tickets to the right team:** route by OU or Autopilot group tag, optionally with an Intune device category.
- **Device status in Intune:** Remediations script, inventory file for Log Analytics and the Windows event log *SelfX*.
- **Your own actions and checks** in XML files.
- **Remote Help or Quick Assist** from the help dialog.

## Accessibility

SelfX Service is built to work with the keyboard and a screen reader. The goal is WCAG 2.1 and 2.2, level AA.
Here is what is tested on a device so far. Anything else is listed as not yet tested.

- **Contrast mode:** the window follows the Windows contrast setting and changes while it is open. The package
  wizard follows it when it starts.
- **Text size:** Windows text size works up to 200 %. The layout was checked at 200 %. A live change was checked up to 150 %.
- **Scaling:** SelfX follows the scaling of each monitor (PerMonitorV2). A live change was checked at 150 %.
- **Keyboard:** Tab moves through the package wizard in order. In the search, Ctrl+F sets the focus and Esc clears it.
  In a confirmation, Enter does nothing and Esc cancels. Focus goes back to the button you came from. F1 opens the help in the package wizard.
- **Screen reader:** lists, the device status, the help dialog and the status icon have names. Checked with Narrator.
- **Status is not only colour:** the status icon shows its state with colour and shape.
- **Transparency off:** the Windows transparency setting is respected.
- **Animation effects off:** while this Windows setting is off, the status shows a still symbol instead of a turning one.

**Not yet tested on a device:** moving the window between monitors with different scaling, and Narrator with the
expandable sections of the package wizard.

## Quick start

1. **Download and check.** Open the [latest release](https://github.com/fubu2k/SelfX/releases/latest) and download
   all files into one folder. Run this in PowerShell in that folder. Every line must start with `OK`:

   ```powershell
   Get-Content -LiteralPath .\SHA256SUMS.txt | ForEach-Object {
       if ($_ -match '^([0-9a-f]{64})  (\S+)$') {
           $hash = (Get-FileHash -LiteralPath $Matches[2] -Algorithm SHA256).Hash.ToLowerInvariant()
           '{0}  {1}' -f $(if ($hash -eq $Matches[1]) { 'OK    ' } else { 'FAILED' }), $Matches[2]
       }
   }
   ```

   If a line says `FAILED`, do not use the file.

2. **Build your package.** Unzip `SelfX-Service-<version>-payload.zip` and double-click
   `tools\Start-SelfXPackageWizard.cmd`. The wizard asks for logo, support contact and ticket address and writes
   your `.intunewin`, the detection script and a short Intune guide. It needs Microsoft's Win32 Content Prep Tool
   (`IntuneWinAppUtil.exe`). For a first test you can also use `SelfX-Service-<version>.intunewin` from the
   release; it contains the sample company *Contoso*.

3. **Deploy with Intune.** Deploy the .NET 10 runtime (x64, 10.0.16 or a newer 10.0 patch;
   [Installation, 3.3](docs/Installation.md#33-net-10-runtime-as-its-own-win32-app)) and PowerShell 7 (current version, MSI from Microsoft; minimum
   version in [Installation, 3.2](docs/Installation.md#32-powershell-7-as-its-own-win32-app)) as their own Win32 apps, then upload the SelfX package with its
   detection script. Devices need Windows 11 25H2 (build 26200) or newer.

Step by step: [Installation](docs/Installation.md) and [Package wizard](docs/Guided-Setup.md).

## Security

SelfX Service can start scripts with SYSTEM rights, so it is built with care:

- **Only approved actions.** The service runs only scripts that are listed as system actions in the installed
  catalogue. Users can never pass a path, code or arguments.
- **Protected connection.** The window talks to the service through a local pipe with limits per user and a
  short deadline per request. The window checks that it talks to the real service.
- **Several users on one device.** A user sees only their own data in the device report. Actions that would
  disturb another signed-in person are blocked for normal users.
- **Checked programs.** The service and the starter are built once and checked by hash during installation;
  nothing is compiled on the device. AppLocker hash rules and App Control for Business (WDAC) are supported.
- **Tested.** Every pull request builds the programs and runs the tests and a security-focused script analysis.
- **Findings fixed.** Versions 3.1.2 and 3.1.4 to 3.1.6 fix security findings that were found and fixed with Claude Security.
  The [changelog](CHANGELOG.en.md) describes the changes.

Details: [security model](SelfX%20Service/README.en.md#security-model) and [architecture](docs/Architecture.md).
Report vulnerabilities privately as described in the [security policy](SECURITY.en.md).

## Terminal servers (preview)

SelfX also runs on terminal servers with Windows Server 2022 and 2025. There it offers only actions that affect
the user's own session, and it is installed without Intune. Instead of the device logs a user sends the logs of the
own session: a package with the own SelfX logs and the information of the session, filtered, without anything of other
users. This mode is a preview until it has been tested on a server; see
[Installation](docs/Installation.md#windows-server-terminal-server).

## Documentation

| I want to … | Read |
|---|---|
| install SelfX with Intune | [Installation](docs/Installation.md) |
| build my package with the wizard | [Package wizard](docs/Guided-Setup.md) |
| change settings, actions, branding or ticket routing | [Configuration](docs/Configuration.md) |
| set settings with group policy or Intune, without a new package | [Policies](docs/Policies.md) |
| show the device status in Intune or Log Analytics | [Monitoring](docs/Monitoring.md) |
| sign the package with our certificate | [Code signing certificate](docs/Certificate-Guide.md) |
| understand files, trust and the service | [Architecture](docs/Architecture.md) |
| explain SelfX to users | [User manual](docs/User-Manual.md) |
| see what changed | [Changelog](CHANGELOG.en.md) |
| contribute | [Contributing](CONTRIBUTING.en.md) |
| report a vulnerability | [Security policy](SECURITY.en.md) |

The repository contains the package (`SelfX Service`), the build and packaging tools (`tools`) and the
documentation (`docs`, German in `docs/de`).

## Upstream and credits

SelfX was created by **Damien Van Robaeys** ([Syst & Deploy](https://www.systanddeploy.com)) as a tool that helps
users solve common IT issues on their own. **Wolfgang Baeck** ([wbaeck/SelfX](https://github.com/wbaeck/SelfX))
built SelfX Service on it: the local Windows service, the merged action catalogue, the health checks, the status
icon, the languages and the Intune packaging. SelfX Service in this repository builds on his work.

- Original repository: [damienvanrobaeys/SelfX](https://github.com/damienvanrobaeys/SelfX)
- Introduction of the tool: [blog post on Syst & Deploy (August 2022)](https://www.systanddeploy.com/2022/08/selfx-tool-allowing-users-to-solve.html)

Many thanks to Damien for the idea, the original WPF interface, the XML action catalogue and the troubleshooting
scripts. Many thanks to Wolfgang Baeck for SelfX Service, its clear structure, its documentation and its tests.
The license of the original project is kept in [license](LICENSE.md); authors and sources are in
[notice of authors and sources](NOTICE.en.md).

The System information page is based on the idea and data points of the
[System Information Tool](https://github.com/JayRHa/windows-system-information) by Jannik Reinhard (MIT License,
Copyright (c) 2026 Jannik Reinhard). SelfX reimplements the collection in `SelfX Service\Sources\SystemInfo.ps1`.

The Intune package is built with Microsoft's
[Win32 Content Prep Tool](https://github.com/microsoft/Microsoft-Win32-Content-Prep-Tool). The executable is not
included in this repository; the build script verifies its Microsoft Authenticode signature before use.

## License

MIT, see [LICENSE.md](LICENSE.md). This covers the code of this repository.

The programs `SelfXService.exe` and `SelfX.exe` contain the native starter of .NET from Microsoft. Microsoft counts it
as a part of the .NET runtime and licenses it inside a program for Windows under the Microsoft .NET Library License:
[THIRD-PARTY-NOTICES.txt](THIRD-PARTY-NOTICES.txt) holds the text. These parts stay under Microsoft's terms. The
package installs the text into `App\Licenses`. All third-party parts and their licenses are listed in the
[notice of authors and sources](NOTICE.en.md). The .NET 10 runtime itself is not part of SelfX: it is installed separately, and
Microsoft's terms apply to it.

Whoever downloads, installs, uses or passes on SelfX Service accepts the MIT License and, for the parts named
there, the Microsoft .NET Library License and the other licenses in `THIRD-PARTY-NOTICES.txt`. Read them first.
