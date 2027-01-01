# AGENTS.md - binding rules for work on SelfX (fubu2k/SelfX)

This file is the rule set for everyone who changes this repository: people, Claude and every other AI coding tool.
Read it completely before the first change. When a rule here and a file of the repository disagree, the repository is
right: fix this file in the same pull request.

- `CLAUDE.md` holds only the line `@AGENTS.md`, so Claude Code loads this file. Write rules only here. Comments in the code
  that name a section of `CLAUDE.md` mean the section with the same number in this file.
- This file is larger than 32 KiB. Some tools load only the first 32 KiB (the default of Codex, setting
  `project_doc_max_bytes`): then open the file and read the rest, above all sections 3.6, 3.7 and 5.
- People start with `CONTRIBUTING.en.md` (German: `CONTRIBUTING.md`); this file has the details.

Complete check against `main` at commit `d2192be` (2026-11-27, `Version.txt` = 3.1.0). Sections 3.6 and 3.7 were checked
against commit `08baced` (3.2.1).

### The most important rules in short

1. A normal user never gets more influence on what SYSTEM does. No request, file, variable or registry value of a user names a
   path, an argument or code (3.1).
2. SYSTEM and administrators never trust a file, folder or link that a user could have created, and never wait without a time
   limit for a file that a user can open (3.3, 3.6).
3. Everything that grows or repeats has a fixed upper limit: memory, lists, caches, files, logs, queues, retries, searches (3.7).
4. A check that cannot be made counts as failed (fail closed).
5. A window with administrator rights starts nothing that the normal rights of the same account could have changed (3.6).
6. No secrets, no personal data, no real company data. Accounts and groups only by SID.
7. Every new limit and every new check has a test, also for the case that it refuses (5).

## 0. Before any work

1. `git fetch origin` and compare the local branch with `origin/main`. A local `main` can be far behind.
2. Branch from the current `main` of this fork: `feature/...`, `fix/...`, `security/...`, `docs/...`.
   Never commit to `main`. Pull requests go from the branch to `main` of **fubu2k/SelfX**. The upstream
   (wbaeck/SelfX) is history only: nothing is merged from it and no pull request goes there.
3. Name the execution context of every piece of code you touch: signed-in user, administrator, SYSTEM
   (service), Intune installation (SYSTEM, started in Windows PowerShell 5.1, goes on in PowerShell 7 when it is there),
   build machine or CI.
4. Security comes first. A change that widens what a normal user can make SYSTEM do is not acceptable,
   whatever the feature gain.

## 1. Tools, plugins and skills

The names in this section are those of a Claude session. With another tool, or without one, use what does the same (a terminal on
Windows, the documentation at learn.microsoft.com, a security review of the diff): the duty counts, not the name of the tool.

Inventory of the session of 2026-11-27. Tools differ between sessions: check what is present before you rely
on a row, and say so when a needed tool is missing instead of working around it.

| Tool / plugin / skill | Kind | Use in this repository |
|---|---|---|
| `Windows-MCP` (`PowerShell`, `FileSystem`, `Registry`, `Process`, `Snapshot`/`Screenshot`) | local MCP server on the Windows development PC | The terminal of this project: git, all `Test-*.ps1`, PSScriptAnalyzer, `dotnet` build, package build. PowerShell 7, Windows PowerShell 5.1, .NET SDK 10 and git are installed there. |
| `Microsoft Learn` (`microsoft_docs_search`, `microsoft_docs_fetch`, `microsoft_code_sample_search`) | connector | Official documentation: .NET 10, named pipes, `WinVerifyTrust`, Authenticode, AppLocker, App Control (WDAC), Defender ASR, Intune Win32 apps, Autopilot / ESP. |
| `microsoft-docs:microsoft-docs`, `microsoft-docs:microsoft-code-reference` | skills | The first for concepts, limits and configuration; the second before writing or reviewing C# / .NET / Win32 API calls (signatures, deprecated patterns). |
| `claude-security:claude-security`, `:threat-model`, `:attack-surface-analysis`, `:ci-review` | skills (plugin Claude Security) | Scan of a branch or diff, threat model, audit of what a normal user can reach through the pipe. Only when the maintainer asks for it: a tool never starts a scan on its own, and no pull request waits for one. |
| `git` (development PC) | CLI through `Windows-MCP` | Branches, commits, diff, log. `gh` is not installed on the development PC. |
| `gh` (cloud workspace) + `add_repo` | CLI | Pull requests, issues, CI logs through the REST API (`gh api repos/fubu2k/SelfX/...`); `gh pr create` and other GraphQL commands are blocked there. Works only after the repository was attached to the session with `add_repo` (access `push` for write operations). |
| `github-cli-health-check` | skill (plugin) | Only to find out why `gh` does not work. |
| Project documents (`Projects` tool, `claude/selfx-*.md`) | project knowledge | Architecture plan, security reviews, device test checklists, decisions. Read the matching document before a step of the plan. |
| `Explore`, `Plan`, `general-purpose` | subagents | Only when the user asks for a subagent. |
| Computer use, built-in browser, Claude in Chrome | desktop / browser control | Only on request: look at the SelfX window on the test device, Intune admin center. Never to enter credentials. |
| Artifact types (Docs, Design, Whiteboard), `project-artifact` | artifacts | Mockups of the window and the package wizard, plans, status pages. Not a replacement for files in the repository. |
| `WebSearch`, `WebFetch` | web | Only for what Microsoft Learn does not cover (release notes of GitHub Actions, CycloneDX, NuGet advisories). |

Not present in the inventoried session: a GitHub MCP server, a Sequential Thinking MCP server, a separate
Filesystem MCP server. Present but **never** to be used for this repository: `home-assistant`,
`opus-gateway-test`, `unifi-network`, `claude-for-msft-365-install`.

### Binding triggers

| When | Use | Rule |
|---|---|---|
| Any change to `Issues_List.xml`, `Health_Config.xml` or a script in `Scripts_to_run` / `HealthChecks` | `Windows-MCP` PowerShell | Run `Test-Catalog.ps1`, `Test-Scripts.ps1`, `Test-LanguageFiles.ps1`, `Test-FileManifest.ps1` before you report the change as done. |
| Any change to a `.ps1` | `Windows-MCP` PowerShell | Run the tests of section 5 and PSScriptAnalyzer with `.github\PSScriptAnalyzerSettings.psd1`. |
| Any change to `Service\*.cs` or `Service\SelfXService\*.cs` | `Windows-MCP` PowerShell, `microsoft-docs:microsoft-code-reference` | Verify every Windows / .NET API against the documentation first; then `tools\Build-SelfXBinaries.ps1`, `Test-ServicePipe.ps1`, `Test-SafeDelete.ps1`, `Test-InstallBinaries.ps1`. |
| Question about .NET 10, named pipes, ACLs, signatures, AppLocker, WDAC, ASR, Intune, Autopilot | `Microsoft Learn` | Look it up; do not answer from memory. Name the source in the pull request when a design decision rests on it. |
| New or updated package, third-party DLL or binary, SDK, library or interface of another vendor | `Microsoft Learn`, `Windows-MCP` PowerShell | Licence check of section 3.5 **before** the code uses it; result in the pull request. |
| Change to the pipe protocol, the trust check, `Install.ps1`, `Uninstall.ps1`, file or registry rights | Sections 3.1 to 3.7 | Go through the diff against these rules before the pull request, in addition to the tests. |
| Code that runs as SYSTEM or administrator and creates, writes, deletes or sets rights below `%ProgramData%\SelfXService`, `%ProgramFiles%\SelfXService` or a folder of the build; any new log line the pipe can cause; any new check that grants or refuses an action | Section 3.6 | Go through every rule of 3.6 and name in the pull request how the change keeps it. |
| Pull request, issue, CI log | `gh api` after `add_repo` | Create a pull request with `gh api repos/fubu2k/SelfX/pulls -f title=... -f head=<branch> -f base=main -F body=@<file>`. Without access: write title and description into the chat and say that the pull request was not created. |
| Any new or changed cache, list, queue, log, file that grows, loop, timer, retry, or read of a file or an event log | Section 3.7 | Name the limit, and what happens when it is reached, in the pull request. |
| Tests | development PC only | Never run the PowerShell tests in the Linux cloud workspace: it has neither `pwsh` nor `dotnet`, and the code is Windows-only. |
| Step of the architecture plan | `Projects` tool | Read the plan document and its addenda first. |

The tests are plain PowerShell scripts with their own assertions (exit code 0 or 1). The repository does not use
Pester; do not add Pester tests and do not add a test framework.

