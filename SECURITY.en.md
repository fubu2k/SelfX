# Security policy

**English** | [Deutsch](SECURITY.md)

SelfX Service runs a Windows service as LOCAL SYSTEM and accepts requests from every signed-in user through a
local named pipe. A weakness can therefore lead to privilege escalation on every managed device. Please report
it privately.

## Reporting a vulnerability

- Use **GitHub private vulnerability reporting** of this repository (*Security* tab, *Report a vulnerability*).
- Do **not** open a public issue or pull request for a vulnerability before a fix is available.
- Include the SelfX version (Apps & features or `Version.txt`), the Windows build, the execution context (user,
  administrator, SYSTEM, Intune deployment) and the steps to reproduce.
- Do not include tokens, passwords, device logs with personal data or internal host names.

You get an answer within 14 days. Fixes are made on a `security/...` branch and reach `main` through a pull
request. The release notes name the finding once a fixed version is available.

## Supported versions

Fixes are made for the latest release only. Install it before you report a weakness, if you can.

## Fixed findings

Versions 3.1.2 and 3.1.4 to 3.1.6 fix security findings that were found and fixed with Claude Security. The [changelog](CHANGELOG.en.md) describes
the changes.

## Scope

In scope, with priority:

- **SelfX Service**: the service (`Service\SelfXService`) and its named pipe protocol, the action catalogue (`Issues_List.xml`,
  `Health_Config.xml`), every script that runs with `Context : System`, `Install.ps1`, `Uninstall.ps1`,
  `Detection.ps1`, file and folder permissions under `%ProgramFiles%\SelfXService` and `%ProgramData%\SelfXService`.
- The build and packaging tools in `tools` (for example `Build-SelfXBinaries.ps1`, `New-SelfXIntuneWin.ps1` and
  the package wizard).

Out of scope: weaknesses that require administrator rights on the device beforehand, and third-party binaries
(report those to their vendor).
