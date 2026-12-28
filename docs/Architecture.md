# Architecture: code, configuration and trust

**English** | [Deutsch](de/Architecture.md)

This document describes how the files of **SelfX Service** are divided into classes, which lists
record them, how a device decides to trust them and where the limits of that trust are. It is
written for administrators and reviewers.

> **Status.** Sections marked **Today** describe what is implemented: the files are divided into
> the lists `SelfX.Code.json` and `SelfX.Config.json` (see
> [Installation](Installation.md#the-file-lists-selfxcodejson-and-selfxconfigjson)). Sections
> marked **Target** describe the planned structure with two trust modes. The version is in the code
> list and the folders `App` and `Config` separate the files on the device (both **Today**). It is introduced in several steps; until then the behavior
> described as **Today** applies.

## Contents

1. [Overview](#overview)
2. [The three file classes](#the-three-file-classes)
3. [Assignment of every file](#assignment-of-every-file)
4. [The two lists](#the-two-lists)
5. [Trust modes: hash and signature](#trust-modes-hash-and-signature)
6. [The trust anchor](#the-trust-anchor)
7. [The signing library](#the-signing-library)
8. [The limit: local administrator](#the-limit-local-administrator)
9. [Who checks what](#who-checks-what)
10. [Pipe protocol](#pipe-protocol)
11. [User interface](#user-interface)
12. [Files whose class is open](#files-whose-class-is-open)
13. [Folder layout](#folder-layout)

## Overview

- Every file of the package belongs to **exactly one class**: *code*, *configuration* or
  *company code*.
- **Code** is built by the project and is the same for every company. **Configuration** is set by
  the administrator of the company and can change at any time. **Company code** is a script that
  the company adds itself.
- Two lists record the files: `SelfX.Code.json` (code) and `SelfX.Config.json` (configuration and
  company code). A new logo or a new support number changes only the second list.
- Two trust modes decide how the lists are proven: **hash** (no certificate needed) and
  **signature** (Authenticode, recommended when the company has a code signing certificate).
- The **trust anchor** (which signers are allowed) is not part of the package. It comes from the
  Intune command line.
- The checks protect against accidents and against changes by normal users. They do not protect
  against a **local administrator** (see [The limit](#the-limit-local-administrator)).

## The three file classes

| Class | Content | Changed by | Changes | Recorded in |
|---|---|---|---|---|
| **Code** | `SelfXService.exe`, `SelfX.exe`, all DLLs, all `*.ps1` of the project (`Install.ps1`, `Uninstall.ps1`, `Sources\*.ps1`, `Scripts_to_run`, `HealthChecks`), the bundled language files, the default images | the project (release) | with a program update (a .NET security update needs none) | `SelfX.Code.json` |
| **Configuration** | `Tool_Config.xml`, `Issues_List.xml`, `Health_Config.xml`, `Ticket_Config.xml`, `Network_Test_Config.xml`, `Branding\*`, text overrides | the administrator of the company (package wizard) | at any time, without a new release | `SelfX.Config.json` |
| **Company code** | own scripts in `Scripts_to_run` or `HealthChecks` that the catalog or `Health_Config.xml` names | the administrator of the company | rarely | `SelfX.Config.json`, verified like code |

Rules (**Target**):

1. A file belongs to exactly one class.
2. The assignment is defined in **one place** (function `Get-SelfXFileClass` in
   `tools\SelfXPackage.Common.ps1`). Package build, `Install.ps1`, tests and the service apply the
   same rule.
3. A file that no rule knows is an **error** (fail closed), not a default class.
4. Configuration contains no executable code. It only selects which listed script runs. The
   service starts a script as SYSTEM only when `Issues_List.xml` (`Context="System"`) or
   `Health_Config.xml` names it and the file is listed and unchanged.

Consequence: changing the logo, an address or the catalog changes only configuration files. The
code list stays byte-identical, and so do the AppLocker and App Control rules that are based on it.

<a id="exception-policies"></a>
### Exception: policies

The rule "configuration is only in `Config`" has one named exception: the policy key `HKLM\SOFTWARE\Policies\SelfX`,
written by a group policy or Intune ([Policies](Policies.md)). It comes before the files. Why this is safe:

- **Values are data.** The key holds only settings of a fixed list (`$Script:SelfXPolicyDefinitions` in
  `Sources\SelfXPolicy.ps1`, the same list as `tools\Policy\SelfX.admx`). Each value is checked like the value of the file;
  an invalid or unknown value is dropped. A policy never names a script, a path, a picture, code or a catalogue entry. It can only
  block actions (also for administrators, `R35`) and set a terminal server setting, `Support_Agent`, `SystemInfo_Drive_Paths` and `Network_Drives` only to `Off`.
- **Same protection as the trust anchor.** The service, the window and the status icon use the key only when SYSTEM and
  Administrators are the only accounts that own it or may change it (`IsKeyProtected` in the service, `Get-SelfXPolicyKeyProblem`
  in PowerShell); the sub key `BlockedActions` too. Otherwise no policy applies and the service writes event 4019.
- **What the service reads.** `BlockedActions`, `Log_Retention_Days`, `EventLog_CallerSid`, `Health_Inventory`,
  `TerminalServer_Health` (only `Off`) and `DebugUntilUtc` (72 hours from the first time it sees the value,
  `Cache\Policy.debug.txt`). The window and the status icon write the other values into the loaded configuration document, in
  memory only; the files on the disk stay as the package delivered them.
- **No new path for a normal user.** Writing the key needs administrator rights, which is outside the protection of SelfX
  anyway ([The limit](#the-limit-local-administrator)).

## Assignment of every file

The tables show the package **SelfX Service** as it is built today by
`tools\New-SelfXIntuneWin.ps1`; the rule that gives every file its class is the function
`Get-SelfXFileClass` in `tools\SelfXPackage.Common.ps1`. Paths are relative to the
folder `SelfX Service` of the repository. "Installed as" is the path in the code folder
(`%ProgramFiles%\SelfXService\App`); files of the class configuration are installed into
`%ProgramFiles%\SelfXService\Config` with the same relative name (see [Folder layout](#folder-layout)).

**Today**, the two lists together contain: every file below `Sources` (105 files), `Uninstall.ps1`, the
nine licence texts of `App\Licenses` (as `Licenses/<name>`), `Bin\Audio\SelfXAudio.dll` (as `Audio/SelfXAudio.dll`),
`Bin\Disturb\SelfXDisturb.dll` (as `Disturb/SelfXDisturb.dll`), `Bin\Native\SelfXNative.dll` (as `Native/SelfXNative.dll`), `Bin\Search\SelfXSearch.dll` (as `Search/SelfXSearch.dll`) and the programs `SelfXService.exe` and `SelfX.exe` from `Bin`. Files named `Test-*.ps1` and the
folder `Service\Projects` are removed from the staging folder before packaging and are not
shipped.

### Programs and libraries (built by `tools\Build-SelfXBinaries.ps1`)

| Package path | Installed as | Class |
|---|---|---|
| `Bin\SelfXService.exe` | `SelfXService.exe` | Code |
| `Bin\SelfX.exe` | `SelfX.exe` | Code |

| `Bin\Audio\SelfXAudio.dll` | `Audio/SelfXAudio.dll` | Code |
| `Bin\Disturb\SelfXDisturb.dll` | `Disturb/SelfXDisturb.dll` | Code |
| `Bin\Native\SelfXNative.dll` | `Native/SelfXNative.dll` | Code |
| `Bin\Search\SelfXSearch.dll` | `Search/SelfXSearch.dll` | Code |

Every library folder holds exactly the one library built from this repository; the build stops when the publish output has
another DLL. There is no folder `Bin\WinRT` any more: `Install.ps1` and the package tools refuse a package that has one.

### Licence texts (folder `App\Licenses`)

| Source | Installed as | Class |
|---|---|---|
| `Bin\Licenses\dotnet-runtime.LICENSE.TXT`, `dotnet-runtime.THIRD-PARTY-NOTICES.TXT` (licence and notices of the .NET runtime, copied by the build from the package of the native starter `Microsoft.NETCore.App.Host.win-x64`) | `Licenses/<name>` | Code |
| `Bin\Licenses\dotnet-library.LICENSE.txt` (Microsoft .NET Library License of the native starter inside the programs, copied by the build from `tools\Licenses`) | `Licenses/<name>` | Code |
| `Bin\Licenses\System.Diagnostics.EventLog.LICENSE.txt`, `System.ServiceProcess.ServiceController.LICENSE.txt` (written by the build: id, version, licence and copyright of the nuspec, then the MIT text of the .NET runtime) | `Licenses/<name>` | Code |
| `LICENSE.md`, `NOTICE.md`, `NOTICE.en.md`, `THIRD-PARTY-NOTICES.txt` of the repository root | `Licenses/<name>` | Code |

`Bin\SelfX.Binaries.json` lists the texts of `Bin\Licenses` with their SHA256 (`Licenses`). The packaging checks them, moves them
with the three files of the repository root into `Licenses` and removes `Bin\Licenses` (`Add-SelfXLicenseFolder`). The names are a
fixed list (`$script:SelfXLicenseFileNames`); a new package in a lock file stops the packaging until its text is added there.
The payload archive must hold all of them in `App/Licenses` (the release build stops otherwise), and the package wizard refuses a
payload whose `SelfX.Code.json` does not list every one. The configuration package carries the same texts in `Licenses` at its top
(`Convert-SelfXPackageToConfigOnly`); `Install.ps1 -ConfigOnly` accepts only these names there and installs nothing from that folder.
A new licence text also needs its name in the list of `Test-SelfXConfigPackageLayout` in `Install.ps1` (`Test-SelfXPackageWizard.ps1`
compares both lists).

### Folder `Sources` (installed unchanged into the installation folder)

| Package path | Class |
|---|---|
| `Sources\Branding.ps1`, `CopilotClipboard.ps1`, `CopilotFacts.ps1`, `CopilotPrompt.ps1`, `HealthStatus.ps1`, `Localization.ps1`, `SelfXAudio.ps1`, `SelfXDefender.ps1`, `SelfXDeviceSecurity.ps1`, `SelfXDisturb.ps1`, `SelfXEnvironment.ps1`, `SelfXFlow.ps1`, `SelfXLog.ps1`, `SelfXNative.ps1`, `SelfXNetwork.ps1`, `SelfXOffice.ps1`, `SelfXOwnRuns.ps1`, `SelfXPaths.ps1`, `SelfXPolicy.ps1`, `SelfXPrivacy.ps1`, `SelfXSearch.ps1`, `SelfXServiceClient.ps1`, `SelfXWindows.ps1`, `SelfX_Tray.ps1`, `Self_X.ps1`, `SessionReport.ps1`, `SupportLinks.ps1`, `SupportReport.ps1`, `SystemInfo.ps1`, `TicketMail.ps1`, `TicketSend.ps1` (31 files) | Code |
| `Sources\Tool_Config.xml` | Configuration |
| `Sources\Issues_List.xml` (action catalog) | Configuration |
| `Sources\Health_Config.xml` | Configuration |
| `Sources\Ticket_Config.xml` | Configuration |
| `Sources\Network_Test_Config.xml` | Configuration |
| `Sources\Branding\company_logo.png` (placeholder, replaced by the wizard with the company logo) | Configuration |
| `Sources\Languages\ar.xml`, `bn.xml`, `de.xml`, `en.xml`, `es.xml`, `fa.xml`, `fr.xml`, `hi.xml`, `id.xml`, `it.xml`, `ja.xml`, `ko.xml`, `nl.xml`, `pl.xml`, `pt.xml`, `ru.xml`, `sw.xml`, `th.xml`, `tr.xml`, `uk.xml`, `ur.xml`, `vi.xml`, `zh-Hans.xml`, `zh-Hant.xml` (24 files) | Code |
| `Sources\HealthChecks\Check-Compliance.ps1` | Code. Its `$Require` settings are to move into configuration (**Target**); until then an edited copy no longer matches the code list |
| `Sources\Repair.ico`, `Sources\icon_systray.ico`, `Sources\logo.png` | Code (default images). `Repair.ico` and `icon_systray.ico` (the same file: pink tile with a white wrench, 16 to 256 pixels) are made by `tools\New-SelfXDefaultIcon.ps1`; `Test-DefaultIcon.ps1` checks that they equal its output. Company images belong in `Sources\Branding\`; replacing a default image with a company image in place is not supported |
| `Sources\SelfX_Styles.xaml` (accents Pink and Blue, colors and shapes of the status icon; loaded by `Branding.ps1` from the fixed path next to it) | Code. A file of the same name below `Branding` is configuration and is never loaded |
| `Sources\Scripts_to_run\Collect-DeviceLogs.ps1`, `SelfX_Account_RepairSignIn.ps1`, `SelfX_Apps_RetryInstall.ps1`, `SelfX_Audio_Restore.ps1`, `SelfX_Browser_ClearChromeCache.ps1`, `SelfX_Browser_ClearEdgeCache.ps1`, `SelfX_Browser_ClearFirefoxCache.ps1`, `SelfX_Citrix_RestartWorkspace.ps1`, `SelfX_Defender_QuickScan.ps1`, `SelfX_Defender_UpdateSignature.ps1`, `SelfX_Device_AirePlaneMode.ps1`, `SelfX_Device_BringWindowsBack.ps1`, `SelfX_Device_ClearCache.ps1`, `SelfX_Device_CollectLogs.ps1`, `SelfX_Device_CollectSessionLogs.ps1`, `SelfX_Device_DeviceSlow.ps1`, `SelfX_Device_FreeSpace.ps1`, `SelfX_Device_FreeSpaceUser.ps1`, `SelfX_Device_GpUpdate.ps1`, `SelfX_Device_Restart.ps1`, `SelfX_Device_SyncTime.ps1`, `SelfX_Excel_NewInstance.ps1`, `SelfX_Excel_Reboot.ps1`, `SelfX_Intune_RestartService.ps1`, `SelfX_Keyboard_ResetLayout.ps1`, `SelfX_Office_ResetLicence.ps1`, `SelfX_OneDrive_CHKDSK.ps1`, `SelfX_OneDrive_Reboot.ps1`, `SelfX_OneDrive_Reset.ps1`, `SelfX_OneDrive_Run.ps1`, `SelfX_Outlook_CleanAutoComplete.ps1`, `SelfX_Outlook_Reboot.ps1`, `SelfX_Outlook_TeamsAddIn.ps1`, `SelfX_Poste_WSReset.ps1`, `SelfX_Printer_ClearQueue.ps1`, `SelfX_Search_ResetIndex.ps1`, `SelfX_Teams_Reboot.ps1`, `SelfX_Teams_ResetCache.ps1`, `SelfX_Word_Reboot.ps1` (38 files) | Code |

The 105 files of `Sources` are: 31 + 5 + 1 + 24 + 1 + 3 + 1 + 39 from the rows above.

### Other files of the package

| Package path | Installed | Class |
|---|---|---|
| `Uninstall.ps1` | yes, listed | Code |
| `Install.ps1` | no | Code, not listed, **open** (item 1) |
| `Detection.ps1` | no (uploaded to Intune separately) | Code template, not listed, **open** (item 1) |
| `README.md`, `README.en.md` | no | not code, not listed, **open** (item 1) |
| `Service\SelfXService\*.cs`, `Service\SelfXLauncher.cs`, `SelfXSessionStarter.cs`, `SelfXAudio.cs`, `SelfXDisturb.cs`, `SelfXNative.cs`, `SelfXSearch.cs` | no | Code (sources of the programs), not listed, **open** (item 1) |
| `Bin\SelfXSessionStarter.dll` | no (loaded by `Install.ps1` only) | Code, not listed, **open** (item 1) |
| `Bin\SelfX.Binaries.json` | no | build record of the programs, not listed, **open** (item 1) |
| `SelfX.Code.json`, `SelfX.Config.json` | yes (written at build) | the two lists themselves; they list every other installed file, not themselves |

## The two lists

### Today: `SelfX.Code.json` and `SelfX.Config.json`

Each list is a JSON object with `ManifestVersion` (1) and `Files`; `SelfX.Code.json` also has
`ToolVersion`, `SelfX.Config.json` also has `ConfigRevision` (UTC time of the packaging run). The code list has no build time, so the same
code always gives the same bytes. `Files` maps the
relative name of each file (forward slashes) to its SHA256. A name consists of letters, digits,
`_`, space, `.`, `(`, `)` and `-`, and every segment starts with a letter, digit or `_`; a segment
is never `.` or `..`.
The package build writes both lists, `Install.ps1` copies them into the installation folder, and
their two digests are embedded in the `Detection.ps1` that is uploaded to Intune.

**Which list a file belongs to.** `Get-SelfXFileClass` knows the files of the project by name.
Configuration are the five settings files, everything below `Branding`, and every other script in
`Scripts_to_run` and `HealthChecks` or language file in `Languages` that is not on the list of
the project (own actions, own checks, an own language) and every `Texts\<culture>.xml` (text
override, see [Configuration](Configuration.md#change-single-texts-text-overrides)). Every file that no rule knows stops the
build (fail closed). `Install.ps1` and the service do not know the list of names; they check
only that no file is in both lists or in none, that the code list holds no settings file or file
of `Branding`, and that the configuration list holds nothing but settings files, `Branding`
files, own scripts, own language files and `Texts\<culture>.xml`; nothing below `Texts` may be in
the code list. So no program, library, `Uninstall.ps1` or script of
the project can be moved into the list that carries the files of the company. The test
`Test-FileManifest.ps1` keeps the list of names equal to the files of the repository: a new file
of the project has to be added to `$script:SelfXCodeFileNames`, otherwise the test fails.

**The configuration package.** `Install.ps1 -ConfigOnly` installs a package with only `Install.ps1`, `Config`, `Detection.ps1` and `Licenses` (the detection script and the licence texts are neither run nor installed; `Licenses` may hold only files with the names of the licence texts). Its `SelfX.Config.json` has `MinCodeVersion`, the code version that the configuration is made for. The mode takes the trust mode from the anchor of the device (never from the package or the command line), runs the same checks as the full installation for `Config`, refuses when the installed code is older than `MinCodeVersion` or when settings that only the full installation applies differ, and exchanges the folder `Config` by renaming with a way back. Service, programs and anchor are not touched. Its `Detection.ps1` has `$PackageKind = 'ConfigOnly'` and compares only the configuration digest; the detection script of the full package of such a setup has `FullWithoutConfig`. Usage: [Installation](Installation.md#second-intune-package-the-configuration-only).

**Digest of a list:** SHA256 over the lines `<name>=<SHA256 in upper case>`, sorted by name
(ordinal), joined by LF, UTF-8 without BOM. `Detection.ps1` and the build use the same function.

### Target: `SelfX.Code.json` and `SelfX.Config.json`

| | `SelfX.Code.json` | `SelfX.Config.json` |
|---|---|---|
| Lists | all files of class *code* | all files of class *configuration* and *company code* |
| Fields | `ManifestVersion`, `ToolVersion`, `Files` (no build time, so the file is reproducible) | `ManifestVersion`, `ConfigRevision` (UTC time of the wizard run), `MinCodeVersion` (only in a package that replaces the configuration alone), `Files` |
| `Files` | relative name → SHA256, same name rules as today | same |
| Written by | the release build (GitHub Actions); identical for every company | the package wizard, automatically; nobody edits it by hand |
| Changes when | the code changes | the configuration changes |
| Signature mode | rewritten by the wizard after the company has signed the code files | additionally covered by the signed catalog `SelfX.Config.cat` |

- Every file is in **exactly one** list. A file in both lists, or in none, is an error.
- `Install.ps1` contains no hash. It reads both lists, checks the package before it changes
  anything and checks the installed folder after copying.
- The service reads both lists and checks them before every start.
- `Detection.ps1` receives two values from the wizard: the code version and the digest of the
  configuration list. A new logo changes only the second value.
- `SelfX.Binaries.json` stays. It binds the programs to the C# sources they were built from: for the service every `.cs` file
  of the folder `Service\SelfXService` (one class in several files). `Install.ps1` refuses a package with a changed, missing or
  additional file in that folder, a sub folder or a link there.
- The version of the code is `ToolVersion` in `SelfX.Code.json`. The build fills it from the file
  `SelfX Service\Version.txt` (one line). `Detection.ps1`, `Install.ps1`, the window, the release
  workflow and the package build read the version from there; `Tool_Config.xml` does not carry it
  any more (an old `Tool_Version` element is ignored). The configuration has its own marker,
  `ConfigRevision` in `SelfX.Config.json`, which is not part of the digest that `Detection.ps1`
  compares. A new version changes no configuration file and a changed configuration does not
  change the version.

## Trust modes: hash and signature

The wizard lets the administrator choose the mode (**Target**).

| | Mode **Hash** (no certificate) | Mode **Signature** (recommended with a certificate) |
|---|---|---|
| Code | `SelfX.Code.json` from the release, unchanged | Authenticode signature in every `.exe`, `.dll` and `.ps1`, and the signed catalog `SelfX.Code.cat` for everything outside `Config` (it also covers `SelfX.Code.json`, the language files and the images, which cannot carry an embedded signature); `Install.ps1` checks signature and signer today, the service in a later version |
| Configuration | `SelfX.Config.json` written by the wizard | additionally the signed catalog `SelfX.Config.cat` (XML and PNG files cannot carry an embedded signature) |
| AppLocker / App Control | hash rules, generated by the wizard | **one** publisher rule or signer rule; it stays the same for all versions |
| Work per update | automatic, but new rules have to be distributed | none |
| Proves | the package was not changed after it was built | the package comes from an allowed signer |

A hash proves integrity, not origin: anyone who can write the list can write matching hashes. A
signature binds the files to a signer that the device accepts.

Why a catalog (`.cat`) and not a separate signature file: `New-FileCatalog` and `Test-FileCatalog`
exist in Windows PowerShell 5.1 and in PowerShell 7, a catalog can be signed with any Authenticode
tool (certificate store, PFX file, smart card or HSM, Azure Artifact Signing), and Windows checks
it with the same function (`WinVerifyTrust`) as programs.

## The trust anchor

The anchor says which signers a device accepts. `Install.ps1` writes it (see the next section); the
service reads it before every start (see "The mode signature in the service").

- It is **not** taken from the package, because a package that carries its own anchor only proves
  itself. It comes from the Intune command line:
  `Install.ps1 -TrustedSigner <thumbprint>[,<thumbprint>]` (SHA1 thumbprints, 40 hexadecimal
  characters; anything else stops the installation). The wizard writes the line for copying.
- `Install.ps1` stores the anchor in `HKLM\SOFTWARE\SelfX\Trust`: `Mode` (`Hash` or `Signature`)
  and `Signers` (`REG_MULTI_SZ`). SYSTEM (`S-1-5-18`) and Administrators (`S-1-5-32-544`) have full
  control, users can only read. The service reads the anchor from there and starts nothing when
  non-administrators can write the key.
- It is a **list** of signers, not one thumbprint: a new certificate can be allowed before the
  switch, so a renewal does not stop the rollout.
- A signature counts only when its status is `Valid` (the certificate chain is trusted on the
  device) **and** the thumbprint of the signer is in the list. "Any valid signature" is not enough.
- Without `-TrustedSigner` the hash mode applies, as today. Changing from signature back to hash
  during an update needs the explicit switch `-AllowHashMode`.
- A time stamp (RFC 3161) keeps a signature valid after the certificate expires. The wizard asks
  for a time stamp server; offline networks can use an internal one.
- An invalid signature or a signer that is not in the list is a hard stop **before** anything on
  the device changes. This also holds during Autopilot.

### The mode signature in `Install.ps1`

`Install.ps1 -TrustedSigner <thumbprint>[,<thumbprint>]` installs in the mode signature. Before anything
on the device is changed (also before the data folder is prepared) it checks the whole package:

1. No link (junction, symbolic link) is in the package.
2. Every `.exe`, `.dll`, `.ps1`, `.psm1` and `.psd1` of the package has an Authenticode signature with
   the status `Valid` of a signer of the list. This includes `Install.ps1` itself and libraries of other
   publishers in `Bin` (for example `Microsoft.Windows.SDK.NET.dll`): the company signs them too.
   The only exception is `Detection.ps1` at the top of the package (exactly this path, no name or
   extension rule): `Install.ps1` never runs it and does not install it, and Intune gets the
   detection script as a separate upload (the package wizard signs that copy). It stays covered by
   `SelfX.Code.cat` (step 4). A `Detection.ps1` in another folder must be signed like every script.
3. `Config\SelfX.Config.cat` is signed by a signer of the list, uses SHA256 and matches the folder
   `Config` exactly (no changed, missing or added file).
4. `SelfX.Code.cat` at the top of the package is signed by a signer of the list, uses SHA256 and matches
   everything else in the package exactly: `App` (with `SelfX.Code.json`, the language files and the
   images), `Bin` (with `SelfX.Binaries.json`), the sources in `Service` and the scripts at the top. So
   no file of the package is without a signature of an allowed signer, and an older signed script cannot
   be put into the package together with a rewritten `SelfX.Code.json`.

Then the checks of the mode hash follow unchanged (`SelfX.Binaries.json`, `SelfX.Code.json`,
`SelfX.Config.json`), and after the copy the installed lists must be byte for byte the lists that the
catalogs covered, and the installed catalogs byte for byte the checked catalogs. Any difference stops the
installation.

| Topic | Behaviour |
|---|---|
| List of signers | SHA1 thumbprints of 40 hexadecimal characters, separated by commas, at most 10. An empty entry, another character or a given but empty parameter stops the installation; it never means "everything is allowed". Parameters are bound by name only. |
| Anchor | Written after the installed files were checked and before the service is registered: `Mode` (`REG_SZ`) and, in the mode signature, `Signers` (`REG_MULTI_SZ`); in the mode hash `Signers` is removed. Owner Administrators, rights not inherited, all accounts by SID. The anchor is read back and its rights are checked. |
| Downgrade | When the anchor on the device says `Signature` (or cannot be understood) and `-TrustedSigner` is missing, the installation stops. The explicit switch `-AllowHashMode` allows the change to the mode hash. `-AllowHashMode` together with `-TrustedSigner` is an error. |
| Signed package without `-TrustedSigner` | Refused (the catalog in `Config` is in no list), with a hint to the parameter. |
| Catalogs on the device | In the mode signature both catalogs are installed next to their lists: `SelfX.Code.cat` (top of the package) into `App`, `Config\SelfX.Config.cat` into `Config`. The service checks the lists against them before every start. In the mode hash no catalog is installed. |
| `Detection.ps1` | The anchor must exist with `Mode` = `Hash` or `Signature`; the mode itself is not judged. An installation without the anchor is not detected and is installed again. |
| `Uninstall.ps1` | Removes `HKLM\SOFTWARE\SelfX\Trust` (and `HKLM\SOFTWARE\SelfX\Diagnostics`, the key of the [debug mode](#debug-mode-service), and `HKLM\SOFTWARE\SelfX\Service`, the key of the [pipe name](#pipe-protocol)). |
| Message of a refusal | The signature check runs before the log folder is prepared, so its message is not in `Install.log`. It is written to the error stream; run the install command in an elevated console to read it. |

**Revocation.** `Install.ps1` uses the check of Windows (`Get-AuthenticodeSignature`). The address of the
revocation list is part of the certificate (CRL distribution point) and is set by the certification
authority; SelfX cannot change it. With the default setting of Windows a revocation list that cannot be
reached does not make a signature invalid, but Windows may wait for the address. For devices outside
the company network the certification authority should publish the list at an HTTP address that is
reachable from the internet and name it first in the certificate. `tools\Measure-SelfXRevocationDelay.ps1`
measures the waiting time on a device (certificate without address, address with an unknown host name,
address that does not answer). A compromised certificate can also be removed from `-TrustedSigner`; that
does not depend on the revocation list.

**Not done by the package tools yet:** signing the files, writing `SelfX.Code.json` and
`SelfX.Binaries.json` again after signing (a signature changes the hash of a file) and creating the two
catalogs. `SelfX.Code.cat` is created from the package before the folder `Config` is added.

### The mode signature in the service

Before **every** start of a script (action, health check, background check) `SelfXService.exe` reads the
anchor `HKLM\SOFTWARE\SelfX\Trust` (64-bit view of the registry).

| Anchor | Behaviour of the service |
|---|---|
| The key is missing; `Mode` is not the text `Hash` or `Signature`; in the mode signature `Signers` is missing or is not a list of 1 to 10 SHA1 thumbprints | Nothing is started, event 4006. |
| The key is owned by an identity other than SYSTEM (`S-1-5-18`) or Administrators (`S-1-5-32-544`), or another identity may set a value, create a sub key or a link, delete the key, change its rights or take ownership | Nothing is started, event 4006. |
| `Mode` = `Hash` | The file check with both lists as before (event 4005, `Service_FileCheck`). A catalog in `App` or `Config` is then a file without an entry. |
| `Mode` = `Signature` | The signature check described here (event 4007). |

In the mode signature the service does this before every start:

1. It opens the two lists, the two catalogs (`App\SelfX.Code.cat`, `Config\SelfX.Config.cat`) and every
   listed file **once**: other processes can read the file, but nobody can write, replace, rename or
   delete it while the handle is open. The SHA256 and the signature are read from these handles, and the
   handles stay open until the started script has ended. So the content that was checked is the content
   that PowerShell reads; there is no second look at a file by its path that could find other content.
2. `SelfX.Code.json` must be a member of the signed catalog `SelfX.Code.cat`, `SelfX.Config.json` a member
   of the signed catalog `SelfX.Config.cat`. The names in `SelfX.Code.cat` are paths of the package
   (`App\...`, `Bin\...`), so the list is found by its hash; the list then binds every installed name
   to its SHA256.
3. The file check with both lists, as in the mode hash: every listed file with its SHA256, no file
   without an entry, no link.
4. Every listed `.ps1`, `.psm1`, `.psd1` and `.dll` must carry an embedded Authenticode signature: the
   script that is started, the scripts it loads, the libraries, and the own scripts of the company in
   `Config`.
5. Every settings file in `Config` (`Issues_List.xml`, `Health_Config.xml`, `Tool_Config.xml`,
   `Ticket_Config.xml`, `Network_Test_Config.xml`) must be a member of `SelfX.Config.cat`.

A signature counts when Windows accepts it (`WinVerifyTrust`: content unchanged, certificate chain
trusted on the device, not expired without a time stamp, not known as revoked) **and** the thumbprint
of the signer is in `Signers` of the anchor. When step 2, 4 or 5 fails, nothing is started and event
4007 is written, also with `Service_FileCheck` = `Audit`. `Audit` applies only to a difference of step 3
that is not a signature problem (for example a file without an entry), as in the mode hash.

| Topic | Behaviour |
|---|---|
| Revocation | Checked for the certificate chain without the root, from the local cache of Windows only. The service never asks the network for a revocation list, so it does not wait on a device without a network. A certificate that the cache knows as revoked is refused; a revocation list that is not in the cache does not make a signature invalid. `Install.ps1` asks online during the installation (see above). |
| Cache | A positive result is kept for 60 minutes per file. It is used only when the path, the write time, the size and the SHA256 read from the open handle are the same; for a member of a catalog the SHA256 of the catalog belongs to it. The stored value is the thumbprint of the signer: whether this signer is allowed is decided at every start from the anchor. Negative results are never kept. The 60 minutes bound what can change without the file changing (a certificate expires, is revoked or is no longer trusted). |
| Programs | `SelfXService.exe` and `SelfX.exe` are bound by their SHA256 in the signed `SelfX.Code.json`; the service does not check their embedded signature at every start (a replaced service would not check itself). AppLocker or App Control check the signature of programs when they start. |
| PowerShell 7 | `pwsh.exe` is not signed by the company. As before, the service checks before every start that only SYSTEM, Administrators and TrustedInstaller may change it. In every trust mode it then checks the signature of Microsoft, as `Install.ps1` does: a valid embedded signature, a chain that ends in one of the two Microsoft roots and the signer Microsoft Corporation. The file stays open without write and delete sharing until the script has ended. There is no revocation check, so the service works offline. Otherwise nothing starts (R42, event 4003). |
| Order | The service decides from `Issues_List.xml` whether a script is an allowed action and then checks the installation. A changed catalog XML therefore never leads to a start: the check refuses it. |

`tools\Measure-SelfXTrustCheck.ps1` (with the test class `tools\SelfXTrustProbe.cs`) is the experiment
behind this check: it runs the two calls of Windows against known cases (files of Windows, a test signer,
changed and unsigned files, changed, unsigned and missing catalogs) and measures the time per check on a
device.

## The signing library

`tools\SelfXSigning.ps1` holds the functions that sign the files of a package and check signatures. It works in Windows
PowerShell 5.1 and in PowerShell 7, only defines functions and is not part of the package (nothing of it is installed on
a device). `Install.ps1` has its own copy of the check (`Test-SelfXFileSignature`, `Test-SelfXPackageCatalog`;
`Test-InstallBinaries.ps1` checks that both answer alike). The service checks signatures with the functions of Windows directly
(`WinVerifyTrust`, class `SelfXTrust` in `Service\SelfXService\SelfXTrust.cs`), because it checks open handles and must not ask the network.

| Function | Purpose |
|---|---|
| `Get-SelfXSigningCertificate` | finds a certificate in `Cert:\CurrentUser\My` and `Cert:\LocalMachine\My` (also by thumbprint) or opens a PFX file |
| `Set-SelfXCodeSignature` | signs files (SHA256, chain without the root, optional time stamp server) and reads every file back |
| `New-SelfXSignedCatalog` | writes a catalog (`New-FileCatalog`, version 2) of a folder and signs it |
| `Test-SelfXSignature` | a signature counts only when its status is `Valid` **and** the signer is in the list of allowed thumbprints |
| `Test-SelfXSignedCatalog` | the catalog is signed by an allowed signer **and** the folder matches it; names changed, missing and extra files |

Rules of the functions:

- **Certificate:** private key, key usage *Code Signing* (and *Digital Signature* when the usage is restricted) and a valid
  period. Other certificates are not returned. A PFX file needs a password (`SecureString`); an unsuitable certificate in it
  stops the function.
- **Signing:** all input is checked before the first file is signed (certificate, address, every path). Files must exist, must
  not be links and must be of the type `.exe`, `.dll`, `.ps1`, `.psm1`, `.psd1` or `.cat`; other files (XML, PNG) belong in a
  catalog. A script with characters outside ASCII needs a byte order mark, because Windows PowerShell 5.1 and PowerShell 7
  read a file without it differently. The time stamp server is an absolute `http` or `https` address (no user information, no
  other scheme). A server that cannot be reached is an error; no file is silently signed without a time stamp. After signing
  every file is read back: status `Valid`, signer is the given certificate, time stamp present when one was requested.
- **Catalog:** the catalog file must be outside the folder (it is copied into the folder afterwards;
  `Test-SelfXSignedCatalog` accepts both places). A folder with a link or without a file is refused. When signing fails the
  unsigned catalog is deleted.
- **Check:** an empty list of allowed signers or a thumbprint that is not 40 hexadecimal characters is an error, never
  "everything is allowed". `Test-SelfXSignature` returns the reason: `Ok`, `FileMissing`, `NotSigned`, `HashMismatch`,
  `NotSupported`, `NotTrusted`, `SignerNotAllowed` or `Error`. Every unexpected condition gives `IsValid = $false`.
- **Password:** a `SecureString` from the parameter to the certificate; it is never converted to a plain string and never
  written to a log, the output, an answer file or an error message. A PFX file is not imported into a certificate store; the
  certificate lives in memory with a temporary key that is removed when the caller disposes the object (`.Dispose()`).

Not covered by the library: the behaviour of the revocation check without a network (see "The mode signature in `Install.ps1`"),
which kind of time stamp each PowerShell edition writes, and the check of a catalog by the service with `WinVerifyTrust`.

Tests: `tools\Test-SelfXSigning.ps1`. Part 1 runs everywhere. Part 2 (Windows) creates self-signed certificates in
`Cert:\CurrentUser\My`, trusts their public part in `Cert:\CurrentUser\Root` and removes both at the end; it runs on GitHub
Actions (job *Signing library*, both PowerShell editions) or with `SELFX_TEST_ALLOW_ROOT_IMPORT=1`. `SELFX_TEST_SLOW=1`
adds the tests with a certificate that expires during the test, `SELFX_TEST_TIMESTAMP_URL` the test with a time stamp.

## The limit: local administrator

A check by the service does **not** protect against a local administrator. An administrator can
replace `SelfXService.exe` or change the anchor in `HKLM`; the administrator has SYSTEM rights
anyway.

What the checks do protect against:

- wrong folder rights that a normal user could abuse,
- packages that were changed on the way to the device,
- swapped or outdated versions,
- operating errors (broken or partial update).

The rights check of the installation closes a gap of the trust mode Hash: a script and the list that
binds it (`SelfX.Code.json`, `SelfX.Config.json`) are in the same folders. A user who could change
both could exchange them together, and the file check would accept the pair. So the service starts
nothing while an identity other than SYSTEM, Administrators and TrustedInstaller may change the
installation, whatever made the rights weaker (other software, a script, a policy). What stays: the
rights are read before the file check, and PowerShell reads the script after it; a change in between
is seen at the next start. In the mode Hash the files are not kept open during that time, in the mode
Signature they are. The owner of a folder is not compared.

Protection against an administrator comes only from **App Control for Business (WDAC)** in enforce
mode. This is where the signature helps most: one signer rule replaces the hash rules of each
version. See [Installation](Installation.md#app-control-for-business-wdac).

## Known limits: files that every user may read

Two availability limits are known. Neither lets a user gain rights; each lets one signed-in user stop something for all users for as long
as that user keeps a handle open. The first is closed except for short moments.

- **PowerShell 7 held open.** Every user may read `%ProgramFiles%\PowerShell\7\pwsh.exe`. A user who opens it without read sharing
  would stop every System action, app retry and health check of the service until the handle is closed (`R42`, event 4003 once an hour; it
  does not name the account). The same goes for a library next to it. The service therefore opens every file and folder below
  `PowerShell\7` for reading at its start, with a shared lock on the bytes of each file, and keeps the handles until it stops; Windows then
  refuses an open without read sharing and an exclusive lock on bytes. New files are taken within two minutes. What stays: a user who locks
  a file while the service does not run (before it starts with Windows, or during a restart of the service) keeps it until that handle is
  closed. The service writes one line to `SelfXService.log`, tries again
  every minute, and holds the file from then on. Find the process with a handle tool as an administrator and end it.
  An update of PowerShell 7 with its MSI (also through Microsoft Update) finds the service as a user of the files: Windows Installer stops
  the service, exchanges the files and starts it again, without a restart of Windows. A running System action ends with that stop. Who
  copies files over the folder by hand or changes `powershell.config.json` stops the service first. A service that starts while Windows
  Installer works waits up to 5 minutes for its end before it takes the files.
- **Files of `App` or `Config` held open.** Every user may read the install folder. A handle on a file or folder below `App` or `Config`
  (also a console window whose working folder is there) stops the rename of the update and of `-ConfigOnly`: the run ends with 1618 and
  Intune tries again. A program file of the service that is held is found before the service stops, so the installed version keeps
  running. When another handle is opened while the exchange runs, the way back can stop too; the next run continues it, and the
  service may not run until then. Closing this needs an exchange that does not rename folders that users may open. The private copy
  `System` (the files the service checks and starts) cannot be held by users.

## Who checks what

| Component | Runs as | Today | Target |
|---|---|---|---|
| `Install.ps1` | SYSTEM, started by Intune with Windows PowerShell 5.1, goes on in PowerShell 7 ([PowerShell 7 first](#powershell-7-first)) | compares the package with both lists before copying and the installed folder after copying; sets the rights of the install folder, `App` and `Config` anew (rules of other identities from before are removed); writes the private copy `System` (SYSTEM and administrators only) and checks it with the same lists | the same with both lists; in mode signature also the signatures and the signer |
| `SelfXService.exe` | SYSTEM | checks before every start that only SYSTEM, Administrators and TrustedInstaller may change the install folder, `App`, `Config` and every file and folder below them, and that nobody else may remove or take over a folder above them, and that nobody else may open anything in the private copy `System` (event 4005, also with `Service_FileCheck` = `Audit`); then compares `System\App` with `SelfX.Code.json` and `System\Config` with `SelfX.Config.json` before every start and reads and starts only from there; no file without an entry, no file next to the two folders and no link may be in the way (event 4005); an own script below `Config` only with its entry and current SHA256 | reads the trust anchor before every start (event 4006). Mode signature: lists against the signed catalogs, embedded signature of every listed script and library, settings files against `SelfX.Config.cat`, all through handles that stay open during the run (event 4007) |
| `Detection.ps1` | Intune, Windows PowerShell 5.1 | version and the digests of both lists, in `App` / `Config` and in the private copy `System` | code version and configuration digest, separately |
| SelfX window, status icon | the signed-in user | read only | read only |

Users cannot pass a path, a command, an argument or code to the service. The service starts only
scripts that the installed catalog lists with `Context="System"` (or `Health_Config.xml` names as a
repair), from `App\Scripts_to_run` or, for an own script listed in `SelfX.Config.json`, from
`Config\Scripts_to_run`.

`Tool_Config.xml` holds two settings that affect these checks: `Service_FileCheck` (`Enforce` or
`Audit`, read by the service) and `Service_Privileges` (read by `Install.ps1`). The service
accepts `Audit` only when the file list is intact, `Tool_Config.xml` is not among the differences
and the check was not cut off at its limit of 20 problems.

With `Service_Privileges` = `Restricted` the service keeps ten privileges (list in
[Installation](Installation.md#service-privileges)). One of them, `SeLoadDriverPrivilege`, is needed only to
restart the network adapters (`MSFT_NetAdapter.Restart` goes through Plug and Play). Right after
every start the service removes it for good from the token of the new PowerShell process
(`AdjustTokenPrivileges` with `SE_PRIVILEGE_REMOVED`, then read back), except for an action run of
`SelfX_Device_AirePlaneMode.ps1`. The new process joins the job object of its run first; a process that
still has the right afterwards is ended with that job, and the run fails (event 4012 with the result
`PrivilegeError`; `StartError` when PowerShell had already ended). Health runs never keep it. In the token of the service the right is present but
not enabled (attributes 0), and so it is in a new process until the removal; no line of the checked
script runs that early.

### PowerShell 7 first

`Install.ps1`, `Uninstall.ps1` and `Collect-DeviceLogs.ps1` are started with Windows PowerShell 5.1 by Intune, Autopilot or by
hand. Each of them decides first, before it changes anything, whether the run goes on in PowerShell 7
(`Get-SelfXPowerShell7Restart`, the same text in all three files; `Test-InstallBinaries.ps1` compares them):

| Check | Rule |
|---|---|
| Edition | Only a 64-bit Windows PowerShell 5.1 (edition `Desktop`) starts PowerShell 7 (a 32-bit one would find the folder of 32-bit programs). PowerShell 7 never starts itself again, so there is no loop and no second run; the edition comes from the running interpreter, no caller can set it. |
| Path | Only `%ProgramFiles%\PowerShell\7\pwsh.exe` (folder from `[Environment]::GetFolderPath`, no search through `PATH`, nothing from the environment). |
| Program | `Test-SelfXPowerShell7` (minimum version, rights of the file and the folders above, as for the service), the file and its folder are no links, a valid Authenticode signature of the signer *Microsoft Corporation* (name and organization of the certificate, compared exactly) whose chain ends in *Microsoft Root Certificate Authority 2010* or *2011* (fixed thumbprints). |
| Probe | Last step before the restart (`Test-SelfXPowerShell7Start`): `pwsh.exe -NoProfile -NonInteractive -Version` with the environment and the folder of the restart must end with exit code 0 within 30 seconds; otherwise the run stays in 5.1. The probe shows only that `pwsh.exe` starts: an error that comes up when the script is read comes back as the exit code of PowerShell 7. |
| Command line | `-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "<own path>"` and the bound parameters from a fixed list per script (switch, text, path, number, SID; a path only as a full path). A value with a quotation mark, a control character, a leading `-` or a trailing `\` is not passed; the run then stays in 5.1. Never `-Command`. |
| Environment | The environment of the caller, working folder `System32`. The installer sets `PSModulePath` to `%ProgramFiles%\PowerShell\Modules`, the module folder of PowerShell 7 and the one of Windows; PowerShell 7 puts the module folder of the running account (`Documents\PowerShell\Modules`; as SYSTEM the one of the system profile, writable for administrators only) in front of them at its start. |
| Result | The exit code of PowerShell 7 unchanged. A start that fails before the process exists leaves the run in 5.1. The waiting Windows PowerShell 5.1 is not ended when `Install.ps1` closes the SelfX processes; `Uninstall.ps1` leaves the install folder before the restart. |
| Exit codes | 0 success, 1618 transient failure (folder or service in use; Intune *Retry*), 1 every other failure. Named constants, the same block in `Install.ps1`, `Uninstall.ps1` and `tools\SelfXPackage.Common.ps1` (`Test-ExitCodes.ps1` compares them). Only the places that call `Register-SelfXTransientFailure` are transient, and a second run while another run holds the lock `InstallFolder.InstallLock` (it changes nothing); a security or validation failure and a failed way back are never. The restart in PowerShell 7 passes the code of the child unchanged. [Return codes in Intune](Installation.md#31-app-settings) |

To maintain: the signer name and the two root thumbprints are fixed in `Test-SelfXPowerShell7Signature`. When Microsoft signs PowerShell 7
with another signer or under another root, the runs stay in Windows PowerShell 5.1 with a warning line until the list is updated.

Without a usable PowerShell 7 the run stays in Windows PowerShell 5.1 with a warning; an unsafe PowerShell 7 still stops
`Install.ps1` (Autopilot without PowerShell 7 keeps working). In both editions the scripts load `Microsoft.PowerShell.Security`
from `$PSHOME` and compute SHA256 through .NET, so a Windows PowerShell 5.1 that inherited the module path of PowerShell 7
works too. The event log is prepared and removed with `[System.Diagnostics.EventLog]` and the message file of the .NET Framework
(as with Windows PowerShell 5.1). `Detection.ps1` stays in Windows PowerShell 5.1: Intune offers no PowerShell 7 for detection scripts.

### The .NET runtime of the device

`SelfXService.exe` and `SelfX.exe` hold only their own code, the two NuGet packages (service) and the native starter of .NET. They use the .NET 10
runtime in `%ProgramFiles%\dotnet`, so its files are **not** in `SelfX.Code.json`. They are protected like `pwsh.exe`: by the place and the rights.

| Who | What is checked |
|---|---|
| Build | Content of both programs (fixed list of files, no runtime), minimum version 10.0.16, only patches of 10.0 (`LatestPatch`), startup hooks off, search only in the registered or default place (`AppHostDotNetSearch=Global`: `DOTNET_ROOT` does not count) |
| `Install.ps1`, before any change and before the first use of its helper; also `-ConfigOnly` | Registered place = default place (32-bit view of the registry), a stable 10.0.x from the minimum on, `host\fxr`; only SYSTEM, Administrators and TrustedInstaller may own or change the folders and files; no link; then the probe `SelfXService.exe /runtimeprobe` with a time limit |
| `Uninstall.ps1` | The same before it uses its helper; without it the data folder stays |
| `Detection.ps1` | Only place and version |
| Service, at its start | Its own version is a stable 10.0.x from the minimum on, otherwise it ends (exit code 3) |
| Service, at its start and every 5 minutes | Rights of the runtime it runs with, as above (when its version folder is gone: the folders above it). Unprotected or unreadable: no action and no check as SYSTEM (R43, event 4021) until it is protected again |
| Service, every 5 minutes | Newer patch or own folder gone, unchanged for 5 minutes, no `DOTNET_ROLL_FORWARD*` of the machine or the service other than `LatestPatch`, rights as above, probe |

**Variables.** `DOTNET_*`, `CORECLR_*`, `COMPlus_*` and `COREHOST_*` can choose another runtime or load code into a .NET program.
`Install.ps1` and `Uninstall.ps1` remove them from their own process while the helper runs and set them again; the service removes them from
every process it starts, also `pwsh.exe`.

**Restart for a new patch.** The service takes both run slots in one step, and only when they are free, kept for nobody and no caller waits.
From then on new requests get `BUSY`. It writes the version and the time to `Cache\Runtime.restart.txt` (at most one restart per version in 24 hours)
and starts `SelfXService.exe /restartservice`. This helper holds the lock of `Install.ps1`, checks that the registered service is its own program,
and stops and starts the service through the service control manager. An ordered stop is no failure: the restarts after a failure are not used
up. The service waits for the stop or for the end of the helper. When the helper changed nothing (exit code 2: an installation or uninstallation
holds the lock, or the registered service is another program), the service frees both slots at once, removes the record and tries again at the
next check. A lock file that a power loss left behind is deleted once, as `Install.ps1` does; a folder or a link at that name is never opened.
When the stopped service does not start again, the helper writes event 4022. A start on a runtime that the program does not accept writes event 4023. No request starts it, and a normal user cannot: the helper then ends without a change. At its start the service loads every assembly it can need, because an update of .NET can remove
the folder of the old patch while the service runs. The status icon does the same and is not restarted.

**Limits.** The native starter inside the programs is renewed only with a new SelfX version. Whoever can change `%ProgramFiles%\dotnet` is already an
administrator. The check of the running runtime finds rights that were opened, not code that was already loaded: a change between two checks
(at most 5 minutes) can reach the service. A user who keeps the service busy without a pause can delay the restart until the next restart of the device.

### Job object per run

Every run (`RUN`, `APPRETRY`, `HEALTH`, background check) gets its own job object without a name. The service creates it
before PowerShell starts; when Windows refuses, nothing starts (`R32`). Right after the start, before anything else, the
new PowerShell process joins the job; a process that cannot join is ended and the run fails (`R32`, event 4012 with
`StartError`; `R21` when the stop ended the job first). Every process that the script starts directly (`CreateProcess`,
also through `Start-Process` or `&`), and every process those start, belongs to the same job. The job allows no
breakaway (`JOB_OBJECT_LIMIT_BREAKAWAY_OK` and `JOB_OBJECT_LIMIT_SILENT_BREAKAWAY_OK` are not set): a start with
`CREATE_BREAKAWAY_FROM_JOB` fails in a run (measured: `ERROR_ACCESS_DENIED`, 5), also through a job of its own below it.
A tool that needs breakaway therefore cannot start its child in a run. Its only limit is
`JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE`: when the service process ends for any reason, Windows ends every process of the
open jobs.

The service ends the whole job, and so every process of the run, in three cases:

| Case | What the service does | Result and log |
|---|---|---|
| Timeout | ends the job | `TIMEOUT <run id>`, event 4012 `Timeout` (unchanged) |
| PowerShell ended, processes of the run still run | counts again every 50 ms for at most 500 ms (`DescendantSettleMs`, `DescendantSettleStepMs`); ends the job when processes are left after that | result stays the exit code (4011 or 4012 unchanged); log line `[R33] Run <run id> of '<script>': <n> process(es) of the run still ran after PowerShell had ended; the service ended them (job object).`; the end line (or the summary of the background check) ends with `, R33: <n> processes ended)`; in debug mode also the line `Processes ended: <n> (R33, ...)` in the run file |
| Service stops | ends the jobs of all runs in progress; new runs are refused (`R21`) | answer `DONE 1 <run id>` (the job ends its processes with exit code 1); event 4012 with the result `ServiceStopped` and no exit code; log line `[R21] Run <run id> of '<script>' was ended because the service is stopping.` |

The settle time has two effects. A process that ends by itself within 500 ms after PowerShell (for example a short tool
that the script did not wait for) is neither ended nor reported. When processes are left, the run takes up to 500 ms longer,
and the slot for the next action stays taken for that time. A run whose first count is 0 does not wait: measured on
Windows 11 (build 26300, 400 runs of an empty script, 200 idle and 200 with one fully busy core), the job counted 0
processes right after PowerShell ended in every run.

A service that a script restarts (`Restart-Service`) or a scheduled task belongs to the Service Control Manager or the
Task Scheduler, not to the job; it keeps running. An own script of the company that leaves a process of its own running
as SYSTEM after it ends must start it that way; otherwise the service ends it (`R33`). `HealthStatus.ps1` ends a check of
its own after its time limit itself (with `taskkill`); what is left of it, the job ends at the end of the `HEALTH` run (`R33`).

**Limits.** In the job are the processes that the script starts directly and their descendants. Not in the job are:
processes that another component starts for the script (`Win32_Process.Create` of WMI, the Task Scheduler, services, COM
servers outside the process), a process started with another parent process (`PROC_THREAD_ATTRIBUTE_PARENT_PROCESS`), and
what PowerShell would have started before the join (see below). A process that WMI starts for a script keeps running after
the run (tested). The job cleans up after the checked scripts of the catalogue; it is no security boundary against code
that already runs as SYSTEM. Sources: [Job Objects](https://learn.microsoft.com/windows/win32/procthread/job-objects),
[UpdateProcThreadAttribute](https://learn.microsoft.com/windows/win32/api/processthreadsapi/nf-processthreadsapi-updateprocthreadattribute),
[Process Creation Flags](https://learn.microsoft.com/windows/win32/procthread/process-creation-flags).

Windows nests jobs since Windows 8 and Windows Server 2012, so the job also works when the service itself runs in a job,
as long as that job sets no UI limits (otherwise the join fails and no System action starts, `R32`). A script may use a job
of its own below it (`Start-Process -Wait` of PowerShell 7 does so; tested). Sources:
[AssignProcessToJobObject](https://learn.microsoft.com/windows/win32/api/jobapi2/nf-jobapi2-assignprocesstojobobject),
[Nested Jobs](https://learn.microsoft.com/windows/win32/procthread/nested-jobs),
[JOBOBJECT_BASIC_LIMIT_INFORMATION](https://learn.microsoft.com/windows/win32/api/winnt/ns-winnt-jobobject_basic_limit_information).

**Time until the join.** .NET starts the process without `CREATE_SUSPENDED`, so for a short time PowerShell runs outside
the job. A process that PowerShell started in that time would not be in it. Measured on Windows 11 (build 26300,
PowerShell 7.6, 20 starts each): the join comes 0.1 to 5.4 ms after the start (the 5.4 ms is the first call); the first
line of a script runs 240 to 277 ms after the creation of the process. PowerShell starts no process of its own: five runs
of an empty script in a job that held PowerShell from its creation counted two processes each, PowerShell and the console
host (`conhost.exe`) that Windows starts for every console program and that ends with it. The gap is therefore about 45
times shorter than the earliest moment a script could start a process. A start with `PROC_THREAD_ATTRIBUTE_JOB_LIST` would
close it completely, but it needs an own `CreateProcess` with its own handling of the output pipes instead of
`System.Diagnostics.Process`; that is not done.

## Pipe protocol

The window and the status icon talk to the service through the local named pipe `\\.\pipe\SelfX.Service` (network
access denied). One request is one line of at most 512 characters; the service answers with one line. Protocol version
**1.3.0** (`PING` answers `PONG 1.3.0`).

| Request | Answer |
|---|---|
| `PING` | `PONG <protocol version>` |
| `STATUS` | `STATUS <time UTC or NONE> <interval minutes> <state> <base64 JSON or ->`; `UNAVAILABLE TerminalServer` when the device status is off |
| `HEALTH [<Id> [<base64 name>]]` | `HEALTH <base64 JSON>`, `BUSY`, `ERROR <reason>` or `UNAVAILABLE TerminalServer` |
| `RUN <script>.ps1` | `DONE <exit code> <run id>`, `TIMEOUT <run id>`, `BUSY` or `ERROR <reason>` |
| `APPRETRY <app id>` | as `RUN` |

**Pipe name.** Windows does not protect pipe names: while the service is stopped (update, restart, crash) any signed-in user
can create a pipe named `SelfX.Service`. The service never joins such a pipe: its first instance is always created with
`FirstPipeInstance`, and every further instance only while an instance of the service still exists. When another process
holds the fixed name, the service listens on a fallback name instead: `SelfX.Service.` followed by 32 lower-case hexadecimal
characters (128 bits from the cryptographic random number generator of .NET), created with `FirstPipeInstance` and the same
rights; a name that is taken too is replaced by a new one. It writes the log line and event 4001 (the fixed text names the
fallback, not the name). After the instance exists, the service publishes its name in the value `PipeName` of
`HKLM\SOFTWARE\SelfX\Service` (on the fixed name it publishes the fixed name). `Install.ps1` creates this key with the rights
of the trust anchor (owner Administrators; SYSTEM and Administrators full control, users read; not inherited; all by SID);
`Uninstall.ps1` removes it. The service never creates the key and writes only while the key is protected (the rule of the
trust anchor); otherwise it publishes nothing, logs the reason and writes event 4020 (rate limited). The window and the status
icon (`SelfXServiceClient.ps1`) read the value only when the key is protected and only in exactly the form of a fallback name;
anything else means the fixed name. On a published name the pipe server must be confirmed as the running service for every
request, also `PING`, `STATUS` and `HEALTH`; when that fails before anything was sent, the client tries the fixed name once,
under its usual check. No request, file, environment variable or place that a user can write influences the name. Windows
and status icons that were started before an update with this change know only the fixed name until they are restarted. To
end its wait for a connection at a stop, the service connects to its own current name with the impersonation level
`Anonymous`, so a pipe of another process under that name could never act with the token of the service.

**HEALTH next to RUN.** `HEALTH` has a slot of its own and one waiting place; a further request is `BUSY` at once (R34), and each user
has at most one `HEALTH` request running or waiting (R05). While a repair runs, `HEALTH` is refused (R06), also a request that waited
for the health slot and finds a repair running when its turn comes. A repair that starts while a check runs is not held back and runs next to it, each in its own job object. A check in the middle of a repair can therefore show for a
moment a status from before the repair; the window asks the row again after the repair. The one exception: while another caller waits in
the queue for an action before it, the repair waits for its turn (R38, [One slot with a queue](#pipe-protocol)). The health runs themselves stay one at a time
(`healthLock`, also the background check), so the status cache `Health.json`, `Health.reported.json`, `Apps.reported.json`,
`Windows.reported.json` and the inventory file have one writer at a time.

**One slot with a queue.** One System action (`RUN`, `APPRETRY`) and one check (`HEALTH`, background check) run at a time: `RUN` and
`APPRETRY` are `BUSY` while an action runs (R19), `HEALTH` while an action runs (R06); behind a running check one `HEALTH` request may wait
in the waiting place. While a check runs, an action runs next to it as before; it is `BUSY` (R38) only while another caller waits in the
queue for an action (`RUN`, `APPRETRY`) before it, because the free run slot would otherwise go to the caller that asks again fastest.
Callers that wait for a check do not hold an action back. So that one user cannot keep the slot by starting the next long action right after the
last one, a caller that gets `BUSY` because the slot is busy is put at the end of a queue (key: the SID of its token, one entry per SID,
at most 16 callers, `TurnQueueMaxLength`); the answer stays `BUSY`. A caller that finds the queue full is refused as before, with a note in
the log line. An entry ends when its caller does not ask again within 20 seconds (`TurnEntryExpirySeconds`). When the slot becomes free,
it is kept for the first caller of the queue for at most 20 seconds (`TurnReservationSeconds`); every other `RUN`, `APPRETRY` and `HEALTH`
is `BUSY` then (R37) and is put in the queue. The reservation ends when that caller takes the slot; a reservation that is not used in time
goes to the next caller. While an action runs next to a check, the end of the first of the two keeps nothing; the free slot is kept when
the second ends. A caller that holds the action slot or the health slot is never put in the queue by its own requests: when it asks again after its run,
it comes after every caller that waits. The waiting place of `HEALTH` goes only to the first caller of the queue (otherwise R34). The
window and the status icon send `RUN`, `APPRETRY` and `HEALTH` again every 5 seconds while the answer is `BUSY` (`SelfXTurnRetryMs` in
`SelfXServiceClient.ps1`, for at most 130 minutes, `SelfXTurnMaxWaitSeconds`: longer than the longest action) and say that the request
waits for its turn; *Fix all problems* waits as well. `STATUS` and `PING` take no turn. A user who starts one long action after the other
and a user who waits therefore take turns, one action each: the waiting user waits at most for the rest of the running action (at most
its timeout, 7200 s) and one turn for each caller before it in the queue. Every refusal at the slot (R06, R07, R19, R34, R37, R38) goes
through the rate limit of the log (*limited* in the list of reason codes) and writes no event, so a window that asks again every 5 seconds
cannot fill `SelfXService.log`.

The background check joins the queue after three tries in a row that found the slot busy (`BackgroundTurnAfterPostponements`, one try
every 120 seconds); its entry has a fixed key and does not end. When the slot is kept for it, the service wakes it, and it starts without
the check of the processor load: it already waited behind the actions of the queue. After five tries in a row that were postponed because
of the processor load (`MaxCpuPercent` of `Health_Config.xml`, `BackgroundMaxLoadPostponements`, about 10 minutes) it starts without that
check, so a busy loop above the limit cannot postpone the check of the device for good. A background check that is not due, switched off
or on battery leaves the queue.

**Caller without a SID.** Every limit per user (pauses, `HEALTH` in progress, the queue of the slot) uses the SID of the caller's token,
never the account name; there is no shared key for callers without a SID. A caller whose SID cannot be read (for example a client that
connects at the impersonation level `Anonymous`) gets nothing but `PING` and `STATUS`; every other request is refused with R36. The window
and the status icon connect at the level `Identification` (`SelfXServiceClient.ps1`), at which the service reads the SID.

**Run ID.** Every run (`RUN`, `APPRETRY`, `HEALTH`, background check) gets a run ID: 8 characters of the alphabet
`23456789ABCDEFGHJKMNPQRSTVWXYZ` (no 0, 1, I, L, O, U, which are easy to mix up), drawn from the cryptographic random
number generator of .NET (`RandomNumberGenerator.GetString`). It holds no SID, no time and no counter. It is in the start
and the end line of `SelfXService.log`, in the last field of the events 4010 to 4012 (see
[Installation](Installation.md#fields-for-a-siem)) and in the answer to `RUN` and `APPRETRY`. `HEALTH` answers and the
background check do not carry it (log only). The run ID is made by the service only and goes only outwards: to the client
(answer) and to the started script (`SELFX_RUN_ID`, for its log only, see below). No request carries one, the service
never reads one, and it grants nothing. The window writes it into its own log line. A ticket opened from the result of that run
(the button of a failed solution, or *Ask Copilot* of that result and then *No, create a ticket*) carries it in the field
`Run ID` with the name of the solution or of the line of the device status, for example
`Run ID: K7M2QX4P (Restart the network connection)`, so the support finds the run in `SelfXService.log`. The ticket carries
the number even when the row does not show it (quick scan with a finding, *Send logs* without a prepared e-mail). A ticket opened
from the help window, the navigation or Copilot Chat from another place, or after a user action, does not have this field; the block *Already tried* of every ticket names the run ID behind each listed run. The window
drops the number when the result is closed or the solution is started again. What a run ID is and how it leads from a ticket to
the run: [Configuration](Configuration.md#run-id).

Every PowerShell that the service starts (also for `HEALTH` and the background check) gets the run ID in the environment
variable `SELFX_RUN_ID`. Before, the service removes every `SELFX_*` variable of its own environment, so only the values it
sets itself reach a script (`SELFX_CALLER_SID`, `SELFX_CALLER_ADMIN`, `SELFX_APP_ID`, `SELFX_RUN_ID` and, in debug mode,
`SELFX_DEBUG`, see [below](#debug-mode-service)). `Write-SelfXLog`
(`SelfXLog.ps1`) then starts every message of the script log with `[Run <run id>]`:

```text
2026-12-03 10:15:02.481 | Info    |   5120 | [Run 7F3AK2QM] Start SelfX_Device_SyncTime as NT AUTHORITY\SYSTEM for S-1-5-21-… (PowerShell 7.6.0).
```

The logger takes the value only in the fixed form and only for a log of the machine folder (`%ProgramData%\SelfXService\Logs`,
SYSTEM and administrators). A value in another form is ignored with one warning line; the value itself is not written.
User logs never carry a run ID, because a user controls the own environment. The variable only labels log lines: no
script decides anything with it. Every script that the service starts gets the variable; the prefix appears in every
script log that `Write-SelfXLog` writes, also for *Send logs to support* (`SelfX_Device_CollectLogs.ps1`). Only the
collector `Collect-DeviceLogs.ps1`, which that action starts as a child process, writes no log of its own; its report has
no run ID.

**Own actions in the report.** For a normal user the collector (`SelfX_Device_CollectLogs.ps1`, SYSTEM) adds two parts that it
builds from data of the service only (`Sources\SelfXOwnRuns.ps1`) and passes through one privacy filter (`Sources\SelfXPrivacy.ps1`,
the same basis as the text for Copilot Chat; no second set of address rules). The user comes from `SELFX_CALLER_SID`, which the service sets
from the pipe client token. Own actions are assigned only by the SID that the service wrote: run files (debug mode) by their head
(`Caller SID`, head up to the line `Output (`, read first; run ID in the name and in the content must agree); service log lines by the SID
at the fixed place of the start line, the end line and the refusals, compared exactly; script log lines only for run IDs that one of these
lines gave to this user. A line without a SID (an older service) is never assigned. Background runs, status checks (`HealthStatus.ps1`), other
users, links, forged names and text inside a refused line are never assigned. `Logs` and `Logs\Runs` are read only when only SYSTEM and
administrators own and may change them. Everything is limited by constants (20 actions, 200 lines per action, 1 MB per file, 30 events, 30 s for
the filter of one report). The problem report (`SelfX-Problembericht.md`) has fixed, escaped fields and puts log lines into an indented code
block; an elevated administrator gets it for the own account too, and the run files of `Logs\Runs` unfiltered. Details for administrators:
[Configuration](Configuration.md#device-logs-for-support).

<a id="debug-mode-service"></a>
**Debug mode.** `Install.ps1` creates the key `HKLM\SOFTWARE\SelfX\Diagnostics` with the rights of the trust anchor (owner
Administrators; SYSTEM and Administrators full control, users read; not inherited) and leaves a value `DebugUntilUtc` there;
`Uninstall.ps1` removes the key. An administrator switches the debug mode on by setting `DebugUntilUtc` (a time in UTC). The
service only reads the key, with the same rights check as for the anchor (`IsKeyProtected`: owner and every identity that may
change the key are SYSTEM or Administrators; a rule that is only inherited further counts too). It counts at most 72 hours
after the last change of the key; a last change more than 5 minutes in the future is invalid. While it is on, the service sets
`SELFX_DEBUG` = `1` for every start except the background check (after the removal of the inherited `SELFX_*` values), writes
a run file per action into `%ProgramData%\SelfXService\Logs\Runs` (SYSTEM and administrators only, the rights of `Logs`), a trace
line per pipe request into `SelfXService.Requests.log` (20 lines a minute; the logs keep their size). Events: 4016 (on), 4017 (off), 4018 (key not
protected). A policy can switch it on too (`DebugUntilUtc` in `HKLM\SOFTWARE\Policies\SelfX`; 72 hours from the first time
the service sees the value; event 4019 when the policy key is not protected). No request switches the debug mode and nothing that is allowed depends on it. `Write-SelfXLog` writes the level
`Debug` in the machine folder only with `SELFX_DEBUG` = `1`; in a user log only while the user switch in `HKCU`
(`VerboseLogUntilUtc`, at most 24 hours) is on, which never reaches the service. Details:
[Configuration](Configuration.md#debug-mode).

The log lines of a run also name the times in milliseconds: the rights and file check (trust mode Hash) or the rights and
signature check (trust mode Signature) in the start line, then the process start and the run time in the end line:

```
Start 'SelfX_Device_SyncTime.ps1' for <SID> requested by <user> (timeout 900 s, run K7M2QX4P, file check 41 ms).
End 'SelfX_Device_SyncTime.ps1' for <SID> requested by <user>: DONE 3 after 4 s (run K7M2QX4P, file check 41 ms, process start 28 ms, run time 4112 ms).
```

The start line, the end line and the refusals of a checked script name (`[Rnn] Request for '<script>' from <SID> (<user>) refused: ...`,
`Rate limit: request for ...`, `Busy: request for ...`) name the SID of the caller from the pipe client token, before the account name;
`-` when the token gave no SID in the fixed form. Only text of the service and the checked script name stand before the SID, so no
name and no text of a request can stand in front of it. Background runs have no start line and no SID. The SID is new in
`SelfXService.log` (only SYSTEM and administrators read it); the script log and the run file already had it.

<a id="two-service-logs"></a>
**Two service logs.** The service writes two files into `%ProgramData%\SelfXService\Logs` (the same folder with the same checks):

- `SelfXService.log` is the audit trail: lines of the service (start, stop, policy, debug mode, background check), the start and the
  end line of every action (`RUN`, `APPRETRY`, repair) with the SID of the caller and the run ID, and the problems of the checks before
  a start (R21 to R30, R32, R42, R43). The end line carries at most 8 lines and 256 characters of the output; when the output is longer, the line
  `[output shortened; the whole output of run <run id> is in SelfXService.Requests.log]` follows.
- `SelfXService.Requests.log` takes what a request can cause at will: every refusal (also `BUSY`), request errors (R31), connection
  and listener errors, the line of a connection without a complete request, the start and end lines of `HEALTH` runs of a request, the
  trace of the debug mode, and the whole output of an action (`Output of run <run id> of '<script>' for <SID>: <n> characters.` with
  the output lines below it).

The lines of requests share one limit of 20 lines a minute; the rest is counted in one summary line. A problem of the checks before a
start (R21 to R30, R32, R42, R43) goes to the audit log at most once per reason code and hour, whoever caused it (an action, a `HEALTH` request,
the background check) and whatever its text (another script, file or run ID); every further line of that code in the hour goes to the
request log. A file of the check that another program holds (every user who may read an installed file can open it without sharing) is
R40: one line of fixed text in the request log, never in the audit log; the start is refused as before. One caller SID can start at
most 20 System actions (`RUN` and `APPRETRY` together) in a sliding hour, also an elevated administrator; a further request gets `BUSY`
(R39). A caller whose SID cannot be read gets nothing but `PING` and `STATUS` (R36): every limit per user is keyed by that
SID, there is no shared key. Both hourly limits are kept over a restart of the service or of the device: the service writes the start
times and the time of each check problem line to `%ProgramData%\SelfXService\Cache\AuditLimits.json` (SYSTEM and administrators only; SIDs,
reason codes and times, nothing else) and reads it once when it starts. A record that cannot be read or is not in the form that the
service writes is not used: both limits start empty and one line of the audit log says so. Each file rotates at 5 MB and keeps three
older files (`.old`, `.2.old`, `.3.old`), in every mode: at most 40 MB together (plus one entry per file). `Log_Retention_Days`
deletes older files as before.

What a standard user can do to the audit log in one hour: 20 actions of about 1 KB each (start line, end line, 256 characters of
output, marker; about 1.5 KB with output outside ASCII), so about 20 KB (30 KB). The problems of the checks add at most 13 lines an
hour for all users together (13 codes, at most 600 characters each): about 8 KB (about 24 KB with text outside ASCII). `HEALTH`
requests, refusals and errors add nothing. That is at most about 28 KB an hour or 670 KB a day (about 52 KB and 1.25 MB). The audit log
and its three older files hold 20 MB; a line is pushed out only after at least 15 MB of later lines, so after about 23 days at the
earliest (about 12 days with text outside ASCII). A restart of the device does not reset the limits, but adds the start and stop
lines of the service (about 1 KB) and takes about a minute: a user who also restarts the device without a pause adds at most about
60 KB an hour more, about 2 MB a day in all, and needs about 7 days (about 6 days). The report of *Send logs to support* reads both
files and all older files and assigns lines only by the SID.

**Older windows and services.** The client accepts `DONE <code>` and `TIMEOUT` without a run ID (service before 1.3.0)
and with one; after the code only a run ID in the exact form is allowed, anything else makes the answer an error. A window
before 1.3.0 reads `DONE <code> <run id>` as an error and `TIMEOUT <run id>` still as a timeout. This mix does not occur in
a normal update: `Install.ps1` stops and removes the service and ends every SelfX process of all users, open windows
included, before it copies the new version.

**Reason codes.** Every refusal of a request and every start that the service refuses has a fixed code at the start of its
log line (`[R15] Request for '<script>' from <SID> (<user>) refused: another user is signed in.`). Answers that a window or the status icon compares (`PONG`, `STATUS`,
`HEALTH`, `UNAVAILABLE`, `DONE`, `TIMEOUT`, `BUSY`, `ERROR OtherSessions`, `ERROR TerminalServer`, `ERROR NotNeeded`, `ERROR Unknown app`) never change; every other
`ERROR` text reaches the window as a plain error. A code keeps its meaning; a new reason gets the next free number. Refusals that are logged at most 20 times per minute (rate
limit) in `SelfXService.Requests.log` are marked with *limited* (every refusal of a request, also `BUSY`). The rest is counted and named in one log line about 15 seconds after the minute at the latest and when the
service stops; a refusal with an event (4002) writes it also when its line is left out (the event log has its own limit, then 4099). R21 to
R30, R32, R42 and R43 are problems of the checks before a start: the first line of each code in an hour is in `SelfXService.log`, every further
one in `SelfXService.Requests.log` (limited); R40 is only in `SelfXService.Requests.log` (limited), see
[Two service logs](#two-service-logs).

| Code | Answer | Reason |
|---|---|---|
| R01 | `ERROR Empty request` | empty request (limited) |
| R02 | `UNAVAILABLE TerminalServer` | `HEALTH` while the device status is off on a terminal server (limited, event 4002) |
| R03 | `ERROR Health collector not installed` | `HealthStatus.ps1` missing (limited) |
| R04 | `ERROR Invalid health check name` | name of a single check is no valid base64 (limited) |
| R05 | `BUSY` | `HEALTH` again within the pause of 3 s, or while another `HEALTH` request of the same user runs or waits (`MaxHealthRequestsPerUser` = 1) (limited, event 4002) |
| R06 | `BUSY` | `HEALTH` while an action runs (limited) |
| R07 | `BUSY` | `HEALTH` while a health run did not end in time (limited) |
| R08 | `ERROR Invalid health request` | request starts with `HEALTH` but has the wrong form (limited) |
| R09 | `ERROR Invalid app` | request starts with `APPRETRY` but has no GUID (limited, event 4002) |
| R10 | `ERROR Unknown command` | unknown request (limited) |
| R11 | `ERROR Invalid action` | `RUN` with a name that is no plain script file name (limited, event 4002) |
| R12 | `ERROR Action is not allowed` | script is no System action of the installed catalog or `Health_Config.xml` (limited, event 4002) |
| R13 | `ERROR TerminalServer` | action not classified `TerminalServer` = `Show` on a terminal server (limited, event 4008) |
| R14 | `ERROR Script not found` | script file missing (limited, event 4002) |
| R15 | `ERROR OtherSessions` | `OtherSessions` = `Block` and another user is signed in (limited, event 4002) |
| R16 | `ERROR OtherSessions` | `OtherSessions` = `Block` and the sessions cannot be read (limited, event 4002) |
| R17 | `ERROR NotNeeded` | repair with `When="NotOK"` whose check is OK in the status cache (limited, event 4002) |
| R18 | `BUSY` | the same action again within the pause of 15 s (limited, event 4002) |
| R19 | `BUSY` | another action is running (limited) |
| R20 | `ERROR Unknown app` | `APPRETRY`: the app is not in the IME cache or needs no retry (limited, event 4002) |
| R21 | `ERROR Service is stopping` | the service is stopping |
| R22 | `ERROR Data folder is not protected` | `%ProgramData%\SelfXService` is not protected (nothing is written to the log then; event 4004) |
| R23 | `ERROR PowerShell 7 is not installed` | `pwsh.exe` missing |
| R24 | `ERROR PowerShell 7 is not protected` | normal users may change PowerShell 7 (event 4003) |
| R25 | `ERROR Your PowerShell 7 is too old` | PowerShell 7 older than the minimum version ([Installation, 3.2](Installation.md#32-powershell-7-as-its-own-win32-app)); the log line names the found and the minimum version |
| R26 | `ERROR Installed files are not intact` | normal users may change the installation or open its private copy `System` (event 4005) |
| R27 | `ERROR Installed files are not intact` | installation incomplete, for example `Config` during an update |
| R28 | `ERROR Installed files are not intact` | trust anchor missing, invalid or not protected (event 4006) |
| R29 | `ERROR Installed files are not intact` | trust mode Signature: signature check failed (event 4007) |
| R30 | `ERROR Installed files are not intact` | files differ from `SelfX.Code.json` / `SelfX.Config.json` (event 4005) |
| R31 | `ERROR Internal error` | unexpected error while a request was processed (type and cleaned message in the log; limited) |
| R32 | `ERROR Process control is not available` | the job object of the run could not be created, or PowerShell could not join it (the run does not start or is ended; [Job object per run](#job-object-per-run)) |
| R33 | as the run (`DONE <code> <run id>`) | no refusal: processes of the run still ran 500 ms after PowerShell had ended and were ended with the job (log line with the run ID, `, R33: <n> processes ended` in the end line) |
| R34 | `BUSY` | a `HEALTH` request while a health run is in progress and the one waiting place (`MaxWaitingHealthRequests` = 1) is taken, or other callers wait before it in the queue of the slot ([One slot with a queue](#pipe-protocol)) (limited) |
| R35 | `ERROR Action is not allowed` | `RUN` or `APPRETRY` of a script that the policy blocks (`BlockedActions` in `HKLM\SOFTWARE\Policies\SelfX`); for every caller, also for elevated administrators ([Policies](Policies.md)) |
| R36 | `ERROR Action is not allowed` | a request other than `PING` and `STATUS` from a caller whose SID cannot be read from its token, for example a client at the impersonation level `Anonymous` ([Caller without a SID](#pipe-protocol)) (limited, event 4002) |
| R37 | `BUSY` | `RUN`, `APPRETRY` or `HEALTH` while the free slot is kept for another caller of the queue for at most 20 s ([One slot with a queue](#pipe-protocol)) (limited) |
| R38 | `BUSY` | `RUN` or `APPRETRY` while a check of the device status runs (of a user or the background check) and another caller waits in the queue for an action before it ([One slot with a queue](#pipe-protocol)) (limited) |
| R39 | `BUSY` | `RUN` or `APPRETRY` when the caller SID already started 20 System actions in the last hour (`MaxActionStartsPerUserPerHour`, sliding; also elevated administrators) (limited, event 4002) |
| R40 | `ERROR Installed files are not intact` | a file of the check before a start is in use: another program holds it open without read sharing or locks a part of it, so it cannot be read; the start is refused as before (with `Service_FileCheck` = `Audit` a listed file is started anyway, as before). One line of fixed text without the file name (limited; no event of its own, event 4005 or 4007 of the check as before) |
| R41 | `ERROR Action is not allowed` | `RUN` or `APPRETRY` of a script that the policy as read now does not block, while `BlockedActions` is not settled (last written less than 60 seconds ago or in the future, found missing for less than 60 seconds, or it cannot be read) and an earlier reading listed an Id that blocks it: group policy writes the list again; for every caller, also for elevated administrators ([Policies](Policies.md#check-and-troubleshoot)) (limited, event 4002) |
| R42 | `ERROR PowerShell 7 is not trusted` | `pwsh.exe` has no valid signature of Microsoft Corporation under one of the two Microsoft roots, or it cannot be opened for the check, for example because another program holds it (event 4003 in both cases; the event and the log line name the reason) |
| R43 | `ERROR The .NET runtime is not protected` | the .NET runtime that the service runs with can be changed by an account other than SYSTEM, Administrators and TrustedInstaller, contains a link, or its rights cannot be read (checked at the start of the service and every 5 minutes; event 4021 when it becomes unprotected) |

`STATUS` answers `UNAVAILABLE TerminalServer` without a code and without a log line: it is the normal state answer on a
terminal server, and the status icon of every user asks regularly.

### Place of the user log

The user part (window, status icon, scripts of the user) writes its log in the profile of the user on a terminal server and next to the machine logs
on a PC. `Get-SelfXUserLogOrder` (`Sources\SelfXEnvironment.ps1`) is the one place that decides: mode `Client` = `ProgramData\SelfXService\Logs\Users\<SID>`, then
`%LOCALAPPDATA%\SelfX\Logs`; mode `TerminalServer` = the other way round. `Get-SelfXLocalLogFolder` (`SelfXLog.ps1`) uses the profile folder only when
neither `SelfX` nor `Logs` is a link and the owner is the user, the administrators or SYSTEM. The reports (`SupportReport.ps1`, `SessionReport.ps1`) read the places
in the same order, the second only when the first has no log of the period, with the rights of the user; they refuse the profile folder when `SelfX` or
`Logs` is a link, as the writer does. A user process also cleans the other place of the order (`Invoke-SelfXLogOtherPlaceHousekeeping`, same retention, only an
existing folder that passes the checks, nothing created). An unexpected mode text counts as `TerminalServer` (fail closed). The machine branch of `SelfXLog.ps1`, `Install.ps1`,
`Uninstall.ps1`, the service and the system scripts never read, write or delete in a profile; `Test-UserLogPlace.ps1` checks this in the code. Details and profile
solutions: [Configuration](Configuration.md#terminal-server-log-place).


## User interface

The window `Sources\Self_X.ps1` and the status icon `Sources\SelfX_Tray.ps1` run as the signed-in user in `pwsh.exe`, started by
`SelfX.exe`. The XAML of the window is constant text in the code and never comes from the configuration; the shared resources
`Sources\SelfX_Styles.xaml` are a code file, loaded from a fixed path and checked before parsing; colors of the branding
enter only as checked `#RRGGBB` values (`ConvertTo-SelfXColor`) in brushes. Native calls come only from `Native\SelfXNative.dll`
after its hash check (`SelfXNative.ps1`); without it the window works with the fallbacks below.

User actions (catalogue entries with `Context` = `User`) and the user part of a repair never run elevated. When an administrator
starts the window with "Run as administrator", the window starts these scripts with the unelevated token of the desktop shell of
the same user and session (`Start-SelfXHiddenPowerShell -UserAction`, `SelfXUserStart.StartAsShellUser` of `SelfXNative.dll`:
`GetShellWindow`, `DuplicateTokenEx`, `CreateProcessWithTokenW`). The shell token must belong to the same user, to the same session
and must not be elevated. When that is not possible (no desktop shell, the window runs as another administrator than the signed-in
user, UAC is off, the library is not loaded), the action does not start (result *not started*, a warning in the user log). So a user
script never deletes or starts something with administrator rights on a path that unelevated code of the same account can bend
(environment variables in `HKCU\Environment`, links in the profile). System actions are not affected: the service starts them.

The same holds for links, pages of the Settings app and the e-mail to the support: an elevated window hands the address to `explorer.exe`
with the token of the desktop (`Open-SelfXUriUnelevated`, `SelfXUserStart.OpenUriAsShellUser`), because the program that opens it is chosen
by the user in `HKCU`. Only the schemes that SelfX uses are accepted. Without that token the address is not opened. The status icon ends at
its start when it runs elevated while the desktop does not, and an elevated window or icon loads PowerShell modules only from folders that
only administrators can change.

| Part | How it works | Fallback |
|---|---|---|
| DPI | `pwsh.exe` starts system aware and cannot become Per Monitor v2 as a process. The UI thread of the window and of the status icon is set to Per Monitor v2 (`SetThreadDpiAwarenessContext`) before its first window; every window it creates is sharp on every monitor and follows a change of the scaling. Because only the thread and not the process is Per Monitor v2, WPF lays the content of the window out with the old pixel size after such a change while the window is open; the window then changes its size by one pixel and back (`ResyncWindowSize`, size only, own window of the thread), checks the layout against the client size and logs the result. A maximized window is checked first; Windows keeps its size, so when its layout does not fit it gets its own `WM_SIZE` with its client size instead (`ResendMaximizedSize`, B67) and stays maximized. The two native calls run in the DPI awareness of the window, because WPF calls back on the UI thread with system awareness. The log names the level before and after. | Without the library or when Windows refuses: system aware (sharp at the start, stretched after a change of the scaling while the window is open). |
| Window frame | `WindowStyle` `SingleBorderWindow` with `WindowChrome` (glass frame over the whole window, `UseAeroCaptionButtons`). Windows draws minimize, maximize and close: Snap layouts, Alt+Space, tooltips and the high contrast mode work as in every window. Windows draws its caption buttons only where the window is transparent, so the window keeps that place free. With a caption color that works, the title bar ends with the band in which Windows paints that color (caption height, sizing and padded border at the DPI of the window, `GetSystemMetricsForDpi`; maximized measured on Windows 11 build 26300 at 100 %); otherwise it is as high as the caption buttons (`DWMWA_CAPTION_BUTTON_BOUNDS`). Both are read again after a change of the scaling and of the window state. The drag area starts below the resize border. Maximized, the root of the window has a margin of the overhang of the window beyond the work area of its screen. | Without the library: as high as the non-client area of a standard window (`SystemParameters`). |
| Mica | `DWMWA_SYSTEMBACKDROP_TYPE` = Mica behind title bar and navigation; content area and cards stay opaque. `Get-SelfXMaterialMode` decides and is checked again every 2 seconds. | Opaque window color in the high contrast mode, with transparency effects off, in a remote session (also every terminal server session), without the library or when Windows refuses Mica. |
| Frame and title bar color | Dark or light frame follows the theme of the window (`DWMWA_USE_IMMERSIVE_DARK_MODE`). The color of the title bar is set as the caption color of Windows (`DWMWA_CAPTION_COLOR`): `Brand_TitleBar_Color`, else the opaque window color when Mica is off, else Mica. Windows picks light or dark symbols of the caption buttons for that color. | Where the caption color does not work (without the library, with a refused hash, on Windows without `DWMWA_CAPTION_COLOR` such as Windows Server 2022), the window paints the title bar itself in that color, left of the caption buttons; the company color then does not reach under the caption buttons. |
| Accent and status icon | The accent is `Brand_Accent_Color`, else `Tool_Color`, else *Pink* or *Blue* (choice of the user in `HKCU\Software\SelfX`, value `Accent`, else `Ui_Accent`, else *Pink*; `Get-SelfXWindowAccent`). Only the two names count; any other value, also a path or a command, is "not set". *Blue* brings the night blue dark surfaces. The colors of both accents and the status icon come from `Sources\SelfX_Styles.xaml` (shared with the status icon and, from step 26d, the package wizard): `Get-SelfXStyleResources` reads it once from the fixed path next to `Branding.ps1` (never from the configuration), refuses more than 64 KB and invalid UTF-8, and checks it against a positive list before the XAML parser reads it: an XML reader (DTD prohibited, no resolver) walks the whole file and allows only the elements `ResourceDictionary`, `Color`, `CombinedGeometry` (with `.Geometry1`, `.Geometry2`, `.Transform`), `RectangleGeometry`, `EllipseGeometry`, `PathGeometry`, `TransformGroup`, `RotateTransform`, `TranslateTransform` and `Pen` in the WPF namespace, the attributes `GeometryCombineMode`, `Rect`, `RadiusX`, `RadiusY`, `Center`, `Figures`, `Angle`, `X`, `Y`, `Thickness` and `x:Key` (only with one of the expected keys), namespace declarations of exactly the WPF and XAML addresses (checked on the resolved value), no value that starts with `{`, text only as `#RRGGBB` in `Color`, and no processing instruction, CDATA or entity reference. After loading: no merged dictionaries and exactly the expected keys, each in its type. The status icon (WinForms) draws the wrench in the accent and the ring of the state with WPF as vectors at the size of the notification area: closed (OK), open at the top (to do soon), with a dot that stands free in a gap of the ring (error, one red #E5383B on both taskbars), dashed (unknown), no ring without the device status. The tone of the wrench follows `SystemUsesLightTheme`. Company colors and `Brand_Icon` never reach the status icon. The theme of the taskbar is checked every 10 seconds. The status icon loads WPF to draw; measured on the development PC: about 45 MB more private memory per signed-in user (37 MB with WinForms only, 82 MB with WPF and a drawn icon). | Shared file missing or refused: warning in the log; the window uses the former default color Cyan, the status icon the former icon of the code folder with a colored dot. |
| Window icon | The icon of the window (title bar, Alt+Tab) is the wrench of the status icon without a ring, drawn by `New-SelfXWindowIconBytes` / `New-SelfXWindowIconFrame` (`Branding.ps1`) from the same vectors and the same specification (`Get-SelfXTrayIconSpec`, state *None*) at 16, 20, 24, 32, 40, 48, 64, 128 and 256 pixels, built in memory as an `.ico`. `Update-SelfXWindowIcon` (`Self_X.ps1`) sets it at start, after a new accent, after a change of the design and when the taskbar tone changes. Taskbar and Alt+Tab (`$Form.Icon`) have the tone of the taskbar; the picture in the title bar (`$AppIcon`) has the tone with the higher contrast against the title bar background (`Get-SelfXWindowIconTone`, `TitleBarBg` of the theme). Only the delivered `Brand_Icon` (`Repair.ico`) is replaced; `Test-SelfXIconFollowsAccent` decides by the resolved icon path. The taskbar button (running and pinned), shortcuts, Apps & Features and `SelfX.exe` (embedded icon) show the file icon `Repair.ico`, the pink tile with the white wrench, also with the accent *Blue*: with the relaunch icon of `SetWindowIdentity` the taskbar shows that icon for the button whether SelfX runs or not (measured on Windows 11 build 26300; Microsoft Learn, System.AppUserModel.RelaunchIconResource). In the high contrast mode the wrench of the title bar has the caption text color of Windows (B68). |
| Start page | One scrolling column. *Status head:* one sentence about the device and at most one recommendation (*Have a look now*, opens *Device status*), with color, symbol and text and as a live region. Its data are the status rows of the cache (`STATUS`, the same as the device status page); it sends no request of its own. "… that I can fix" only when every problem has a repair that SelfX can start now (not blocked, not only a page of the Settings app) and the service answers, else "… that you should look at". "Your device is fine" only when every row is OK; with unknown rows "I could not check n items". The recommendation moves below the sentence when it would take more than half of the width. *Search* with the label *What is not working?*: the text is split into words (at most 8); a solution matches when every word is part of its name, its short text or one of its search words (`Catalog/Search` of the language file, in all 24 languages; a language without its own words uses the English ones). Case does not matter, at most 100 characters; the text stays in the window and is never logged. A word without a letter or a digit is left out (signs and invisible characters, which the comparison of the culture ignores); a search of only such words counts as empty. When no solution fits all words of a search with more than one word, the list shows the solutions that fit at least one word (`Partial` of `Get-SelfXActionView`, words of `Get-SelfXAnyWords`, hits of `Get-SelfXActionWordHits`, each text read once): a word that fits more than half of the offered solutions is left out, but only from 10 offered solutions on; order: number of matching words, then rarer words first (sum of log(solutions / solutions that the word fits), rounded), then the order of the lists. A hint says so (`Search_Partial_Text`, with *Clear the search* and, when shown, *Help and support*); a pointer to the device status stands above it. With one word or without any hit nothing changes. Without a hit a hint (live region) with *Clear the search* and, when shown, *Help and support*; a search that finds a repair of the device status (`Fix_<Id>`, for example *Disk full*) also points to that page. *Problem chips:* a fixed list in the code (`$Global:SelfX_ProblemChipIds`), texts from the language files (`Problem_Chip_*`, one of the search words of the language). A chip only puts its text into the search and starts nothing; a chip whose text finds no solution on this device is not shown; the chosen chip is "selected" for screen readers. *Show more solutions (n):* the simple solutions of the catalogue (`Quick_Solution`) are shown, the more specific ones (`Detailed_Solution`) below them on request; solutions with the same name and script are shown once, with the search words of all of them. Entries with `Part_Of` have no row of their own: the simple solution with the same script and `Context` stands for them (`Get-SelfXActionOwners`; otherwise the entry keeps its row). The search compares every entry on its own, shows the row of its solution at the place of the first hit (`Get-SelfXOwnerRows`) and names up to three entries that fit there and the number of the further ones (*Also for*; none for a general search such as *teams*). The service does not read `Part_Of`. The search always finds both lists. `Default_Solution_Mode` `Detailed` opens them at the start. *What does this solution do?* opens What and Why of the text group of the solution (`Plain`) in its row, and the further lines of the catalogue explanation. While scrolling, the start page keeps 6 pixels above and below the focused element in view (focus ring). | Without a device status (terminal server, `TerminalServer_Health`, `Show_Status_Page` `False`): a neutral sentence without symbol, color and recommendation. No data yet: "I am checking your device". Service not reachable or only unknown rows: "I cannot read the state of your device right now". |
| Guided run | `Sources\SelfXFlow.ps1` holds pure functions only (no window, no device access, tested with tables in `Test-GuidedRun.ps1`): the state of a run per row (Idle, Confirm, Running, Checking, Result; `Step-SelfXFlow`), the kind of result per answer of the service (`Get-SelfXFlowResult`), the phases, the line above the pages, the bars of *Free up space* and the connection chain. *Start* and *Fix* open a confirmation in the row instead of a dialog: what happens, what stays, what can be lost and how long (text group `Plain` of the language file, else the text of the catalogue), a shield line for actions through the service, the hint of `SelfXDisturb.ps1` as its own warning line, a button *Yes, …* (field `Yes`), no default button; Escape cancels and gives the focus back to *Start*. One confirmation at a time, every start button is locked while it is open; typing in the search, a chip, *Show more solutions* or another page closes it. Phases only from what the window knows itself (the pipe reports no progress): confirmed, running with the time so far and the expected duration, checking the result (only when a status check follows), result. No percentage, no stop button, no request to stop: a started action runs until it ends or the service ends it at its time limit. Kinds of result: success (`DONE 0`), partly (*Free up space* with a failed SYSTEM part), failed (`DONE` ≠ 0, `ERROR`; ticket first, Copilot Chat beside it only where it is offered, try again), time-out (`TIMEOUT`), busy (`BUSY`), not possible (`OtherSessions`, `TerminalServer`, service not reachable, requirements of the search rebuild), not needed (`NotNeeded`, app no longer failed) and attention (quick scan found threats). Busy, not possible and not needed changed nothing and show "I changed nothing." without phases. The run ID of protocol 1.3.0 is shown after a failure and a time-out, checked again (`Get-SelfXFlowRunIdText`); the text of an answer of the service is only logged. Actions through the service are locked while the service does not answer `PING` (checked again once a minute). The name of a System script goes into the background runspace as a variable. The confirmation changes only the way to the start: the service still checks every request (catalogue, context, `OtherSessions`). A start that the window cannot make itself (script not found or not listed, process or runspace not created, link not opened) ends at once with the status `NotStarted`: failed, "I changed nothing.", no check phase, ticket and try again; every return of the three start functions ends its flow first (static test). *Free up space* after its part of the user is *partly* for every status but success (never "I changed nothing."). The texts of a repair (group `Fix_<Id>`) are used only when the card runs the standard script of the project (`Get-SelfXRepairTextGroup`); another script of the company gets the neutral confirmation. The report e-mail decides kind and next steps by its status. The line above the pages shows symbol and color of the kind of the result and is a live region; a result is announced once (focus or live region). A confirmation of a card that went away is closed; no language change while a user action or a guided run runs. An open confirmation is scrolled into view as a whole, with the head of its row when both fit (`Get-SelfXRevealOffset`), after the focus is on its question; a frame in the color of the focus ring marks it while the keyboard is in it. A row that is not drawn yet is tried again after the next render, at most five times (`Get-SelfXFlowFocusStep`), then one log line. A request of a second start (value `ShowPage` of the user) is read once and removed, an old one is removed at the first start; *Send logs* opens its confirmation in the list of solutions and a second request keeps an open confirmation (`Get-SelfXPageRequestAction`). After a solution of the list with the result success, partly or page opened the row asks *Did that help?* (`Get-SelfXFollowUp`; not for reports, the quick scan, the restart, the disk check, the company settings and the Intune service, where the answer is not known yet). *No* names the next solution from a fixed table by text group (`Get-SelfXNextSolution`): only rows the device offers, never one that already ran, none through the service while it does not answer; its button opens the normal confirmation, without a next solution the ticket is the next step. The attempts of the window (at most 8, `Add-SelfXAttempt`) stay in memory and go only into a ticket the user sends; the user log has a line with the answer. Nothing of it goes to the service. | A company action without a text group shows the text of the catalogue only. Without the ticket function the next step after a failure is *Help and support*. |
| Copilot clipboard | With `Copilot_Clear_Clipboard` the copied text carries a random marker (`CopilotClipboard.ps1`). A timer of the window empties the clipboard after the set time only while that marker is on it; closing the window (also when it ends with an error) does the same check once (`Clear-SelfXClipboardOnClose`, B66). The clipboard is never read beyond the marker, the log names only the result. | Clipboard locked by another program: tried twice, then a warning; the window closes anyway. |
| Help window | Rows from `Get-SelfXHelpEntries` (pure function, kinds `Ticket`, `Remote`, `Copilot`, `Contact`): the ticket highlighted, then remote help as a quiet line, Copilot Chat, then the contacts as quiet rows without a card below a heading; empty values are left out. Remote help has one decision and one start for the tile in *System information* and the row: `Get-SelfXRemoteHelpOffer` (tools switch, mode from Windows, `TerminalServer_RemoteHelp` on a terminal server, Remote Help from `Get-SelfXRemoteHelpPath`, else Quick Assist; on a terminal server Quick Assist only as System32 file or Store app of Microsoft) and `Start-SelfXRemoteHelp` (checked file, `quickassist.exe` of System32 or the fixed address `ms-quick-assist:`; no argument; any other tool starts nothing). The remote help button stands below its sentence with wrapping text. A failed start from the help window shows a plain sentence in the row (`Support_Remote_Failed`, live region; only the type of the error goes to the log), not in the message bar behind the modal dialog. Signed-in user only; nothing goes to the service. | A hidden tile means no row. On a terminal server without `On` or without an installed tool: neither, a log line, no message. |
| Design tokens | Colors in `Sources\Branding.ps1` (light, dark anthracite, dark night blue), accents Pink and Blue in `Sources\SelfX_Styles.xaml`, radii and the focus ring as constant resources at the start of `$Global:SelfX_StylesXaml`, the type ramp of Windows 11 (12, 14, 20, 28) and the minimum sizes (40, 44, 48) as numbers in the theme dictionary (`Set-SelfXTypeResources`). Distribution 60-30-10: calm areas, structure, accent. The package wizard reads the same styles and colors. | – |
| Contrast | WCAG 2.x (`Get-SelfXContrastRatio`, sRGB linearized). Text and symbols reach 4.5:1, borders of controls and the focus ring 3:1. Text and symbols in the accent or a company color (`AccentText`, `InfoIcon`) are mixed towards white (dark) or black (light) until they reach it; the borders of the accent and run buttons (`PrimaryBorder`, `RunButtonBorder`) until 3:1. The areas keep the configured color: the meaning and the order of the `Brand_*` settings do not change. Text on a colored area is white when white reaches 4.5:1, else black. `Test-ThemeContrast.ps1` checks every pair, also for 100 random company colors. | – |
| High contrast mode | All colors come from the system colors of Windows (`New-SelfXHighContrastColors`): every area is the window color with a border in the window text color, states differ by symbol and text. No accent, no company color (also not as caption color), no Mica. The title bar takes the caption colors of the contrast theme (Windows draws it in its caption color, not in the window color): title text and wrench in the caption text color, active and inactive (`Get-SelfXHighContrastCaption`, redrawn when the window is activated or deactivated, B68). Checked every 2 seconds. | – |
| Keyboard | Every function can be reached with Tab; a focus ring of two colors (independent of the branding) on every control, drawn outside the element. Ctrl+F goes to the search, Escape cancels an open confirmation, else empties the search or closes the message bar, F1 opens *Help and support*. Dialogs keep Tab inside, have no default button in the confirmation (Enter on the focused button still works, Escape cancels) and give the focus back to the element that opened them. | – |
| Screen readers | Every button with a symbol or a template has a name from the language file (`AutomationProperties.Name`; WPF finds no name in a template). A templated button takes its name from the row or card object (`RunName`, `InfoShowName`, `InfoHideName`, `FixName`, `CheckName`: the solution or card name with the keys `Action_*_Named` and `Card_*_Named`), and an `ItemContainerStyle` gives the list items (solutions, device status, system information, connection chain) a name and help text, because WPF otherwise reads the text of the data object. The status icon is shown with an empty tooltip and gets its text afterwards (`Show-TrayIcon`); a new text is only set. Measured on Windows 11 26H2 (build 26300), the name of a status icon is the tooltip it was shown with, followed by the current one; hiding the icon for each text would move the keyboard focus to the next icon. After a restart of explorer.exe the icon is added again: on the window of `SelfX.exe` with an empty tooltip first (`SelfXTrayIcon`), as the fallback icon of PowerShell by Windows Forms with its current text. The message bar, the result of the device status, the status head of the start page, the state of the system information and "Running…" of an action are live regions. Page titles are headings of level 1, card titles of level 2, dialogs are marked as dialogs. Every status shows color, symbol and text. The list of solutions is filled again through `Update-SelfXActionRows` after every change and search (an empty pass, never `Items.Refresh`): WPF keeps the peers of the rows and would hand the old peer to the same row object, and UI Automation would see no buttons, confirmation, phases or result in the rows. The empty pass drops the kept peers; a peer that a client still holds (a screen reader on *Start*) comes back with its state reset and shows the new row. Text boxes in dialogs are named by their label (`AutomationProperties.LabeledBy`); the description boxes of the ticket and Copilot Chat have the introduction of their dialog as help text. The ticket and Copilot Chat open with the keyboard in their first text box, and Copilot Chat puts the keyboard on the first element of each step it shows (never a button). The status cards are built as new objects each time, so they get new peers too. | – |
| Text size | WPF does not follow the text size of Windows. SelfX reads `TextScaleFactor` (`HKCU\Software\Microsoft\Accessibility`, 100 to 225, any other value 100) at the start and every 2 seconds and multiplies the type ramp and the minimum sizes. The symbols of the navigation, the search, the information buttons, the status head, the hint bar and the button *Help and support* grow with the text (`IconNav`, `IconNavBox`, `IconSmall`, `IconSearch`, `IconClear`, `IconDot`, `IconStatusHead`, `IconBar` of the ramp); the other symbols keep their size. Texts have no fixed height. The navigation is at least 220 pixels wide (280 from a text size of 200 %) and wider when the longest word of one of its texts needs it, so no word breaks inside itself; when it would take more than 40 % of the window it shows only the symbols, as it does below 900 pixels. This narrow navigation is as wide as the symbols of its shown buttons need (62 pixels at 100 %, 82 at 200 %). Japanese and Chinese text without spaces counts per character (WPF breaks it between characters); Thai counts as a whole word, because WPF breaks it at any character, so the navigation may show only the symbols there at a large text size. When the counter of the device status appears or gets another number of digits, the window lays the navigation out again. | Missing or invalid value: 100 %. |
| Motion | Turning symbols only when Windows has animation effects on and no contrast theme (`SystemParameters.ClientAreaAnimation`, `HighContrast`, followed while the window is open); otherwise a resting clock next to "Running…". | – |

The window methods of `SelfXNative.dll` act only on a window of the calling process (`GetWindowThreadProcessId`) and never throw.
`AllowForeground` passes the right of the status icon to set the foreground window, which Windows gives it for a click of the user,
to exactly one other process of the same session (`AllowSetForegroundWindow`, `ProcessIdToSessionId`): the open SelfX window or the
process that was just started. It never passes `ASFW_ANY`; Windows takes the right back with the next input of the user. The window
writes its process ID and its start time into `HKCU\Software\SelfX` (`WindowProcessId`, `WindowProcessStart`) and removes them when it
closes. The status icon uses them only for a running `pwsh` of its session that is not the icon itself and started at exactly that
time, so a value left over after an update or a crash never points to another process. An open window gets the request directly
(value `ShowPage`, then the event `Local\SelfX.Gui.Show`, the same way as a second start) and answers within half a second; PowerShell
starts only when no window is open.

### Identity of the status icon

Windows names a notification area icon in *Settings > Personalization > Taskbar > Other system tray icons* after the program
that owns the window of the icon, and keeps one setting ("show the icon") per program and icon ID. Measured on Windows 11 26H2
(build 26300): with the icon on a window of `pwsh.exe` the entry is "PowerShell 7" and is shared by every PowerShell script with
an icon; an AppUserModelID of the process changes neither the name nor the entry; a GUID (`NOTIFYICONDATA.guidItem`) gives an
entry of its own but keeps the name; the same icon on a window of a program with the file description "SelfX Service" gives
"SelfX Service", also when PowerShell adds it. The messages of the icon go only to the window it was added with.

So `SelfX.exe /tray` (file description "SelfX Service") stays running while the status icon runs. It creates a hidden window,
starts PowerShell with its handle in `SELFX_TRAY_HOST` (a value of its caller is removed, never passed on) and ends when
PowerShell ends. `SelfX_Tray.ps1` reads the number (`Get-TrayHostHandle`: a positive whole number only), removes it from its
environment and creates `SelfX.SelfXTrayIcon` of `SelfXNative.dll`. The class accepts the window only when it belongs to another
process of the same session whose program file is `SelfX.exe` next to the script (`QueryFullProcessImageName` with
`PROCESS_QUERY_LIMITED_INFORMATION`), and only when the host accepts the hidden window of the class within 2 seconds
(`WM_APP + 0x101`). The host accepts only a window of the PowerShell process it started (process ID compared, on registration and again before
every callback; a window of another process is dropped) and passes only the
callback message of the icon (`WM_APP + 0x102`) on to it, after it let exactly that process set the foreground window
(`AllowSetForegroundWindow`; Windows gives that right to the owner of the icon for a click, the status icon needs it for its menu
and passes it on to the SelfX window). The icon uses the fixed GUID `7b7b30be-56b0-40e1-a37d-449e68944dc9` and
`NOTIFYICON_VERSION_4` (menu also by keyboard, `WM_CONTEXTMENU`). Enter and Space on the icon and a single click send
`WM_LBUTTONDOWN`, `WM_LBUTTONUP` and `NIN_SELECT` (`0x400`); a double click sends `NIN_SELECT`, `WM_LBUTTONDBLCLK` and `NIN_SELECT`
again (measured on Windows 11 26H2, build 26300; `NIN_KEYSELECT` never came). Each of them opens the device status, once within the
double-click time of the user or at least 1 second (event `Select`). Every change of the icon (new image, notification) sends the tooltip along: without it Windows leaves the name of the icon for screen readers empty (measured). The handlers of the icon log the type of an error; Windows keeps the choice of the user as long as path and GUID
stay the same (`NOTIFYICONDATA`, Microsoft Learn), so it stays after an update. A new path needs a new GUID; the GUID above belongs to `%ProgramFiles%\SelfXService`. `Tray_Pin_Icon` finds the entry by its GUID; without the GUID by the program file, also when Windows stores it with the GUID of a known folder in front (`{6D809377-…}\…` = `FOLDERID_ProgramFilesX64`; `ConvertTo-TrayEntryPath` knows Program Files, Program Files (x86), Windows and System32, KNOWNFOLDERID in Microsoft Learn). Without a matching entry after 20 seconds it writes one information line. When it has just set a new entry to "shown", Windows moves the icon next to the clock and names the new button after the tooltip of that moment, followed by the current one (measured on build 26300, first start after the update); the status icon then adds the icon again once, with an empty tooltip first. The same happens when the user moves the icon between the overflow and the place next to the clock in the Windows settings (measured on build 26300, both ways): every 10 seconds the icon reads `IsPromoted` of its own entry (by GUID, without the GUID by the program file; it never writes it) and adds itself again once when the value changed (`Update-TrayPromotedWatch`, log line "Status icon moved by the user"). When `SelfX.exe` ends while the icon runs, the icon of PowerShell is a new entry: `Tray_Pin_Icon` gets 20 seconds from the fallback (`Tray_Pin_Start`), with the same adding again and the same log line as at the start.
Restarts of the icon (update, new language) and the switch in SelfX > Settings go through `SelfX.exe /tray`; `Install.ps1` and
`Uninstall.ps1` end `SelfX.exe` of the install folder with the windows and icons.

**Front when opening (B57).** When no window is open, the icon starts `Self_X.ps1` hidden (`CreateNoWindow`) and passes its right to set the foreground window to exactly that process. Measured on build 26300: 1 to 10 ms after the start Windows refuses it with error 87 (the process is not ready yet), 100 ms later it accepts it. `Invoke-SelfXForegroundGrant` therefore asks again for the same process only, while the answer is 87, at most 10 times 100 ms apart (about one second in which the icon does not react); every other error ends at once. The right lasts until the next input of the user (`AllowSetForegroundWindow`, Microsoft Learn). The log line says True only when Windows accepted it, otherwise False with the error code (0: refused by `SelfXNative.dll`, for example another session). WPF shows the hidden started window without activating it, also when it may come to the front (no keyboard focus, no taskbar button), so the window activates itself once at its first rendering when it is not active; without the right Windows only flashes its taskbar button. `ASFW_ANY` is never used, and no new message or pipe is involved.

**Notice after an update (B55).** `Install.ps1` ends an open window and starts only the icon again, so the window does not
come back. On tick 25 after its start (after the last possible new adding of the icon on tick 22) the icon compares `ToolVersion`
of `SelfX.Code.json` (`Get-TrayToolVersion`: plain text of at most 30 characters `0-9 A-Z a-z . -`, a file of more than 1 MB or
invalid JSON gives nothing) with `HKCU\Software\SelfX\LastSeenVersion` (`Get-TrayUpdateNotice`, a pure function). Another
version: one notification with the text `Tray_Updated_Text`, nothing else; the window is never opened, no process is started.
Nothing stored: no notice, the version is stored (a user who never used SelfX). `Uninstall.ps1` keeps `HKCU`, so after an
uninstall and a new installation of another version the notice comes. Unreadable version: nothing is changed. Notifications
off (`Tray_Notifications` or the user): no notice, the version is stored. With the icon hidden
(`HKCU\Software\SelfX\TrayIcon` = `0`) the icon ends at once: no notice, the version is not stored, and the notice comes
late when the user shows the icon again. The version is stored before the notification, so a
restart of the icon cannot show the notice twice. The value is written and read by the user himself and decides about this one
notification only. A later change of the update (for example the atomic update) has to keep three things: the icon is
started again after the update in every session, `ToolVersion` stands in `App\SelfX.Code.json`, and `Install.ps1` does not touch
`HKCU\Software\SelfX\LastSeenVersion`. Tests: `Test-TrayUpdateNotice.ps1`.

Everything runs as the signed-in user; there is no new boundary of rights. Another process of the same user can send messages
to the hidden windows, as to every window of that user; it gains nothing it could not do itself.

| Case | Behaviour |
|---|---|
| Started directly through PowerShell (no `SELFX_TRAY_HOST`), invalid number, `SelfXNative.dll` not loaded, window refused | Former icon of Windows Forms on a window of PowerShell ("PowerShell 7" in Settings), one log line |
| Windows refuses the GUID (the GUID is registered for `SelfX.exe` in another folder) | Icon ID 1 on the window of `SelfX.exe`: still "SelfX Service", the setting follows the path |
| `SelfX.exe` ends while the icon runs | Within 10 seconds the icon is shown again as the icon of PowerShell, warning in the log |
| `CreateWindowEx` fails in `SelfX.exe` | PowerShell is started as before and `SelfX.exe` exits |

## Files whose class is open

The mapping above was checked against the files of the repository and against
`Get-SelfXFileClass`. These points cannot be settled without a further rule:

1. **Files outside the installed set:** `Install.ps1` verifies the lists, so it cannot be listed in
   a list it verifies. `Detection.ps1` is a template: the build replaces the placeholder
   `__SELFX_CODE_HASH__` and `__SELFX_CONFIG_HASH__`, so every package has its own copy. `README*.md`, `Service\*.cs`,
   `Bin\SelfXSessionStarter.dll` and `Bin\SelfX.Binaries.json` are shipped but not installed and
   are not in the lists today.
2. **Company files in project folders:** settled. The list of names of the project tells a
   project file from a company file in the same folder (see above).
3. **Libraries from `Bin`:** settled. Every library folder holds only its own DLL, so every name is in the
   list of the project; the licence texts have fixed names too (see above).

## Folder layout

**Today.** The two lists separate the files logically; the folders `App` and
`Config` separate them physically. The repository keeps the folder `Sources`;
`tools\New-SelfXIntuneWin.ps1` sorts its files into `App` and `Config` by their file class
(`ConvertTo-SelfXPackageLayout` in `tools\SelfXPackage.Common.ps1`). A file without a class stops
the build.

```
Package                                   Device (%ProgramFiles%\SelfXService)
+- Install.ps1  Uninstall.ps1             +- App\     (code only)
+- Detection.ps1                          |   +- SelfXService.exe  SelfX.exe  Uninstall.ps1
+- Bin\       (programs, build record)    |   +- *.ps1  Scripts_to_run\  HealthChecks\  Languages\
+- Service\*.cs (sources of the programs) |   +- Licenses\  Audio\  Disturb\  Native\  Search\  Repair.ico  logo.png  icon_systray.ico
+- App\       (code of Sources)           |   +- SelfX.Code.json
|   +- SelfX.Code.json                    +- Config\  (configuration only)
+- Config\    (configuration of Sources)      +- *.xml  Branding\  own Scripts_to_run\, HealthChecks\, Languages\, Texts\
    +- SelfX.Config.json                      +- SelfX.Config.json
                                          (rights unchanged: users read and execute only, S-1-5-32-545)
```

- The names in both lists are relative to their own folder (`App` or `Config`), so they are the same
  as before. `Install.ps1` puts the programs and libraries of `Bin` and `Uninstall.ps1` into `App`.
- **One resolver.** PowerShell: `Sources\SelfXPaths.ps1` (`Get-SelfXConfigPath`, `Get-SelfXImagePath`,
  `Resolve-SelfXScriptPath`); the service: `GetConfigRoot`, `GetConfigFilePath` and `ResolveScriptPath`
  in `Service\SelfXService\SelfXService.FileCheck.cs`. The configuration folder is `Config` next to the code folder when the code
  folder is named `App`; otherwise (the folder `Sources` of the repository) it is the code folder
  itself. No environment variable, registry value or request takes part in this decision.
- The service loads the catalog, `Health_Config.xml` and `Tool_Config.xml` only from `Config` and
  the scripts of the project only from `App`. A script below `Config` (company code) is started only
  when the catalog or `Health_Config.xml` names it **and** `SelfX.Config.json` lists it with the
  SHA256 that the file has now, also with `Service_FileCheck` = `Audit`. A script of the project with
  the same name always wins. `HealthStatus.ps1` applies the same rule to own health scripts.
- The file check compares `App` with `SelfX.Code.json` and `Config` with `SelfX.Config.json`; a file
  is accepted only in the folder of its list. `%ProgramFiles%\SelfXService` itself may hold nothing but
  `App`, `Config` and `System` (an empty folder that a running program still uses is allowed).
- **Private copy for SYSTEM.** Anyone who may read a file can open it so that nobody else can read it, or lock a part of it; a
  standard user could so stop every SYSTEM action of all users. So `Install.ps1` writes a second copy of `App` and `Config` into
  `%ProgramFiles%\SelfXService\System\App` and `System\Config`, which only SYSTEM and administrators can open (rules by SID, not
  inherited, owner SYSTEM or Administrators). Every folder and file there is created with these rights in the same call. Users read
  `App` and `Config` (window, status icon, catalog, language files); the service reads, checks, pins and starts only `System\App`
  and `System\Config` (`GetSystemCodeRoot`), with the same lists. Before every start it checks, besides the rights of the
  installation, that no other identity has any allow rule in `System` (also one only for child items), that nothing there is a link
  and that its owner is trusted (`IsSystemCopyPrivate`, event 4005 and nothing starts otherwise, also with
  `Service_FileCheck` = `Audit`). Of `App` and `Config` it reads only their rights, which a lock cannot block. A lock of a user
  can still block PowerShell 7 itself, the window and the copies of an update or of `-ConfigOnly` while they run; these stop with
  exit code 1618 and Intune tries again.
- Images in `Tool_Config.xml`: `Branding\...` is in `Config`, another relative value is a default
  image in `App`, a full path is used as it is.
- **Migration.** An installation in an older layout (everything directly in
  `%ProgramFiles%\SelfXService`) is moved out completely by the update before the new `App` and `Config` are moved in;
  there is no mixed state. `Uninstall.ps1` removes both layouts.
- **Update with a way back.** `Install.ps1` builds and checks the new `App` and `Config` in `%ProgramFiles%\SelfXService.UpdateStage`
  while the old version runs, then stops the service and exchanges the content of the install folder by renames (the old content
  goes to `SelfXService.UpdateOld`, with `SelfX.Update.json`: layout, trust anchor and version in Apps & features of before, flushed
  before the first move). The service stays registered when its path is the same and it runs as LocalSystem in its own process.
  A failure puts the old content, the anchor and the service back in two phases (`SelfX.Update.json` becomes `SelfX.Undo.json`
  once every new entry is out, so a later run never takes the old files for new ones). The update is complete when the empty
  protected folder `SelfXService.UpdateDone` exists. The work folders are next to the install folder (the service refuses anything
  besides `App`, `Config` and `System` inside it), have fixed names and give users no right from the moment they are created (users get
  their read rights on `App` and `Config` after the exchange and after the check of the files); a work folder
  that is a link, not owned by SYSTEM or administrators, or writable by others is never used. Nothing in them runs: the service
  starts only from `%ProgramFiles%\SelfXService\System\App` and `System\Config`. Details: [Installation](Installation.md#update-with-a-way-back).