## 2. Project and architecture

**SelfX Service** is a self-service troubleshooting tool for Windows 11 (25H2, build 26200, is the minimum; the
installation stops on older builds) and for terminal servers with Windows Server 2022 or 2025 with Desktop
Experience (build 20348 or newer). Users without technical knowledge fix common problems (Teams, Office,
OneDrive, Outlook, Intune, Windows Update, network) and send device logs to the support.

- The mode comes from Windows, never from a setting: product type workstation (Windows 11) = `Client`, every
  other product type and unreadable data = `TerminalServer` (service: `IsTerminalServer`, PowerShell:
  `Get-SelfXEnvironmentMode` in `SelfXEnvironment.ps1`). With `TerminalServer` only entries classified
  `TerminalServer` = `Show` are offered and the service refuses the others. `Install.ps1` stops on Server Core,
  domain controllers and Windows Enterprise multi-session. Intune cannot install apps on Windows Server: servers
  get the package folder by hand or with Configuration Manager (`Detection.ps1` ends "not detected" with exit
  code 0 and no output, which both Intune and Configuration Manager read as "not installed").

- Installed machine-wide, works **fully offline**: no central backend, no download of scripts or configuration,
  no cloud credentials on the client. Do not add any of these.
- Only SelfX Service is developed here. SelfX Standard and SelfX Admin are not part of this fork.

| Part | Technology | Runs as |
|---|---|---|
| Window `Sources\Self_X.ps1`, status icon `Sources\SelfX_Tray.ps1` | PowerShell 7 + plain WPF, no third-party assemblies | signed-in user |
| Service `Service\SelfXService\*.cs` (`SelfXService.exe`; one partial class `SelfX.SelfXService` in `SelfXService.cs` and `SelfXService.<task>.cs`, plus `SafeTree.cs`, `SelfXTrust.cs`, `SelfXRuntime.cs`, `Program.cs`) | C# / .NET 10, one file without a runtime: uses the .NET 10 runtime (x64) of the device, minimum 10.0.16 | LocalSystem |
| Starter `Service\SelfXLauncher.cs` (`SelfX.exe`), `SelfXSessionStarter.cs`, `SelfXAudio.cs`, `SelfXDisturb.cs`, `SelfXNative.cs`, `SelfXSearch.cs` | C# / .NET 10 (session starter: netstandard2.0; `SelfX.exe` uses the runtime of the device, the four libraries the one of PowerShell 7) | user / installer |
| Action and check scripts `Sources\Scripts_to_run`, `Sources\HealthChecks` | PowerShell 7 | user or SYSTEM, per catalogue |
| `Install.ps1`, `Uninstall.ps1`, `Scripts_to_run\Collect-DeviceLogs.ps1` | **PowerShell 7 first**: started with Windows PowerShell 5.1 (Intune, Autopilot, by hand), each restarts itself once in the checked PowerShell 7 (`Get-SelfXPowerShell7Restart`, `Start-SelfXPowerShell7`, same text in all three, fixed path and command line, signer Microsoft Corporation under a fixed Microsoft root, a probe `-Version` just before, working folder System32, exit code passed back) and stays in 5.1 only without a usable PowerShell 7 (a 32-bit PowerShell never restarts: `Install.ps1` stops there, the other two stay in 5.1). Must stay **Windows PowerShell 5.1** compatible while that fallback exists; no `Get-FileHash` (use `Get-SelfXFileSha256`), `Microsoft.PowerShell.Security` only through `Import-SelfXSecurityModule`, no `*-EventLog` cmdlet | SYSTEM (Collect-DeviceLogs also user) |
| `Detection.ps1` | **Windows PowerShell 5.1** (Intune offers no PowerShell 7 for detection scripts) | SYSTEM |
| `tools\Intune\Detect-SelfXHealth.ps1` (detection script of Intune Remediations, uploaded by the administrator, not part of the package) | **Windows PowerShell 5.1**, plain ASCII, read only | SYSTEM (Intune Management Extension) |
| `tools\*.ps1` | Windows PowerShell 5.1 and PowerShell 7 | build machine / CI |

Flow of a System action: window -> named pipe `\\.\pipe\SelfX.Service` (local only; while another process holds that name,
the fallback name that the service published in `HKLM\SOFTWARE\SelfX\Service`, see 3.3) -> service checks the
installed catalogue and the files -> `pwsh.exe -File <script>.ps1` as SYSTEM. Pipe requests: `PING`, `STATUS`,
`HEALTH [<Id> [<base64 name>]]`, `RUN <script>.ps1`, `APPRETRY <app id>` (retry of one Intune app). Answers of the pipe
(protocol 1.3.0, `PING` answers `PONG 1.3.0`): `RUN` and `APPRETRY` end with `DONE <exit code> <run id>` or
`TIMEOUT <run id>`, otherwise `BUSY` or `ERROR <reason>`; `HEALTH` answers `HEALTH <base64 JSON>`, `STATUS` answers
`STATUS ...`, both `UNAVAILABLE TerminalServer` when the device status is off. The run ID (8 characters of a fixed alphabet,
`RunIdAlphabet`) is made by the service only and goes only outwards: to the client (answer) and to the started script
(`SELFX_RUN_ID`, for its log only); no request carries one and the service never reads one; it grants nothing;
the client accepts answers with and without it and refuses any other text after the code. Every refusal has a fixed reason
code (`R01` ...) in its log line only. Answers that a window or the status icon compares (`PONG`, `STATUS`, `HEALTH`, `UNAVAILABLE`, `DONE`, `TIMEOUT`, `BUSY`,
`ERROR OtherSessions`, `ERROR TerminalServer`, `ERROR NotNeeded`, `ERROR Unknown app`) never change (older windows rely on them); every other
`ERROR` text is shown as a plain error and may change. List of codes and protocol: `docs\Architecture.md`, section "Pipe protocol".

### Layout

