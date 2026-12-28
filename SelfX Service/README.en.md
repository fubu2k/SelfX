# SelfX Service

**English** | [Deutsch](README.md)

This folder is the package of SelfX Service. It is installed machine-wide and runs on-premises: catalogue,
scripts and service are on the device, with no downloads, no remote configuration and no central server. Some
actions still need the network to have an effect, for example the Intune synchronization. What SelfX does for
users and administrators is described in the [README](../README.md) of the repository and in the
[documentation](../docs/Configuration.md).

## Package layout

| Path | Contents |
|---|---|
| `Install.ps1` | Machine-wide installer. Run it as administrator. |
| `Uninstall.ps1` | Closes open SelfX windows and status icons, then removes the service, files, shortcuts and Apps & Features entry. |
| `Detection.ps1` | Detection script for Intune or Configuration Manager. `$ExpectedVersion` must match `Version.txt`; the packaging stops otherwise. |
| `Version.txt` | The version of the package, one line. |
| `Sources\` | Window (`Self_X.ps1`, plain WPF without additional assemblies), service client (`SelfXServiceClient.ps1`), branding and themes (`Branding.ps1`), languages (`Localization.ps1`, `Languages\`), catalogue, configuration and `Scripts_to_run`. |
| `Sources\Issues_List.xml` | The action catalogue. Each action has a `Context`: `User` runs in the session of the signed-in user, `System` runs through the service with SYSTEM rights (marked with a shield), `Link` only opens an address, `Settings` only opens a page of the Windows Settings app ([Configuration](../docs/Configuration.md#settings-pages)). |
| `Sources\SelfXLog.ps1` | Shared logging of all scripts to `%ProgramData%\SelfXService\Logs` and the user-side log housekeeping. |
| `Sources\Scripts_to_run\SelfX_Device_Restart.ps1`, `SelfX_Apps_RetryInstall.ps1` | Repairs of the Device status page: restart after confirmation, retry failed app installations. The row Updates only opens "Check for updates" in Settings as the signed-in user (`Settings="windowsupdate-action"` in `Health_Config.xml`, no script). |
| `Sources\Scripts_to_run\SelfX_Account_RepairSignIn.ps1` | Action *Teams, Outlook or OneDrive keep asking you to sign in* (user context): checks the sign-in token of Windows, asks for lock and unlock or registers the sign-in package again. See [Configuration](../docs/Configuration.md#sign-in-prompts). |
| `Sources\Scripts_to_run\SelfX_Keyboard_ResetLayout.ps1` | Action *The keyboard types wrong characters* (user context): sets the keyboard of the user back to the layout of the Windows display language. See [Configuration](../docs/Configuration.md#keyboard-layout). |
| `Sources\Scripts_to_run\SelfX_Printer_ClearQueue.ps1` | Action *The printer does not print or a print job is stuck*: stops the print service, deletes the waiting print jobs of the device and starts the service again. See [Configuration](../docs/Configuration.md#print-queue). |
| `Sources\SelfX_Tray.ps1` | Status icon in the notification area (started at sign-in through the HKLM Run entry `SelfXTray`, and right after the installation for signed-in users). |
| `Sources\Scripts_to_run\Collect-DeviceLogs.ps1`, `Sources\Scripts_to_run\SelfX_Device_CollectLogs.ps1`, `Sources\SupportReport.ps1` | Device logs: read-only collector, System wrapper and the e-mail helper of the window. |
| `Sources\HealthStatus.ps1`, `Sources\Health_Config.xml` | Service-side collector and administrator-controlled health settings. Optional scripts go in `Sources\HealthChecks`. |
| `Service\SelfXService\` | Source of the Windows service: one class in several files (`SelfXService.cs` and `SelfXService.<task>.cs`) plus `SafeTree.cs`, `SelfXTrust.cs` and `Program.cs`. Every `.cs` file of the folder is built into the service once as a .NET 10 program with `tools\Build-SelfXBinaries.ps1` (see [Installation](../docs/Installation.md#step-2-create-the-package)). |
| `Service\SelfXLauncher.cs` | Source of `SelfX.exe`, the starter without console window used by the shortcuts and the status icon autostart. Built like the service as a .NET 10 program. |
| `Service\SelfXSessionStarter.cs` | Source of `SelfXSessionStarter.dll` (netstandard2.0), used by `Install.ps1`: starts the status icon right after the installation in the sessions of the signed-in users, with their normal rights. |
| `Service\Projects\` | .NET 10 project files (service, starter, session starter) and the NuGet lock file. For the build machine only; the Intune package does not contain them. |
| `Bin\` (required, not in Git) | Built `SelfXService.exe`, `SelfX.exe`, `SelfXSessionStarter.dll` and the manifest `SelfX.Binaries.json` from `tools\Build-SelfXBinaries.ps1`. `Install.ps1` checks the files before anything else and installs them; without `Bin` the installation stops. |
| `Test-*.ps1` | Tests of the package. They mock every command that changes the device; see the table below. |

The most important tests:

| Test | What it checks |
|---|---|
| `Test-Catalog.ps1` | Static security check of the action catalogue, `Health_Config.xml` and the scripts that run as SYSTEM (plain file names, one context per script, no mandatory parameters, header context, remediation timeouts). Nothing is executed. |
| `Test-ServicePipe.ps1` | Compiles the service in memory and starts only its pipe listener under a test pipe name: read deadline, slow senders, oversized requests and the per-user connection limit. Nothing is installed, no action runs. |
| `Test-SafeDelete.ps1` | The delete helper in `SelfXService.exe` (`/removetree:`, `/cleandata:`) in a temporary folder: junctions are removed and never followed, read-only files, long paths, owner check, wrong arguments. Needs `Bin\SelfXService.exe` (skipped otherwise). |
| `Test-Uninstall.ps1` | The delete function of `Uninstall.ps1` in a temporary folder: junctions are removed and never followed. |
| `Test-InstallBinaries.ps1` | The check of the prebuilt programs in `Install.ps1` against a fake package (missing `Bin`, missing or changed files, changed sources, broken or old manifest). |
| `Test-InstallConfigOnly.ps1` | `Install.ps1 -ConfigOnly` with a fake installation: exchange of `Config`, rollback, interrupted run, `MinCodeVersion`, links, changed list, wrong trust mode, folder in use. |
| `Test-Detection.ps1` | The file list digests of the detection: `Detection.ps1` and `tools\SelfXPackage.Common.ps1` compute the same value; a changed, missing or damaged list is reported. |
| `Test-UserView.ps1`, `Test-CollectorOutput.ps1` | The user view of `Collect-DeviceLogs.ps1` (data of other users is removed) and the safe creation of the report file. |
| `Test-DeviceLogs.ps1`, `Test-HealthStatus.ps1`, `Test-UI.ps1`, `Test-Scripts.ps1` | Device logs, health checks, user interface and every action and repair script in a sandbox with mocked commands. |
| `Test-ReportMail.ps1` | Ticket file and device logs copy without classic Outlook: folder of the user in Downloads (links, network paths, OneDrive, owner, fallback, cleanup after 14 days), Explorer with the file selected, mailto shortened by whole lines with a note, texts of the 24 language files. |
| `Test-LanguageFiles.ps1`, `Test-TextOverrides.ps1` | The language files against `en.xml` and the catalogue, and the text overrides `Texts\<culture>.xml`. |
| `Test-OfficeHelper.ps1`, `Test-SupportLinks.ps1` | The Office helper (program paths, own session only) and the links of the help dialog (https only, mailto with one address, support agent). |

## How it works

```text
User ──► Self_X.ps1 (user session)
            │  User action ──► pwsh.exe -File Scripts_to_run\<script>.ps1   (user rights)
            │  System action
            ▼
         named pipe \\.\pipe\SelfX.Service  (local only)
            ▼
         SelfXService (LocalSystem) ──► checks catalogue ──► pwsh.exe -File <script>.ps1 (SYSTEM)