| Path | Contents |
|---|---|
| `SelfX Service\` | The package: `Install.ps1`, `Uninstall.ps1`, `Detection.ps1`, `Version.txt`, 60 `Test-*.ps1`, `Service\` (C# sources: one file per program, the service in its folder `Service\SelfXService\`; `Service\Projects\` with the project files and `packages.lock.json`), `Sources\` |
| `SelfX Service\Sources\` | Window, helpers (`SelfX*.ps1`, `Localization.ps1`, `SelfXPaths.ps1`), catalogue `Issues_List.xml`, `Health_Config.xml`, `Tool_Config.xml`, `Ticket_Config.xml`, `Network_Test_Config.xml`, `Languages\` (24 files), `Branding\`, `Scripts_to_run\` (39), `HealthChecks\` |
| `SelfX Service\Bin\` | Not in Git. Output of `tools\Build-SelfXBinaries.ps1` with `SelfX.Binaries.json` and the licence texts in `Bin\Licenses` (the package installs them into `App\Licenses`) |
| `tools\` | Administrative templates (`Policy\SelfX.admx`, `Policy\en-US\SelfX.adml`, `Policy\de-DE\SelfX.adml`, see `docs\Policies.md`), build (`Build-SelfXBinaries.ps1`), packaging (`New-SelfXIntuneWin.ps1`, `SelfXPackage.Common.ps1`), wizard (console `New-SelfXPackage.ps1`, window `Start-SelfXPackageWizard.cmd`, `Wizard\`), package source check (`SelfXNuGet.Common.ps1`), release (`SelfXRelease.Common.ps1`), signing (`SelfXSigning.ps1`), AppLocker / WDAC / SBOM / ASR tools, monitoring (`Intune\Detect-SelfXHealth.ps1`, `Intune\SelfX-Inventory-DCR.json`, see `docs\Monitoring.md`), and their tests |
| `NuGet.config` | Package source of the build: nuget.org only, `signatureValidationMode=require`, trusted repository nuget.org with the owner Microsoft (exactly this value). Checked by `tools\SelfXNuGet.Common.ps1` before every build. |
| `docs\`, `docs\de\`, `docs\images\` | Installation, Configuration, Architecture, Guided-Setup, User-Manual (English; German in `docs\de`) |
| `.github\` | `workflows\service-ci.yml`, `workflows\release.yml`, `scripts\` (only for the workflows), `ISSUE_TEMPLATE\bug_report.yml`, `CODEOWNERS`, `dependabot.yml`, `PSScriptAnalyzerSettings.psd1` |
| `build\`, `.nuget-cache\` | Not in Git (build output) |

The repository keeps `Sources`. The package build sorts its files by class into `App` (code, listed in
`SelfX.Code.json`) and `Config` (configuration and company scripts, listed in `SelfX.Config.json`); on the device
they are `%ProgramFiles%\SelfXService\App` and `%ProgramFiles%\SelfXService\Config`, read by users. `Install.ps1` writes a byte-for-byte private copy
of both into `%ProgramFiles%\SelfXService\System\App` and `System\Config` (`Copy-SelfXSystemCopy`), which only SYSTEM and administrators can
open; the service reads, checks and starts only that copy (`GetSystemCodeRoot`), so a user who locks a file of `App` or `Config` cannot
block a SYSTEM action. The class of a file is decided in one
place: `Get-SelfXFileClass` in `tools\SelfXPackage.Common.ps1`. Details: `docs\Architecture.md`.

## 3. Security rules (not negotiable)

Every signed-in user can send requests to a service that runs as SYSTEM. Treat every input of the pipe, every
file a user can write and every environment variable as hostile.

**3.1 SYSTEM context and whitelist**
- The service starts a script as SYSTEM only when the **installed** `Issues_List.xml` lists its plain file name
  with `Context` = `System` (or `Health_Config.xml` names it as a remediation) and the file passes the file check.
- `RUN` accepts a plain file name only (letters, digits, `_`, `-`, `.`, ending in `.ps1`; no path, no `..`).
  Never add a request, a field or a parameter that carries a path, an argument, script text or code. System
  scripts have no mandatory parameters; the service starts them without parameters.
- `APPRETRY <app id>` is the one request with a value: a GUID that the service accepts only when its own read-only
  reading of the IME cache (`Win32Apps`) lists the app as not installed. The service passes the ID it read itself to
  the fixed `SelfX_Apps_RetryInstall.ps1` in `SELFX_APP_ID` (every other start has no value, also no inherited one); it is
  never a path, an argument or a registry path built from the request.
- `SELFX_CALLER_SID` and `SELFX_CALLER_ADMIN` are set by the service from the pipe client token. A script may use
  the SID to hand a result to that user, never to decide whether something is allowed.
- Before every start the service removes every inherited `SELFX_*` variable (`RemoveServiceVariables`, any case) and then
  sets only its own values. A new variable for scripts gets the prefix `SELFX_`, a fixed name as a constant, a value that
  the service makes or reads itself, and a test in `Test-ServicePipe.ps1`.
- `SELFX_RUN_ID` is the run ID of the start for the script log (`Write-SelfXLog`, machine folder only, fixed form only).
  It labels log lines; no script decides anything with it.
- `SELFX_DEBUG` = `1` is set only while an administrator switched the debug mode on (`DebugUntilUtc` in
  `HKLM\SOFTWARE\SelfX\Diagnostics`, read only when the key is protected like the trust anchor, at most 72 hours). It
  only makes logs more detailed (level `Debug`, run files in `Logs\Runs`); no script decides anything else with it,
  and no request can switch it. A user log writes the level `Debug` only while the user switch in `HKCU` (`VerboseLogUntilUtc`,
  at most 24 hours) is on; it affects only the logs of that user.
- Every System action can be started by every user. Add one only when it is safe for everyone and on devices
  with several users. One script has one context: never list a script as `User` and as `System`.
- Before every start the service checks the rights of `pwsh.exe` and then its embedded signature (Microsoft Corporation under one of
  the two Microsoft roots that `Install.ps1` pins, no revocation check) in every trust mode, and keeps the file open without write and
  delete sharing until the script has ended. When a check fails, nothing starts: rights `R24`, signature or a
  file that cannot be opened for the check `R42` (all with event 4003).
- While it runs, the installed service holds every file and folder of `PowerShell\7` open for reading (`SelfXService.PowerShell.cs`,
  `SafeTree.HoldTree`), so no user can lock them. Never open them there with write or delete access, never wait there, and keep the handles
  until the stop. An MSI update of PowerShell 7 stops and starts the service (Restart Manager): the service must stop at any time.
- Every run (`RUN`, `APPRETRY`, `HEALTH`, background check) has its own job object without breakaway (`KILL_ON_JOB_CLOSE` only);
  without a job nothing starts (`R32`). Never allow breakaway and never start a script outside `StartScript`.
- Configuration never contains executable code; it only selects which listed script runs. A file without a class
  or without a list entry is an error (fail closed), never a default.

**3.2 Pipe and sessions.** Keep these limits; a change needs a test in `Test-ServicePipe.ps1` and a reason in the
pull request. They are constants in `Service\SelfXService\SelfXService.cs`:

| Limit | Value |
|---|---|
| Connections in total / per user | 64 / 8 (applied when the connection is accepted) |
| Deadline for the whole request | 5 s (`RequestReadTimeoutMs`), overlapped I/O |
| Response write / client close | 10 s / 10 s |
| Request length | 512 characters |
| Pause per user after a check / before the same action again | 3 s / 15 s |
| System actions at the same time | 1 (others get *busy*, R19); next to a running check only while no other caller waits in the queue for an action before it (otherwise *busy*, R38); every refusal at the slot is rate limited |
| Queue of the slot (`RUN`, `APPRETRY`, `HEALTH`, background check) | a caller refused because the slot is busy joins the queue: key = SID, one entry per SID, at most 16 (`TurnQueueMaxLength`); an entry ends 20 s after the last request (`TurnEntryExpirySeconds`); the free slot is kept 20 s for the first caller (`TurnReservationSeconds`; others get *busy*, R37); the holder never joins by its own requests |
| Background check in the queue | joins after 3 busy tries in a row (`BackgroundTurnAfterPostponements`); starts without the load check after 5 load postponements in a row (`BackgroundMaxLoadPostponements`) and on its turn |
| Client waits for its turn | `RUN`, `APPRETRY`, `HEALTH` sent again every 5 s while *busy* (`SelfXTurnRetryMs`), at most 130 min (`SelfXTurnMaxWaitSeconds`), `SelfXServiceClient.ps1` |
| Caller without a readable SID | only `PING` and `STATUS`; every other request is refused (R36). No limit has a fallback key by name |
| Health runs at the same time / waiting `HEALTH` requests | 1 / 1 (`MaxWaitingHealthRequests`; more get *busy*, R34; the waiting place goes only to the first caller of the queue). `HEALTH` is refused (R06) while a repair runs |
| `HEALTH` requests in progress per user (running or waiting) | 1 (`MaxHealthRequestsPerUser`; a further one gets *busy* at once, R05) |
| Script timeout | default 900 s, maximum 7200 s; health 240 s |
| Rejected requests in the log | 20 per minute (every line a request can cause, also *busy*, request and connection errors, in `SelfXService.Requests.log`); log text cleaned and shortened to 600 characters; the text of an invalid name (R11) to 64 characters and its length |
| System actions (`RUN` and `APPRETRY`) per caller SID | 20 in a sliding hour (`MaxActionStartsPerUserPerHour`, also administrators; more get *busy*, R39), kept over a restart in `Cache\AuditLimits.json`; a caller without a readable SID gets only `PING` and `STATUS` (R36, see above) |
| Check problems in the audit log | one line per reason code (R21 to R30, R32, R42, R43: `CheckProblemReasons`) and hour (`CheckProblemRepeatInterval`), in every scope and whatever the text, kept over a restart in `Cache\AuditLimits.json`; the rest in `SelfXService.Requests.log`. A file of the check in use by another program is R40, only in `SelfXService.Requests.log` |
| Service logs | `SelfXService.log` (audit trail: service, start and end of every action with at most 8 lines / 256 characters of output, check problems) and `SelfXService.Requests.log`; each rotates at 5 MB and keeps 3 older files (40 MB together) |

- Pipe ACL: network access denied, local authenticated users only. The client checks that the pipe server is the
  running `SelfXService` (process ID from the service control manager).
- `OtherSessions` = `Block` stays on every disturbing action (restart, disk check, restart of the
  network adapters, restart of the Intune service, time synchronization, print queue) and on **every** catalogue entry of the
  same script. A normal user is blocked while another user is signed in (an active **or disconnected** session: with fast
  user switching the other session is disconnected, its work stays open); elevated administrators are not;
  when the sessions cannot be read, the action is blocked. A new disturbing action gets `OtherSessions` = `Block`.
- The device logs report contains only the data of the requesting user unless an elevated administrator asks. Own actions
  of a user are assigned only by the SID that the service wrote (run file head, start and end lines of `SelfXService.log`,
  refusals and the whole output in `SelfXService.Requests.log`, all older files of both), never by an account name.

**3.3 File system and registry**
- SYSTEM never reads from a folder a user can write (`%ProgramData%\SelfXService\Logs\Users\<SID>`, `%TEMP%`,
  `%LOCALAPPDATA%`, the profile). User logs are added to a report by the window with the rights of the user.
- Delete code never follows junctions or symbolic links (`Uninstall.ps1`, `/removetree:`, `/cleandata:`, `/cleanold:` and
  `/cleanspool` of `SelfXService.exe`). `Test-Uninstall.ps1` and `Test-SafeDelete.ps1` must keep passing.
- `%ProgramFiles%\SelfXService`: SYSTEM and administrators write, users read and execute. `%ProgramData%\SelfXService\Cache` and the
  folder of the inventory file next to the install folder (`<InstallFolder>.Inventory`, not in `%ProgramData%`): SYSTEM and administrators only. `Reports\<SID>`: SYSTEM, administrators and that user.
  The service checks the install folder, `App`, `Config`, every entry below them and the folders above them before
  every start (`IsInstallationProtected`, same rules as for PowerShell 7; event 4005, also with
  `Service_FileCheck` = `Audit`). On the folders above, `Delete` and `GENERIC_ALL` count too; `Install.ps1` and
  `Collect-DeviceLogs.ps1` use the same mask.
- The event log *SelfX* can be written and cleared only by SYSTEM and administrators (`Set-SelfXEventLogRights`).
- Private copy `%ProgramFiles%\SelfXService\System` (`System\App`, `System\Config`): owner SYSTEM or Administrators, protected DACL with
  only `S-1-5-18` and `S-1-5-32-544`, every folder and file created with these rights in the same call (`New-SelfXPrivateFolder`,
  `Copy-SelfXPrivateFile`: create new, read the rights back from the same handle, then write). Before every start the service checks
  that no other identity has any allow rule there (whatever the right, also inherit-only), that nothing is a link and that the owner
  is trusted (`IsSystemCopyPrivate`, event 4005, fail closed); of the users' `App` and `Config` it reads only their rights. Never
  give users a right on `System`, never let the service read a file from `App` or `Config`, and keep both copies bound to the same
  lists (`Test-SelfXInstalledFiles`, `Detection.ps1`). The install folder holds nothing but `App`, `Config` and `System`. `Install.ps1` resets the rights of the install folder, `App` and `Config` one folder
  at a time: never `icacls /reset /T` or `/T` on a folder a user could have written to as SYSTEM (`/T` follows junctions).
- Work folders of an update (`Install.ps1`): fixed names next to the install folder (`<InstallFolder>.UpdateStage`, `.UpdateOld`,
  `.UpdateDone`, `.UpdateFailed`), never below `%TEMP%` or `%ProgramData%`. They are created with the rights of the private copy
  (SYSTEM and administrators only) from the first moment; users get their read rights on `App` and `Config` only after the exchange and
  after the check of the installed files. They are checked before every use: a work folder that is a link, a file,
  owned by someone else, inheriting rights or writable for others is never used or followed; it is removed with the delete helper.
  `-ConfigOnly` uses `<InstallFolder>.ConfigStage` and `.ConfigOld` without these checks: the stage folder gives users no right until it is
  checked and in place; a left-over `.ConfigOld` is renamed back to `Config` only when `Config` is missing (a `Config` that is then a link stops
  the run), and every other rest is removed with the delete helper (no link is followed). Then it exchanges `System\Config` the same
  way through `<InstallFolder>.SystemConfigStage` and `.SystemConfigOld`, written with the rights of the private copy from the first
  moment and checked with `Test-SelfXPrivateTree`; an installation without a private `System` is refused before any change.
  `Uninstall.ps1` removes all these work folders. Nothing runs from a work folder.
- One run of `Install.ps1` or `Uninstall.ps1` at a time: every run (also `-ConfigOnly`) holds the lock file `<InstallFolder>.InstallLock`
  (`Enter-SelfXInstallLock`, block `SELFX-LOCK`, the same text in both scripts) from the administrator check to its end, before any change; so
  does the restart helper of the service (`SelfXService.exe /restartservice`). It is created new, without sharing, with
  `DeleteOnClose` and the rights of the private copy in the same call. While another run holds it, the run changes nothing and ends
  with 1618. A left-over file is deleted without following a link; a folder or a junction at that name is an error. Never change
  anything before the lock is held.
- Accounts and groups **always by SID**, never by name (names are localized: "Everyone" is "Jeder" on German
  Windows): `S-1-1-0`, `S-1-5-18`, `S-1-5-32-544`, `S-1-5-32-545`. This holds for ACLs, icacls, AppLocker, pipe
  rights and group comparisons, in PowerShell and in C#.
- Paths come from one resolver: `Sources\SelfXPaths.ps1` in PowerShell, `GetConfigRoot` / `GetConfigFilePath` /
  `ResolveScriptPath` in the service. No environment variable, registry value or request may influence them.
- Pipe name and service key `HKLM\SOFTWARE\SelfX\Service` (value `PipeName`): the normal name is the fixed `SelfX.Service`. When
  another process holds it, the service listens on a fallback name `SelfX.Service.` + 32 lower-case hexadecimal characters (128 bits
  of `RandomNumberGenerator`, `FirstPipeInstance`, the same ACL; a new name on a collision) and publishes the current name only after
  its instance exists (on the fixed name it publishes the fixed name). `Install.ps1` creates the key with the rights of the trust
  anchor (`Set-SelfXServiceKey`; a key that is not as expected is deleted and created again with its rights in one step);
  `Uninstall.ps1` removes it. The service never creates the key and writes it only while it is protected (`IsKeyProtected` on the
  handle it writes through); otherwise it publishes nothing, with a log line and event 4020. The client (`SelfXServiceClient.ps1`)
  reads it only while it is protected and uses only an exact match of the form; anything else means the fixed name. No request,
  environment variable, file or user-writable place may influence the name.
- Data folder (F34): the normal folder is the fixed `%ProgramData%\SelfXService`. When it belongs to another account and cannot be
  replaced (a standard user created it before the installation and holds it open, shut SYSTEM out or filled it with a tree too deep to
  remove), `Install.ps1` leaves it alone and uses `SelfXService.` + 32 lower-case hexadecimal characters (`New-SelfXFallbackDataName`,
  128 bits of `RandomNumberGenerator`) and publishes the name in the value `DataFolder` of the service key (`Publish-SelfXDataFolder`).
  Every reader resolves the folder with the same rule: the block `SELFX-DATAROOT` (`Get-SelfXDataRoot`, the same text in `Install.ps1`,
  `Uninstall.ps1`, `Detection.ps1`, `Sources\SelfXPaths.ps1` and `tools\Intune\Detect-SelfXHealth.ps1`; `Test-Detection.ps1` compares them)
  and `ResolveDataFolder` of the service: the value only while the key is protected and only in that exact form, otherwise the fixed
  name; the root is the folder CommonApplicationData of Windows, never a variable. Never build the path of the data folder by hand.
  While a fallback folder exists, `Uninstall.ps1` keeps the service key with the value `DataFolder` only (`Test-SelfXFallbackDataFolder`),
  so a new installation uses that folder again; otherwise it removes the key.
- Read XML without DTD. Read a file once and check what was read (no second look by path).

**3.4 No compiling on the device; integrity**
- Nothing is compiled on a device. The programs are built once with `tools\Build-SelfXBinaries.ps1`
  (reproducible; CI builds twice and compares the SHA256). `Install.ps1` checks `Bin` against
  `SelfX.Binaries.json` and the package against `SelfX.Code.json` / `SelfX.Config.json` **before** it changes
  anything, and the installed folder after the copy. Never add `Add-Type` with source text, `csc.exe` or
  `dotnet build` to a file that is installed. (`Add-Type -LiteralPath` of a built, listed DLL is the existing
  pattern.)
- Nobody writes a hash by hand. Hashes, lists and digests are written by the build and the package tools.
- Trust anchor `HKLM\SOFTWARE\SelfX\Trust` (`Mode` = `Hash` or `Signature`, `Signers`): written by `Install.ps1`,
  never taken from the package, read by the service before every start. Missing or unsafe anchor = nothing
  starts (event 4006); failed signature check = nothing starts, also with `Service_FileCheck` = `Audit`
  (event 4007); file differences = event 4005. An empty or malformed signer list is an error, never "allow all".
- Diagnostics key `HKLM\SOFTWARE\SelfX\Diagnostics` (value `DebugUntilUtc` of the debug mode): created by `Install.ps1` with the
  rights of the trust anchor (`Set-SelfXDiagnosticsKey`), removed by `Uninstall.ps1`, only read by the service (`IsKeyProtected`,
  the same check as for the anchor). An unprotected key keeps the debug mode off (event 4018).
- .NET runtime of the device: its files are in no list, so place and rights are checked. `Install.ps1` (also `-ConfigOnly`) checks it before any change
  and before its helper runs (`Assert-SelfXRuntime`: default folder, stable 10.0.x from the minimum on, only SYSTEM, Administrators and TrustedInstaller may
  change it, no link, probe `/runtimeprobe`); missing or too old = 1618, unsafe = 1. `Uninstall.ps1` without a usable runtime removes the program and leaves
  `%ProgramData%\SelfXService` as it is. Never delete there by path instead, never download, install or remove the runtime, never put it into the package or the
  release, never set a value below `HKLM\SOFTWARE\Microsoft\.NET`. The block `SELFX-RUNTIME` is the same text in `Install.ps1` and `Uninstall.ps1`. The folders
  above the runtime count with `Delete` and `GENERIC_ALL` too (`0x100D0040`, `RuntimeParentChangeRights` of the service). A variable `DOTNET_ROLL_FORWARD*` of
  the machine or the service other than `LatestPatch` stops `Install.ps1` with 1 (`Get-SelfXRollForwardProblem`) and every self-restart of the service. Without
  the helper, `Uninstall.ps1` removes a work folder only through `Remove-SelfXProtectedTree` (every entry checked first, one entry at a time, no recursion).
- The service checks the rights of the runtime it runs with at its start (before the listener) and every 5 minutes (`VerifyRuntime`): unprotected or unreadable
  = nothing starts as SYSTEM (`R43`, event 4021). Events 4022 (the restart helper could not start the service again) and 4023 (started on a runtime that is
  not accepted) are written by the program itself.
- The service restarts itself only for a newer patch of the runtime (`SelfXService.Runtime.cs`): both slots free and no caller waiting, rights and probe in
  order, at most once per version in 24 hours (`Cache\Runtime.restart.txt`), through `SelfXService.exe /restartservice` under the lock of `Install.ps1`. The
  service reads the exit code of the helper: 2 (nothing done) frees both slots at once and removes the record. No exception of the check may end the
  service. No request may lead there. `/runtimeprobe` and `/restartservice` take no value.
- Every start of a .NET program as SYSTEM or administrator is without `DOTNET_*`, `CORECLR_*`, `COMPlus_*` and `COREHOST_*`
  (`RemoveRuntimeVariables`, `Invoke-SelfXWithoutRuntimeVariables`).
- Policy key `HKLM\SOFTWARE\Policies\SelfX` (group policy or Intune, template `tools\Policy\SelfX.admx`): the one named exception to
  "configuration only in `Config`". Read only when it and its sub key `BlockedActions` are protected like the trust anchor
  (`IsKeyProtected` in the service, `Get-SelfXPolicyKeyProblem` in `Sources\SelfXPolicy.ps1`); otherwise no policy applies (event 4019).
  The fixed list of values is `$Script:SelfXPolicyDefinitions` in `SelfXPolicy.ps1`; the ADMX, both ADML files and the names the
  service reads (`PolicyServiceValueNames`) must match it (`Test-Policy.ps1`, `Test-ServicePipe.ps1`). A policy value never names a
  script, a path, a picture or code, and never adds a catalogue entry. It can only block actions and set terminal server settings
  and `Support_Agent`, `SystemInfo_Drive_Paths` and `Network_Drives` only to `Off` (the agent ID comes only from the package). `BlockedActions` holds Ids of catalogue entries (compared without case); a blocked Id blocks its script for every
  caller (`R35`) and the window offers no repair of the device status with that script. A new value needs a check of its own, the
  ADMX, both ADML files and the docs.
- No `Invoke-Expression`, no string-built command lines, no plain-text passwords (the PSScriptAnalyzer rules in
  `.github\PSScriptAnalyzerSettings.psd1` fail the CI). Start processes with an argument list. The one exception is the
  restart in PowerShell 7 from Windows PowerShell 5.1 (`ConvertTo-SelfXRestartArgument`, `Get-SelfXPowerShell7Restart`), because
  .NET Framework has no `ArgumentList`: fixed text, parameter names only from a fixed list per script, every value in quotation
  marks, values with a quotation mark, a control character, a leading `-` or a trailing `\` are not passed, paths only as full
  paths. New code does not use this exception; wherever an argument list is possible, it stays mandatory. Passwords stay
  `SecureString` and never reach a log, an output or an error message.
- Logs and error messages: no tokens, no passwords, no contents of other users. Log text that comes from a
  request is cleaned first.
- GitHub Actions stay pinned to a full commit SHA, workflow tokens stay `contents: read` (in `release.yml` only the last
  step of the last job gets a token that can write releases), `persist-credentials: false`.

**3.5 Third-party code, licences and signatures**
- No third-party DLL in the package. The package ships only DLLs built from the sources of this repository; third-party
  code is allowed only as an assembly embedded in the single-file programs (the native starter of .NET and the packages of
  `SelfXService.exe`). Every library folder of `Bin` holds only its own DLL (the build stops otherwise); there is no
  `Bin\WinRT` (Windows SDK projection) any more, and `Install.ps1`, the package tools and `Test-FileManifest.ps1` refuse it
  and every projection, MSAL, MCP or `Microsoft.Extensions` file. Prefer a direct call of a documented Windows API over a
  new package.
- Licence check before any third-party package, library, SDK, binary or interface is used (also a new version or a
  transitive package): name, version, owner or publisher, signature, licence and its source (licence file in the
  package or the SPDX expression in the nuspec of a signed package), conditions (licence text, notice) and the result
  in the pull request. A licence that is missing or unclear means the code is not used. The conditions are met in the
  same pull request: `NOTICE.en.md` and `NOTICE.md` list every package of the lock files with version and licence, and the
  licence texts are delivered with the package in `App\Licenses` (the build copies them from the packages and accepts only
  MIT; a new package also needs its name in `$script:SelfXLicenseFileNames`, in `$script:SelfXPayloadLicenseFiles` of
  `tools\SelfXRelease.Common.ps1` and in the list of `Test-SelfXConfigPackageLayout` in `Install.ps1`). `Test-FileManifest.ps1` checks both;
  `Test-SelfXRelease.ps1` and `Test-SelfXPackageWizard.ps1` compare the three lists. Every package carries the texts: the full package
  in `App\Licenses`, the configuration package in `Licenses` at its top (not installed). The wizard builds no package from a payload
  without them. The release file with the administrative templates holds `LICENSE.md` (`$script:SelfXPolicyArchiveRootFiles`), and the
  scripts that are uploaded on their own (`Detection.ps1`, `tools\Intune\Detect-SelfXHealth.ps1`) name the licence in their header. The native
  starter inside the programs (`Microsoft.NETCore.App.Host.win-x64`) counts as a part of the .NET runtime and is under the Microsoft .NET Library License: its text
  (`tools\Licenses\dotnet-library.LICENSE.txt`, the LICENSE.txt of the .NET SDK for Windows) is shipped as
  `App\Licenses\dotnet-library.LICENSE.txt`, and both notice files name it. The same text is the last part of
  `THIRD-PARTY-NOTICES.txt` in the root, which both notice files link; the package installs it into `App\Licenses` (`Test-FileManifest.ps1` compares the two texts): change
  both together. When a new .NET SDK brings another text of that
  licence, replace the file with it.
- Never re-sign a file that already has a valid signature of another signer (a Microsoft DLL, a vendor binary). The
  signing paths (`tools\SelfXSigning.ps1`, the signature mode of the package wizard) sign only files of this
  repository and refuse such a file (fail closed, `Test-SelfXForeignSignature`; any signer certificate counts, whatever the
  status). Never work around the check.

**3.6 Patterns that a security scan found more than once.** These rules apply to every new or changed line. Code that
still breaks one of them is an open finding: do not copy it, and do not take it as the pattern to follow.

*File system as SYSTEM or administrator (also the tools on the build machine)*
- `%ProgramData%\SelfXService` and every folder below it can exist **before** SelfX is installed and **after** an uninstall,
  created and owned by a standard user. Code that runs as SYSTEM never takes an existing folder or file there as safe
  because of its name. Before it writes, appends, deletes or sets rights, it checks owner (SYSTEM or Administrators),
  type (no reparse point) and DACL (nobody else can write) - also for `Start-Transcript`, log files and the files of Intune scripts.
- Check and use on **one handle**: open without following links (`FILE_FLAG_OPEN_REPARSE_POINT`), read the attributes,
  owner and DACL from that handle, and write, list and delete through it or relative to it (`SafeTree`). Two lookups by path
  (`Get-Acl`, then `Get-Item`, then `AppendAllText`) are a race, not a check. Paths in PowerShell use `-LiteralPath`. Where only a
  path is possible, take the full path with the `\\?\` prefix, so Windows does not change a name with trailing spaces or dots.
- Lock first, then clean: a folder gets its final owner and its protected DACL in **one** step (create it with its security
  descriptor, or `/setowner` and `/inheritance:r /grant:r`), **before** it is listed or cleaned. Never `icacls /reset` on a folder
  that is already protected: the reset opens it to users again for a moment.
- Taking over a folder that a user owns is not a fix, because a handle that the user opened earlier keeps its rights. Remove
  such a folder with the delete helper and create it again.
- Never `Remove-Item -Recurse` on a tree that someone else could have written to (Windows PowerShell 5.1 follows junctions
  with `-Force`). This also applies to `tools\` and the package wizard. Use `SelfXService.exe /removetree:` on the device, and a
  handle-based or `\\?\` delete that does not follow links on the build machine.
- A run that ends with 1618 (retry) or with an error leaves nothing that a user could take over before the next run.

*Pipe and service*
- Every pipe instance is created with `FirstPipeInstance` or while an instance of the service still exists. There is never a
  moment without an instance in which a user could create the name. The client checks that the server is the running
  `SelfXService` for **every** request (also `PING`, `STATUS`, `HEALTH`). When that cannot be checked, it refuses the
  answer (fail closed).
- The service never depends on getting the fixed pipe name: a held name leads to the fallback name of 3.3, never to a retry loop
  without a way out. On a published fallback name the client sends nothing unless the server is confirmed (state 1) for every request;
  it may try the fixed name once when nothing was sent. The service connects to a pipe only to end its own wait at a stop: on its
  current name and with `TokenImpersonationLevel.Anonymous` (a client without a level allows full impersonation).
- Every log line that a request can cause goes through the rate limit of rejected requests: refusals, *busy*, connection and
  request errors; they go to `SelfXService.Requests.log`. Only lines whose number is bounded per user (start and end of an
  action, under the hourly start limit), per fixed reason code and hour (check problems, never keyed by text) or by the service
  itself go to the audit log `SelfXService.log`; a limit that a restart would reset is kept in `Cache\AuditLimits.json`. A loop
  of one user must never be able to rotate `SelfXService.log`.
- Limits per user use the caller's SID from the token. There is no shared fallback key such as `user:unknown`: a caller
  without a readable SID is refused.
- A file that the service reads before a start can be opened, and so locked, by a user who can read it. Read it with
  `FileShare.Read | FileShare.Delete`. Treat a sharing violation as an error with its own reason code and log line (rate
  limited). In the pull request, name what a user's lock blocks. The service never waits on such a lock without a time limit.
- One user must not be able to keep the single run slot or the health slot for good: a new action, check or wait queue
  states how other users get their turn.
- The same holds for a program that runs as SYSTEM: start and check it from the private copy in `System`, never from `App`, when it
  is needed while the service is stopped or the install lock is held. What can fail because of a user's lock is checked **before** the
  service is stopped, and the way back always tries to start the service again.
- A clean-up over many entries has a time limit for each entry. An entry in use is left, counted and named; it never ends the
  clean-up of the entries after it.
- Code that runs as SYSTEM or administrator never opens a file or folder that a user can read without a time limit: a user can hold an
  oplock on it and never let it go (also while `Install.ps1` or `Uninstall.ps1` holds the install lock). Read the private copy in
  `System` instead where there is one, open with `FILE_COMPLETE_IF_OPLOCKED` where the code can, and put a time limit around the rest
  (the delete helper ends itself after `SafeDeleteTimeLimitSeconds`; `Install.ps1` then ends with 1618).

*Decisions*
- Fail closed on every check that grants a SYSTEM action: a policy, `BlockedActions`, `Health_Config.xml`, or a health check that
  is switched off. When the value cannot be read (also while group policy is writing it), the action is blocked.
- A repair with `When="NotOK"` uses the age of the row that shows the problem, never the write time of the whole file. The same holds
  for every reuse of stored results: a partial check never makes the rest look new.
- The exit code tells the truth: when a step that was asked for did not finish (for example deleting the logs), the run does not
  end with 0.

*Window, status icon and tools with administrator rights*
- The registry, the environment variables, `%TEMP%`, the profile and the module folder of an account can be changed by every program of
  that account, also without elevation. An elevated process never takes a program, a module, a command line or a folder from there.
- User actions, links, `mailto:` and app addresses (`ms-settings:` and others) go through the existing helpers
  (`Start-SelfXHiddenPowerShell -UserAction`, `Open-SelfXUriUnelevated`), which use the rights of the desktop. When these throw, nothing starts:
  never catch the error and open it directly. An elevated window never starts the status icon.
- Every process that can run elevated sets `PSModulePath` to folders that only administrators can change before the first command that
  could load a module. This also applies to new runspaces and child processes. No `cmd.exe` with a value from the environment.
- A downloaded or external tool runs as a copy in a folder from `New-SelfXPrivateFolder`; its signature is checked on that copy
  directly before the start. Files next to the original are not copied.
- A result goes to its final place with a move that fails when the target exists. Never delete and create again, never move into a
  folder that is already there.
- A default output path in a folder where users can create entries (`C:\Windows\Temp`) is never taken as a folder and never follows a link,
  also not in a parent folder.

*Data of other users*
- Filters "only the data of this user" recognise every identity of the user: the SID, the Entra object ID and the UPN. An
  unknown format is left out, never included.
- A folder that receives a report, ticket or log of a user (also a redirected Downloads folder) is checked with its DACL:
  nobody else may read it. A folder of a user (`Logs\Users\<SID>`) is used only when that user or SYSTEM owns it.
- Sessions and processes of a user are selected by SID, never by the short user name.
- The path of the data folder is resolved also in background runspaces (`SelfXPaths.ps1`); a fixed path is no replacement when that
  did not work. Before a file is sent or attached, its owner is checked and links are refused.
- Masking is fail closed: when a value can hold a password (for example an address with `@`), hide too much rather than too little. Add
  a test with separators and special characters in the password.
- Values that end in a CSV file go through `ConvertTo-SelfXCsvSafeValue`, in HTML through `HtmlEncode`. A program name, network name or
  file name is foreign text.
- A Monitoring or Intune file (`tools\Intune\*`, DCR) reads only paths that only SYSTEM and administrators can create.

**3.7 Limits: nothing grows or repeats without an end.** SelfX runs for weeks, and every user can cause work again and again. Each
of these rules applies to the service, the window, the status icon, the scripts and the tools.

*Memory and lists*
- Every dictionary, list, queue and cache that lives longer than one request has a maximum number of entries as a constant **and** a
  rule for what leaves it (age, oldest first). Examples in the service: `TurnQueueMaxLength`,
  `MaxSignatureCacheEntries`, `MaxHeldEntries`.
- A key never comes from free text of a request. Use the SID, a fixed reason code or an Id of the catalogue.
- When the maximum is reached, the code does what its purpose needs: a limit that protects refuses (fail closed), a cache drops
  entries. It never removes the limit for one caller to make room for another.
- Output of a script or program is cut while it is read, not after it is complete in memory (`MaxOutputLength`, `MaxOutputLineLength`).
- Timers, runspaces, processes, handles and event handlers are ended or released by the code that made them, also after an error. A
  timer or a click never starts a second run of the same work while the first one runs.

*Files and logs*
- Every file that grows has a maximum size and a rule for old data: rotation (`MaxLogBytes`, `LogOldFiles`), a size per day (machine logs:
  10 MB, `SelfXLog.ps1`), or a number and an age (`MaxRunFiles`, `MaxRunFileDays`). An age alone is not a limit: a file can fill
  the disk in one day.
- Lines that a user can cause have a limit in number (3.2) and in length, and control characters and line breaks are removed or the
  request is refused. An unknown name is not written to the log in full.
- Write a state only when it changed. A repeated event or log line needs a pause and a stored "already reported".

*Reading and searching*
- Check the size before you read a whole file, or read at most a fixed number of bytes (`MaxFileListBytes`, `MaxCatalogBytes`,
  `Read-SelfXLogText`). This also applies to files that SelfX wrote itself.
- Never search a complete log, event log, registry tree or folder again on every request, click or timer. Read the newest part
  (`-MaxEvents`, `StartTime`, the last bytes), stop at the result, and keep the result for a stated time.
- A walk through folders or the registry has limits for depth, number of entries and total time, and never follows a link.
- A regular expression on foreign text has no nested repetition, and the text has a maximum length.

*Repeating and loading again*
- Every loop that waits or tries again has a pause **and** an end (number of tries or total time), for example `SelfXTurnRetryMs`
  with `SelfXTurnMaxWaitSeconds`. `while ($true)` without a visible end is an error.
- Loading again (device status, service status, update of a view) has a minimum pause, runs once at a time and uses a stored result
  that is new enough. Many windows on a terminal server multiply every interval.
- An error never leads to an immediate new try. A restart that the program does itself has a stored limit that a restart does not reset
  (example: `Cache\Runtime.restart.txt`).

*Proof*
- Every limit is a named constant with its reason in a comment, not a number in the middle of the code. The test uses the limit
  itself: one below, exactly at it, and above it. A limit of section 3.2 is changed together with its test and the docs.
- The pull request answers for new code: What grows? Who can cause it? Where does it end? What do other users notice then?

**3.8 After a security fix.** The pull request that fixes a finding also adds the general rule here (3.6 or 3.7) when no rule covers it
yet, with a test that fails without the fix. Describe the pattern, never the way to use it: this repository is public. An open finding is
not described here, in an issue or in a pull request; `SECURITY.en.md` names the way to report one.

State in every pull request that touches section 3: attack surface, rights context, misuse scenarios, the
countermeasures, remaining risks and the tests.

## 4. Change workflows

**4.1 New or changed action**

| File | What |
|---|---|
| `Sources\Issues_List.xml` | `<Action Id="...">` with a new, stable `Id` (never change a released `Id`); `Context`; for `System` also `TimeoutSeconds` and, when disturbing, `OtherSessions`. A further entry for a script that already has one gets `Part_Of` (one row per script). Raise `XML_Version` and add a history line. |
| `Sources\Scripts_to_run\<name>.ps1` | Header with `.SYNOPSIS`, `.DESCRIPTION`, `.NOTES` (`Name`, `Package`, `Context : User` or `Context : System`, `Version`, history table). Logging through `SelfXLog.ps1`. Exit code 0 = success. A System script leaves no process running when it ends; something that must keep running is started as a service or a scheduled task, otherwise the service ends it with the job of the run (`R33`). |
| `tools\SelfXPackage.Common.ps1` | Add the new project file to `$script:SelfXCodeFileNames`; otherwise the build stops and `Test-FileManifest.ps1` fails. |
| `Sources\Languages\<culture>.xml` | `<Action Id>` / `<Message Id>` texts. English base text is in `Issues_List.xml`. `de.xml` and `en.xml` are the minimum; this project delivers new texts in **all 24** language files. Keep placeholders (`{0}`) and element names. |
| `Test-Scripts.ps1` (and a test of its own when the script has logic) | The script runs in the sandbox with mocked commands. |
| `docs\Configuration.md` + `docs\de\Configuration.md`, `README.md` + `README.de.md`, `CHANGELOG.en.md` + `CHANGELOG.md` | Describe the action, its context and its effect. |

A new health check or remediation: the same, with `Health_Config.xml` instead of the catalogue and
`Test-HealthStatus.ps1`. Check scripts are read-only.

**4.2 C# and NuGet**
- Versions are fixed in the `.csproj` files; `packages.lock.json` is checked in and the build restores in locked
  mode from nuget.org only, with a fresh package cache and required repository signature (owner Microsoft, nothing else).
- A new or updated package (also from Dependabot) comes with its updated `packages.lock.json` in the **same** pull
  request. The NuGet audit runs during the restore; `NU1901` to `NU1905` are errors. Never switch the audit off
  (`NuGetAudit`, `NoWarn`) to get a build through. `tools\Test-SelfXNuGetConfig.ps1` and the CI job
  "Build with .NET 10" must pass.
- `SelfXService.exe` and `SelfX.exe` are built without a runtime (`SelfContained=false`, `RollForward=LatestPatch`, `AppHostDotNetSearch=Global`,
  `StartupHookSupport=false`). The build reads the content of both programs and stops on every file that is not in its list
  (`tools\SelfXBundle.Common.ps1`). The minimum version is `SelfXMinimumRuntime` in `Directory.Build.props` and has to be the same in `SelfXRuntime.cs`, `Install.ps1`, `Uninstall.ps1`,
  `Detection.ps1`, `SelfXRelease.Common.ps1`, `.github\scripts\Install-DotNetRuntime.ps1` and the docs (`Test-DotNetRuntime.ps1` compares them). Raise it only when a fix is
  needed on every device; a .NET patch alone needs no release.
- The workflows install one exact .NET SDK (`dotnet-version` in `service-ci.yml`, twice, and in `release.yml`). A new .NET patch version comes in one
  pull request: this version, the packages in the `.csproj`, `packages.lock.json` and the versions in `NOTICE.en.md` and `NOTICE.md`.
  `System.ServiceProcess.ServiceController` must not be newer than the copy in the PowerShell 7 of the CI runner, otherwise the tests cannot load the built service.
- Never add a package source, fallback folder, credentials or trusted author to `NuGet.config`, never set
  `signatureValidationMode` to anything but `require` and never name a package source in the build script or a
  project file. The build stops on environment variables that bypass `NuGet.config` (`Get-SelfXUnsafeBuildVariable`);
  never weaken that list. When nuget.org changes its repository certificate, add it with `dotnet nuget trust sync` and check
  the subject `CN=NuGet.org Repository by Microsoft`. `tools\Test-SelfXNuGetConfig.ps1` must pass: it pins the SHA256 fingerprint of the current nuget.org certificate and checks that no other certificate or author is trusted. A new certificate changes the fingerprint, so the test must be updated with it.
- Prefer no new dependency: call Windows directly when that is reasonable (as `SelfXTrust` does).

**4.3 Version and release**
- The version is the one line of `SelfX Service\Version.txt`. `$ExpectedVersion` in `Detection.ps1` must be the
  same value (the packaging script stops otherwise), with a history line in `Detection.ps1`. Without both,
  Intune does not roll out the update. `Tool_Config.xml` does not carry the version.
- Changed files get a new version and a history line in their own header. The part files of the service
  (`Service\SelfXService\SelfXService.<task>.cs`) have no version of their own: a change to one of them gets its history line in
  `SelfXService.cs`.
- Release: tag `v<Version.txt>` on `main`; `release.yml` runs the CI tests for the tagged commit, builds programs,
  `.intunewin`, payload archive, SBOM, the archive of the administrative templates (`-admx.zip`) and `SHA256SUMS.txt`, takes the notes from the section of the version in
  `CHANGELOG.en.md` and **publishes** the release (a draft only with the repository variable `RELEASE_DRAFT=true`).
  A pushed tag is therefore a public release: create tags only on explicit request.
- Upload to Intune the `build\SelfX-Service-<version>.Detection.ps1` that the build writes, not the copy in the
  repository (it holds the placeholders `__SELFX_CODE_HASH__` and `__SELFX_CONFIG_HASH__`).
- A change must keep working for: new installation, update, uninstall, detection, Autopilot / ESP (a missing
  PowerShell 7 must never make Autopilot fail; an unsafe state is a hard stop).

**4.4 Pull request.** Small and focused. The description names: purpose, affected part (Service, tools, docs),
technical change, security effect, rights context, tests, risks, rollback. Also give a list of the changed files
and a test checklist. Write titles, descriptions and commit messages in English.

## 5. Tests and quality

All of these must pass locally and in CI (`.github\workflows\service-ci.yml`, seven jobs; the PowerShell 7 tests run in
three parallel parts and the job "Tests in PowerShell 7" passes only when all parts passed) before a change counts
as done. A failing or skipped test is reported, never hidden.

| Set | Files | Where |
|---|---|---|
| Package tests | all 60 `SelfX Service\Test-*.ps1` | PowerShell 7 (job "Tests in PowerShell 7") |
| Tool tests | `tools\Test-SelfXPackageWizard.ps1`, `Test-SelfXNuGetConfig.ps1`, `Test-SelfXAppLockerRules.ps1`, `Test-SelfXAsrEvents.ps1`, `Test-SelfXRelease.ps1`, `Test-SelfXWizardGui.ps1`, `Test-SelfXHealthDetection.ps1` | PowerShell 7 and Windows PowerShell 5.1 |
| Documentation images | `tools\Test-SelfXDocImages.ps1` (every image in `docs\` is linked, every image link points to a file, alt text, names `selfx-<motif>-de.png` and `-en.png`, German pages link German images) | PowerShell 7 (job "Tests in PowerShell 7") |
| Documentation links | `tools\Test-SelfXDocLinks.ps1` (every link between the Markdown files points to an existing file, exact case, and to an existing heading or `<a id>` anchor) | PowerShell 7 (job "Tests in PowerShell 7") |
| Windows PowerShell 5.1 set (the CI expects exactly sixteen) | `Test-Compat51.ps1`, `Test-Detection.ps1`, `Test-DotNetRuntime.ps1`, `Test-ExitCodes.ps1`, `Test-FileManifest.ps1`, `Test-InstallBinaries.ps1`, `Test-InstallConfigOnly.ps1`, `Test-ProductName.ps1`, `Test-Uninstall.ps1` and the seven tool tests; then `Test-InstallBinaries.ps1`, `Test-InstallConfigOnly.ps1`, `Test-Uninstall.ps1`, `Test-FileManifest.ps1` and `Test-Detection.ps1` once more in Windows PowerShell 5.1 started from PowerShell 7 with `Start-Process` (module path of PowerShell 7) | job "Tests in Windows PowerShell 5.1" |
| Signing | `tools\Test-SelfXSigning.ps1` | both editions (job "Signing library") |
| Build | `tools\Build-SelfXBinaries.ps1` twice, SBOM, `Test-InstallBinaries.ps1`, `Test-SafeDelete.ps1` and `Test-DotNetRuntime.ps1` with the built `Bin` (`SELFX_REQUIRE_BIN=1`), DLL load, service in console mode with the installed runtime | job "Build with .NET 10" |
| Real installation | `.github\scripts\Test-RuntimeOnRunner.ps1` (refuses every computer that is no GitHub-hosted runner): install, update from 3.1.2, way back, restart for a newer patch, uninstall, each with and without .NET | job "Install, update and remove with and without .NET" |
| Script analysis | PSScriptAnalyzer 1.23.0 on `SelfX Service`, `tools` and `.github\scripts` with `.github\PSScriptAnalyzerSettings.psd1`; zero findings | job "PSScriptAnalyzer (security rules)" |

`tools\Test-SelfXNetworkMeasure.ps1` and `tools\Test-SelfXTicketRouting.ps1` are check tools for administrators,
not CI tests.

Run locally (each test in its own process, so mocks of one test cannot affect the next):

```powershell
$tests = @(Get-ChildItem '.\SelfX Service' -Filter 'Test-*.ps1') +
         @(Get-Item .\tools\Test-SelfXPackageWizard.ps1, .\tools\Test-SelfXNuGetConfig.ps1, .\tools\Test-SelfXAppLockerRules.ps1, .\tools\Test-SelfXAsrEvents.ps1, .\tools\Test-SelfXRelease.ps1, .\tools\Test-SelfXWizardGui.ps1, .\tools\Test-SelfXHealthDetection.ps1, .\tools\Test-SelfXDocImages.ps1, .\tools\Test-SelfXDocLinks.ps1)
foreach ($t in $tests) { pwsh -NoProfile -ExecutionPolicy Bypass -File $t.FullName; if ($LASTEXITCODE -ne 0) { Write-Warning "$($t.Name) failed" } }
```

Rules for tests:
- A test changes nothing on the device. Every command that changes the system is **mocked**: services, registry
  (use a test key below `HKCU`), ACLs, processes, restart, Windows Update, Defender, Outlook, event log, network.
  Work in a temporary folder. The pipe test starts only the pipe listener under a test pipe name.
- A change to the system infrastructure (service, pipe, installer, uninstaller, trust check, file lists) comes
  with tests in the matching file, including **negative** tests: invalid XML, manipulated paths, links, missing
  files, missing rights, oversized or slow requests, wrong signer.
- Test certificates only as the existing helpers do it (`tools\SelfXTestCertificate.ps1`); adding a root
  certificate needs GitHub Actions or `SELFX_TEST_ALLOW_ROOT_IMPORT=1`.
- When a test file is added to the Windows PowerShell 5.1 set, update the list and the expected count in
  `service-ci.yml`.
- Tests of the Windows PowerShell 5.1 set also run in Windows PowerShell 5.1 with the module path of PowerShell 7: they use no
  `Get-FileHash` (use `Get-SelfXFileSha256`) and load `Microsoft.PowerShell.Security` only through `Import-SelfXSecurityModule`.
  Only the comparison with `Get-FileHash` and `tools\SelfXPackage.Common.ps1` (build machine) load `Microsoft.PowerShell.Utility`,
  from the fixed folder `$PSHOME\Modules`.
- Tests that cannot run locally (Autopilot, Intune, a second signed-in user, AppLocker / WDAC enforcement) go
  into the pull request as a manual test list. Say plainly what was not tried on a device.

## 6. Style and conventions

- **Language:** code, comments, identifiers, commit messages and pull requests in English. Documentation in
  English **and** German, English leading: `README.md` / `README.de.md`, `docs\*.md` / `docs\de\*.md`. Note the
  older naming of three pairs: `CHANGELOG.en.md`, `SECURITY.en.md`, `NOTICE.en.md` and
  `SelfX Service\README.en.md` are English, the files without `.en` are German. Change both files of a pair in
  the same pull request.
- **Writing:** plain, short sentences for administrators and users; no marketing. User-facing texts must be
  understandable without IT knowledge.
- **Product name:** the display name is **SelfX Service**. In each page (README, doc, window text) the first mention
  says `SelfX Service`; after that `SelfX` is allowed. Technical names never change: service `SelfXService`,
  pipe, folders, registry keys, event log, files, functions. The exceptions are the pipe name while another process holds
  `SelfX.Service` and the data folder while another account holds `%ProgramData%\SelfXService`: then the fallback names of 3.3 are used
  (the fixed names stay the normal names). The folders are
  `%ProgramFiles%\SelfXService` and `%ProgramData%\SelfXService`; until 3.1.2 they were called `SelfX`. Another program may use a folder with
  the former name: code touches there only what `Test-SelfXFormerProgram` and `Test-SelfXPrivateData` prove. `LICENSE.md` stays untouched, `NOTICE*` keeps the
  names of the origin. The old default name (until 3.1.0) appears only in the changelogs and in the cleanup
  constant of `Install.ps1` and `Uninstall.ps1` (`Test-ProductName.ps1` checks that).
- **Changelog:** new entries go into the section of the next version in both changelog files (3.2.1 is
  released; the first change after it opens `<next version> (unreleased)` at the top of both files, German `(unveröffentlicht)`), sorted into its topics: what
  changed, changed behaviour, and what was not tried on a device, in plain language. Facts only; no file versions
  (they are in the file headers).
- **Public texts** (commits, pull requests, issues, code, docs): no personal data, no names of persons, no
  internal host names, addresses or tenant names, and no "decided by ..." reasoning; describe what changed and
  how it works.
- **Placeholders stay placeholders:** `Sources\Branding\company_logo.png`, `example.com` addresses and the sample
  company "Contoso" are the delivered configuration. Never replace them with real company data in the
  repository; real values enter through the package wizard on a copy in `build\`. Default images (`logo.png`,
  `Repair.ico`, `icon_systray.ico`) are code and are not replaced in place with company images. `Repair.ico` and
  `icon_systray.ico` are made by `tools\New-SelfXDefaultIcon.ps1` (`Test-DefaultIcon.ps1` checks the bytes); change them only
  through that tool.
- **PowerShell:** follow the file you edit (tabs or spaces as found, `$ErrorActionPreference = 'Stop'`,
  `-LiteralPath`, explicit error handling, no silent `catch {}`). Files that must run in Windows PowerShell 5.1
  use no PowerShell 7 syntax (`Test-Compat51.ps1` checks this); a script with non-ASCII characters needs a UTF-8
  byte order mark. Style rules of PSScriptAnalyzer are deliberately not enforced; do not reformat files.
- **C#:** one source per program, a file or a folder: the file `Service\<name>.cs`, or, when one file grows too large, the folder
  `Service\<name>\` with one partial class split by task (now only the service, `Service\SelfXService\`). Every `.cs` file of that
  folder is built into the program and listed in `SelfX.Binaries.json`; the folder holds nothing else (`Install.ps1` refuses a sub
  folder, a link or another file there). No new project or package without need, constants for every limit,
  comments say why.
- **Scope:** change as little as possible. No drive-by refactoring, no new framework, no telemetry.
- **Screenshots** in `docs\images` show sample data only. Do not replace them unless asked.