```

The service accepts `PING` for availability, `HEALTH [<Id> [<base64 name>]]` for the fixed local status
collector (optionally one validated check), `STATUS` for the cached result of the background checks
(answers immediately, runs nothing), `RUN <script>.ps1` for repairs and `APPRETRY <app id>` for the retry of
one Intune app (only a GUID; the service accepts it only when its own reading of the local IME cache lists
the app as not installed, and passes it to the fixed `SelfX_Apps_RetryInstall.ps1` in `SELFX_APP_ID`).
A repair is accepted only when:

- the script name is a plain file name with no path,
- the installed `Issues_List.xml` (`%ProgramFiles%\SelfXService\Config`) contains an action with that
  script and `<Context>System</Context>`,
- the file exists in `%ProgramFiles%\SelfXService\App\Scripts_to_run` (script of the project) or in
  `%ProgramFiles%\SelfXService\Config\Scripts_to_run` with an entry and its current SHA256 in
  `Config\SelfX.Config.json` (own script of the company).

Users cannot send parameters, script content or paths. Only one System action runs at a time, and other requests
get a *busy* answer. Each action is stopped after its `TimeoutSeconds`: the default is 900 and the maximum is 7200.
The service passes the SID of the requesting user (from the pipe client token) to the script in
`SELFX_CALLER_SID`, so a script can hand results only to that user, for example the device logs report. The service
also passes the run ID of the start in `SELFX_RUN_ID`; `Write-SelfXLog` writes it into the script log. Other `SELFX_*`
variables of the service environment do not reach the script.

## Security model

- `%ProgramFiles%\SelfXService` (with the code folder `App` and the configuration folder `Config`) is writable only by
  SYSTEM and administrators; users get read and execute rights. The scripts that run as SYSTEM therefore cannot be
  changed by users.
- The pipe denies network access, so only local, authenticated users can connect.
- Before a request is sent, the client checks that the process behind the pipe is the running `SelfXService`
  (process ID of the pipe server compared with the process ID from the service control manager). If the service is
  stopped, a user process that created the pipe name is refused. If the check itself cannot run (for example
  `SelfXNative.dll` is not loaded), no request is sent, also no status request, and SelfX shows the service as not
  available. In the troubleshooting console mode of the service the check refuses the pipe.
- The service writes two logs in `%ProgramData%\SelfXService\Logs`: `SelfXService.log` is the audit trail (lines of the
  service, the start and end line of every action as SYSTEM with the SID of the requesting user and a short part of the
  output); `SelfXService.Requests.log` holds the refusals and errors of requests, the status checks and the whole script
  output. Every script also writes its own log. Only SYSTEM and administrators can read the logs; users can read only
  their own folder under `Logs\Users`.
- Users can write in their own folder under `Logs\Users`, so SYSTEM never reads it: the device logs report contains
  only the machine logs from `%ProgramData%\SelfXService\Logs`. The SelfX window adds the own user logs to its copy of the
  report with the rights of the user.
- Multi-user devices: the device logs report contains only the own data of the requesting user. Only an elevated
  administrator (token read by the service, `SELFX_CALLER_ADMIN=1`) gets the complete report. See
  [Configuration](../docs/Configuration.md#device-logs-for-support).
- Blocked actions on multi-user devices: for actions with `OtherSessions=Block` (restart, disk check,
  restart of the network adapters and of the Intune service, time synchronization, print queue) a normal user gets a notice instead of the
  action while another user is signed in (active or disconnected session, for example after fast user switching).
  Elevated administrators are not restricted. If the sessions cannot be read, the action is blocked.
- Pipe limits: a connection must send its whole request within one deadline of 5 seconds (sending slowly does not
  extend it) and must read the answer, otherwise the service closes it. The pipe uses overlapped I/O, so the
  deadline ends a hanging read or write reliably. At most 64 connections are open at once, 8 per user; the per-user
  limit is applied when the connection is accepted, before anything is read. After a check the same user must wait
  3 seconds for the next one, and after an action 15 seconds before the same action can be started again; the
  service then answers *busy*. The user is the owner of the client process as reported by Windows; connections
  whose owner cannot be read share one limit of 8. `Test-ServicePipe.ps1` checks these limits with the real service
  code.
- Programs: `SelfXService.exe` and `SelfX.exe` are .NET 10 programs that are built once on a build machine (folder
  `Bin`). They bring no .NET runtime: they use the .NET 10 runtime (x64, 10.0.16 or a newer 10.0 patch) of the device, which Microsoft Update or
  WSUS keeps current ([Installation](../docs/Installation.md#33-net-10-runtime-as-its-own-win32-app)). The installation checks the programs against the SHA256 manifest before it changes anything; they are allowed with
  AppLocker hash rules. Nothing is compiled on the device. See
  [Installation](../docs/Installation.md#step-2-create-the-package).
- Text from requests is cleaned before it is logged (control characters and line separators become `?`, long text
  is shortened). Every line that a request can cause (refusals, *busy*, request and connection errors, status
  checks, files of the check that another program holds, R40) goes to `SelfXService.Requests.log`, at most 20 lines per
  minute. One user can start at most 20 actions as SYSTEM per hour (then *busy*, R39), and each problem of the checks
  before a start reaches the audit log `SelfXService.log` at most once per reason code and hour; both limits are kept over
  a restart (`%ProgramData%\SelfXService\Cache\AuditLimits.json`). So the audit log grows by at most about 480 KB a day per
  user, plus at most about 170 KB a day of check problems for all users together: a user cannot forge log lines, and
  needs at least about three weeks of nonstop requests (about 12 days with output outside ASCII; about a week when the
  user also restarts the device without a pause) to push an older entry out of the audit log.
- Every System action can be started by any signed-in user. Add only scripts to the catalogue that are safe for
  everyone to run.
- The status cache of the background checks (`%ProgramData%\SelfXService\Cache`) can be read only by SYSTEM and
  administrators; users and the status icon get the validated result through the `STATUS` request of the pipe.
- Device logs reports are stored in `%ProgramData%\SelfXService\Reports\<user SID>`. Only SYSTEM, administrators and that
  user can read them; they are replaced at the next run and deleted after 7 days. The report contains device, user
  and tenant names; it is sent only when the user sends the e-mail. The window copies it with the rights of the user into
  *Downloads\SelfX Reports* of that user (checked: local, no link, not in OneDrive; own SelfX files there are deleted
  after 14 days).

## Quick start

```powershell
# elevated, 64-bit Windows PowerShell 5.1
Set-Location 'C:\Path\To\SelfX Service'
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1
```

Use the package folder from the payload archive of a release (it contains `Bin`). The installer starts in Windows
PowerShell 5.1 and goes on in PowerShell 7 when a checked PowerShell 7 is installed.

For Intune see [Installation](../docs/Installation.md#step-3-set-up-in-intune), then
[Configuration](../docs/Configuration.md#the-most-important-settings) and the
[User manual](../docs/User-Manual.md#open-selfx).
