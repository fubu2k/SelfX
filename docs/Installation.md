# Installation

**English** | [Deutsch](de/Installation.md)

This guide shows step by step how to prepare **SelfX Service**, deploy it with Microsoft
Intune and check it. It is written for administrators. You do not need programming skills.

![Troubleshooting page of SelfX Service](images/selfx-home-light-pink-en.png)

## Contents

1. [The most important points](#the-most-important-points)
2. [Requirements](#requirements)
3. [Step 1: Get the release](#step-1-get-the-release)
4. [Step 2: Create the package](#step-2-create-the-package)
5. [Step 3: Set up in Intune](#step-3-set-up-in-intune)
6. [Step 4: Test](#step-4-test)
7. [Update to a new version](#update-to-a-new-version)
8. [Uninstall](#uninstall)
9. [Optional building blocks](#optional-building-blocks)
10. [Background: what the installation does](#background-what-the-installation-does)
11. [Troubleshooting](#troubleshooting)
12. [Deployment checklist](#deployment-checklist)

## The most important points

- SelfX Service is installed **once per device** and runs on-premises.
- You do not need the .NET SDK or NuGet packages. The payload archive of a release contains the finished programs.
  Nothing is compiled on the devices.
- The devices need **Windows 11 25H2** (build 26200 or newer), the **.NET 10 runtime (x64), 10.0.16 or a newer 10.0 patch**, and
  **PowerShell 7.6 as MSI**, both machine-wide (how to install them: [Requirements](#requirements)). Terminal servers with **Windows Server 2022 or 2025** are supported too; they are
  installed without Intune (see [Windows Server](#windows-server-terminal-server)).
- Always deploy the **whole package**, never single files.
- The version number in `SelfX Service\Version.txt` and the value `$ExpectedVersion` in
  `Detection.ps1` must be **the same**. Otherwise Intune does not detect the update. The version
  is a property of the code: the build writes it into `SelfX.Code.json`; the settings file
  `Tool_Config.xml` does not carry it.
- If PowerShell 7 is missing, SelfX is still installed. If the .NET runtime is missing, nothing is changed and Intune tries again
  (exit code 1618). Neither disturbs Autopilot, as long as none of the three apps blocks the status page.
- A security update of .NET needs no new SelfX package: Microsoft Update or WSUS brings it, and the service restarts by itself to use it.

## Requirements

**On the devices:**

| Requirement | Details |
|---|---|
| Windows 11 25H2 (build 26200) or newer, 64-bit, or Windows Server 2022 or 2025 with Desktop Experience (build 20348 or newer) | On older versions, on Server Core, on a domain controller and on Windows Enterprise multi-session the installer stops before it changes anything. On Windows Server SelfX works as on a terminal server. |
| PowerShell 7.6 (LTS) as **MSI**, machine-wide | Path `%ProgramFiles%\PowerShell\7\pwsh.exe`. How to install it: see the box below. The Store version (MSIX) does not work. |
| Windows PowerShell 5.1 | Part of Windows. Intune starts `Install.ps1` and `Uninstall.ps1` with it; they go on in PowerShell 7 as soon as it is there and stay in 5.1 only without it ([Which PowerShell runs the installation](#which-powershell-runs-the-installation)). `Detection.ps1` runs in it. |
| .NET 10 **runtime** (x64), 10.0.16 or a newer 10.0 patch, machine-wide | Folder `%ProgramFiles%\dotnet`. The service and the starter use it; SelfX does not bring, download or install it. Only the ".NET Runtime" is needed, not the Desktop Runtime, ASP.NET Core or the SDK. .NET 8, 9 or 11, a preview and the x86 version do not count. How to install it: [3.3](#33-net-10-runtime-as-its-own-win32-app). |

> [!IMPORTANT]
> **Install PowerShell 7 exactly like this. SelfX does not work with any other kind of installation.**
>
> 1. **Package:** the MSI file `PowerShell-7.6.x-win-x64.msi` (LTS, minimum 7.6.0) from Microsoft. Not the
>    Microsoft Store, not an MSIX package. `winget install Microsoft.PowerShell` installs the MSIX since
>    7.6.0; with WinGet only `--installer-type wix` gives the MSI.
> 2. **Machine-wide in the default folder** `%ProgramFiles%\PowerShell\7`. Do not set `INSTALLFOLDER` and do
>    not change the rights of the folder: only SYSTEM, administrators and TrustedInstaller may change it,
>    otherwise the installation of SelfX stops.
> 3. **Command** (Intune Win32 app, or by hand as an administrator):
>
>    ```text
>    msiexec.exe /package PowerShell-7.6.x-win-x64.msi /quiet DISABLE_TELEMETRY=1 USE_MU=1 ENABLE_MU=0
>    ```
>
> 4. **Before SelfX:** in Intune as a dependency of the SelfX app with *Automatically install* = Yes
>    ([3.2](#32-powershell-7-as-its-own-win32-app)). Without PowerShell 7 SelfX is installed, but starts no
>    action until PowerShell 7 is there.
> 5. **Keep it updated:** `USE_MU=1` lets Microsoft Update or WSUS update PowerShell 7. `ENABLE_MU=0` leaves the
>    switch for Microsoft Update itself to your policy ([3.3](#33-net-10-runtime-as-its-own-win32-app), *Updates*). These
>    updates can come up to two weeks after the release and as optional updates. For an urgent
>    fix deploy the new 7.6 release as a new version of the Win32 app.
>
> Good to know: Microsoft publishes **no MSI from PowerShell 7.7 on**; 7.6 LTS is supported until
> 14 November 2028. The PowerShell 7 that Microsoft plans to ship with the next Windows version is an MSIX
> package; it does not count for SelfX (state of December 2026).

**On the admin machine (not on the devices):**

| Requirement | Details |
|---|---|
| Windows computer | A normal administrator workstation is enough. |
| `SelfX-Service-<version>-payload.zip` from the release | The payload archive with the finished programs (see "Step 1"). |
| `IntuneWinAppUtil.exe` | The Win32 Content Prep Tool from Microsoft. |

## Step 1: Get the release

1. Download `SelfX-Service-<version>-payload.zip` and `SHA256SUMS.txt` from the release page on GitHub.
2. Check the hash of the archive and compare it with the entry in `SHA256SUMS.txt`:

   ```powershell
   Get-FileHash .\SelfX-Service-<version>-payload.zip -Algorithm SHA256
   ```

3. Unpack the archive into a folder of its own.
4. Put `IntuneWinAppUtil.exe` (Microsoft Win32 Content Prep Tool) in a folder, for example `C:\Tools\IntuneWinAppUtil.exe`, and note the path. Get the file on a computer **with** internet access from the official repository <https://github.com/microsoft/Microsoft-Win32-Content-Prep-Tool> and transfer it to the admin machine. The packaging script checks the Microsoft signature.

## Step 2: Create the package

> **Easier with the wizard:** `tools\Start-SelfXPackageWizard.cmd` (window) or `tools\New-SelfXPackage.ps1` (console) asks questions with recommendations, then builds the package
> in one run (settings, logo, optional signature, packing, detection script, AppLocker and App Control files) and explains the steps
> in Intune. It works on the unpacked **payload archive** of a release, so the .NET SDK is not needed. See
> [Package wizard](Guided-Setup.md). The steps below show the manual way.

Open PowerShell in the folder of the unpacked archive.

1. **Adjust the settings.** Branding, support contacts and features: see [Configuration](Configuration.md).
2. **Adjust AppLocker** (only if you use AppLocker). The script writes
   `build\SelfX.AppLocker.xml`. Take over these rules and delete the rules of the previous
   version before the package reaches the devices. For a **signed** package use publisher rules
   instead, which you set up once ([Set up once instead of per version](#set-up-once-instead-of-per-version)).
3. **Create the Intune package.** Set `-ToolPath` to the path from step 1:

   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\New-SelfXIntuneWin.ps1 -ToolPath C:\Tools\IntuneWinAppUtil.exe
   ```

Result in the folder `build`:

| File | Purpose |
|---|---|
| `SelfX-Service-<version>.intunewin` | The package for Intune. |
| `SelfX-Service-<version>.Detection.ps1` | The detection script for Intune. Upload **this** file, not the copy in the repository. |

The script checks beforehand: the setup file exists, all XML files are valid, `Bin` matches the
source code, the two versions are the same and `IntuneWinAppUtil.exe` has the Microsoft
signature. It uploads nothing to Intune.

**Files of a release:**

| File | Purpose |
|---|---|
| `SelfX-Service-<version>.intunewin` | The package for Intune with the default configuration, for tests. |
| `SelfX-Service-<version>.Detection.ps1` | The detection script of that package. |
| `SelfX-Service-<version>-payload.zip` | The payload archive: the package folder as it is packed (`Install.ps1`, `Uninstall.ps1`, `Detection.ps1`, `Bin`, `App` with `SelfX.Code.json`, `Config` with the default configuration and `SelfX.Config.json`, `Service`), the package assistant and the scripts it calls (`tools`), `LICENSE.md`, `NOTICE.md`, `NOTICE.en.md`, `THIRD-PARTY-NOTICES.txt`. Use it to configure and package SelfX for your company. |
| `SelfX-Service-<version>.sbom.cdx.json` | Bill of materials (SBOM). |
| `SelfX-Service-<version>-admx.zip` | Administrative templates (`SelfX.admx`, `en-US\SelfX.adml`, `de-DE\SelfX.adml`) for group policy and the ADMX import of Intune, with `LICENSE.md`. See [Policies](Policies.md). |
| `SHA256SUMS.txt` | SHA-256 of all other files. The release notes show a command to check them. |

The release notes are short, so the files are near the top: what the device needs, the downloads, the steps *Before you update* of the version and its topics from `CHANGELOG.en.md`, with a link to both changelogs for the details, and the check of the files. Two repository variables control the release workflow: `RELEASE_DRAFT` = `true` creates a draft instead of a published release, `RELEASE_ATTEST` = `false` turns off the provenance attestation of the archive.

## Step 3: Set up in Intune

Open the Microsoft Intune admin center: *Apps > Windows > Add > Windows app (Win32)*. Upload the
file `SelfX-Service-<version>.intunewin`.

### 3.1 App settings

| Setting | Value |
|---|---|
| Install command | `%SystemRoot%\sysnative\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1` |
| Uninstall command | `%SystemRoot%\sysnative\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Uninstall.ps1` |
| Install behavior | System |
| Detection rule | Custom script: `SelfX-Service-<version>.Detection.ps1` from the folder `build` |
| Requirement | Windows 11 25H2, see 3.4 |
| Dependency | App "PowerShell 7", *Automatically install* = Yes, see 3.2 |

The detection reports "installed" only if the version, the registered service, the file
list **and** the trust anchor (`HKLM\SOFTWARE\SelfX\Trust`, written by `Install.ps1`) match. So an
update with changed files but the same version number is also detected. An installation of a
version without the anchor is not detected and is installed again once.

#### Option: pwsh.exe directly

The default stays `powershell.exe` (above). Instead, the install command can start PowerShell 7 itself:

`"%ProgramW6432%\PowerShell\7\pwsh.exe" -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1`

Use it only together with PowerShell 7 as a dependency (*Automatically install* = Yes, [3.2](#32-powershell-7-as-its-own-win32-app)).
Keep in mind:

- When the dependency fails, Intune does not try SelfX. Autopilot without PowerShell 7 does not work this way.
- Intune checks neither the path nor the rights nor the signature of `pwsh.exe` before it starts it. The default way with
  `powershell.exe` checks all three before the restart ([Which PowerShell runs the installation](#which-powershell-runs-the-installation));
  `Install.ps1` checks the rights later in this case too, but by then `pwsh.exe` already runs.
- `%ProgramW6432%`, not `%ProgramFiles%`: the Intune agent is a 32-bit process, and for a 32-bit process `%ProgramFiles%` is the
  folder of 32-bit programs (`Program Files (x86)`); `%ProgramW6432%` is the 64-bit `Program Files` in both cases.

#### Optional: signed package (trust mode signature)

For a package whose files are signed with the code signing certificate of the company, add the
thumbprint of the signing certificate to the install command:

`%SystemRoot%\sysnative\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1 -TrustedSigner <thumbprint>`

- The thumbprint is the SHA1 thumbprint of the **signing certificate** (40 hexadecimal characters,
  no spaces), not the one of the certification authority. Several thumbprints are separated by
  commas without spaces (`-TrustedSigner <old>,<new>`), so a renewed certificate can be allowed
  before the switch.
- `Install.ps1` then installs only when every program and script of the package is signed by one of
  these certificates and the two signed catalogs (`Config\SelfX.Config.cat`, `SelfX.Code.cat`) match
  the package. Otherwise it stops before anything on the device is changed
  ([Architecture](Architecture.md#the-mode-signature-in-installps1)).
- The certificate chain (root and intermediate certificates) must be trusted on the device
  **before** SelfX is installed, also during Autopilot: assign the certificate profile so that it
  arrives first.
- A device that was installed with `-TrustedSigner` refuses an installation without the parameter.
  To go back to an unsigned package, add the switch `-AllowHashMode` once.
- Revocation list: Windows asks the address that is named in the certificate. For devices outside
  the company network it should be an HTTP address that is reachable from the internet. A list
  that cannot be reached does not stop the installation (default setting of Windows) but can slow
  it down; `tools\Measure-SelfXRevocationDelay.ps1` measures this on a test device.
- The package wizard signs the package (page **Signature** of the window, or `-CertificateThumbprint` /
  `-PfxPath` in the console) and writes the install command with `-TrustedSigner`. How to get the
  certificate, how devices trust it and how to change it: [Code signing certificate](Certificate-Guide.md).

**Return codes.** `Install.ps1` and `Uninstall.ps1` end with one of three codes. They are named constants in one block of each
script; the build output and the guide of the package wizard name them too.

| Code | Meaning | Intune type | Examples |
|---|---|---|---|
| 0 | Success | Success | installed, updated, removed; also Autopilot without PowerShell 7 (the installation stays in Windows PowerShell 5.1) |
| 1618 | Transient failure, a new try makes sense | Retry (3 tries, 5 minutes apart) | another run of `Install.ps1` or `Uninstall.ps1`, or a restart of the service for a new .NET patch, is in progress (it holds `<install folder>.InstallLock`), a folder that a running action holds open, a service that does not stop within 60 seconds or does not disappear, files that other programs still hold at the uninstallation, the .NET 10 runtime is missing or too old, the preparation of the data folder did not end within 5 minutes (a program keeps a file there waiting, for example a user's own report) |
| 1 | Every other failure | Failed | invalid package, wrong signature or hash, Windows older than 25H2, unsafe rights of a folder or of the .NET runtime, a machine variable `DOTNET_ROLL_FORWARD*` other than `LatestPatch`, a way back that did not finish, no administrator right, a relative `-InstallFolder` |

A failure of security or validation is never transient: it ends with 1, which Intune does not handle as *Retry*. For an app with the
assignment *Required*, Intune offers it again within about 24 hours when the detection reports it as not installed; a new try comes, but
not at once ([Add, assign, and monitor a Win32 app](https://learn.microsoft.com/intune/app-management/deployment/add-win32), step Detection
rules). Leave the return codes of the app at the Intune defaults and check once on the page **Return codes** that 1618 has the type Retry
and that 1 is not in the list (an unlisted code counts as failed). Microsoft describes the code types (Failed, Hard reboot, Soft reboot,
Retry, Success) on the same page, step Program; the page does not list the default numbers, so look at them in your tenant. A way back
that fails in the same run ends with 1. When a later run continues an interrupted update and its way back stops at a folder or the
service in use, it ends with 1618 and the try after it continues the way back.

Where the reason is: for a failure after the start of the log, the last line of `%ProgramData%\SelfXService\Logs\Install.log` (`Uninstall.log`).
The checks before it (signature, hash, file lists, Windows version, unsafe rights, `-InstallFolder`) write no log; their text is the
output of the command. Intune records the install attempt and its exit code in `AppWorkload.log` of the Intune Management Extension
(`%ProgramData%\Microsoft\IntuneManagementExtension\Logs`, see
[Troubleshoot Win32 app issues](https://learn.microsoft.com/intune/app-management/deployment/troubleshoot-win32)); to read the text of a
check, run the install command in an elevated console.

### 3.2 PowerShell 7 as its own Win32 app

Use PowerShell 7.6 (LTS) as MSI from Microsoft, installed as described in the box under
[Requirements](#requirements). **Minimum version: 7.6.0.** It is the first release on .NET 10 LTS; with an older 7.x SelfX does not start anything as SYSTEM (the installation writes a
warning, the service refuses every start and says why).

1. Download the MSI file (`PowerShell-7.x.y-win-x64.msi`) from Microsoft and package it as a
   **Win32 app**, not as a line-of-business (MSI) app. Mixing both types can fail with
   Autopilot.
2. Install command, for example:

   ```text
   msiexec.exe /package PowerShell-7.x.y-win-x64.msi /quiet DISABLE_TELEMETRY=1 USE_MU=1 ENABLE_MU=0
   ```

   Do not change the installation folder. `ADD_PATH` is not needed. Test the command on a
   test device first.
3. Detection rule: file `%ProgramFiles%\PowerShell\7\pwsh.exe`, file version greater than or
   equal to the minimum version above.
4. With `USE_MU=1` Microsoft Update or WSUS keeps PowerShell 7 current (conditions in
   [3.3](#33-net-10-runtime-as-its-own-win32-app), *Updates*). Deploy a new version of this app when a fix is urgent. A device that was
   installed with `USE_MU=0` gets no updates this way until PowerShell 7 is installed again with `USE_MU=1`.
   The SelfX service keeps the files of PowerShell 7 open, so the MSI stops the service during the update and starts it again. This needs
   no restart of Windows; SelfX actions are not available for about half a minute.
   Settings in `powershell.config.json` for the whole device (`Set-ExecutionPolicy -Scope LocalMachine`, `Enable-ExperimentalFeature
   -Scope AllUsers`) cannot be written while the service runs: use group policy, or run `Stop-Service SelfXService`, make the change and run
   `Start-Service SelfXService`.
5. In the SelfX app under *Dependencies*, add the app "PowerShell 7" with *Automatically
   install* = Yes. Intune then installs PowerShell 7 first.

### 3.3 .NET 10 Runtime as its own Win32 app

The service and the starter use the .NET 10 runtime of the device. **Minimum version: 10.0.16.**

1. Download the installer `dotnet-runtime-10.0.x-win-x64.exe` (*.NET Runtime*, x64) from
   [Microsoft](https://dotnet.microsoft.com/download/dotnet/10.0), check its signature and the SHA512 of the download page, and package it as a
   **Win32 app**.
2. Install command and uninstall command:

   ```text
   dotnet-runtime-10.0.x-win-x64.exe /install /quiet /norestart
   dotnet-runtime-10.0.x-win-x64.exe /uninstall /quiet /norestart
   ```

   Exit code 3010 means success, a restart is pending (Intune: *Soft reboot*, a default return code). Do not change the folder
   and its rights: only SYSTEM, administrators and TrustedInstaller may change it, otherwise `Install.ps1` stops with 1.
3. Detection: a script, because Microsoft Update replaces the version folder. A rule for one fixed version would report the app as
   missing after the first update. Run it as a 64-bit process:

   ```powershell
   $root = Join-Path $env:ProgramFiles 'dotnet\shared\Microsoft.NETCore.App'
   $found = Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue | Where-Object {
       $_.Name -match '^10\.0\.\d+$' -and [version]$_.Name -ge [version]'10.0.16' -and (Test-Path -LiteralPath (Join-Path $_.FullName 'coreclr.dll'))
   }
   if ($found) { Write-Output 'Installed' }
   exit 0
   ```

4. In the SelfX app under *Dependencies*, add this app with *Automatically install* = Yes, next to PowerShell 7.

**Updates.** .NET updates come through **Microsoft Update** or **WSUS**; Windows Update alone does not bring them. SelfX makes no connection for
this and changes no setting.

- Intune: switch on *Allow Microsoft product updates* in the update ring (policy `Update/AllowMUUpdateService`).
- WSUS: approve the product .NET 10.
- Windows Server: without WSUS, .NET is updated automatically only when the DWORD `AllowAUOnServerOS` = 1 is set in
  `HKLM\SOFTWARE\Microsoft\.NET`.
- The value `BlockMU` in `HKLM\SOFTWARE\Microsoft\.NET` (or its sub key `10.0`) must not be set: it switches these updates off.

**The running service.** The service writes the version of its runtime into `SelfXService.log` at every start. Every five minutes it checks for a
newer 10.0 patch. When the patch has been in place for five minutes, its folder is protected and a probe with it works, the service
restarts through the service control manager. It waits until no action or check runs and nobody waits for one. A window that waits
meanwhile tries again by itself. An open window and the status icon go on; the starter uses the new runtime at its next start.
There is at most one restart per version and day. While users keep the service busy without a pause, the restart waits; the next restart
of the device uses the new patch in every case.

**ARM64.** The programs are x64. On Windows on ARM they look for the x64 runtime in `%ProgramFiles%\dotnet\x64`. This was not tested.

### 3.4 Requirement rule for Windows 11 25H2

Check whether the portal offers "Windows 11 25H2" as the minimum operating system. If not, add
a requirement rule of type *Script*: output data type *Integer*, operator *Greater than or equal
to*, value `26200`:

```powershell
[int](Get-ItemPropertyValue -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name CurrentBuildNumber)
```

Older devices then do not receive the app instead of failing with an error.

### 3.5 Autopilot and the status page (ESP)

Autopilot installs apps in any order and must never fail because of SelfX. Therefore:

- Do **not** add SelfX, the .NET runtime or PowerShell 7 to the list of blocking apps of the ESP (*Block device
  use until these required apps are installed* = *Selected*, without these three apps).
- Without the **.NET runtime** the installation changes nothing and ends with 1618. Intune tries three times, five minutes apart, and
  evaluates the app again later (about once a day). With the dependency of [3.3](#33-net-10-runtime-as-its-own-win32-app) the runtime is
  there first. Intune shows only the code 1618; the reason is in the output of the run and, when SelfX was installed before, in the last
  line of `%ProgramData%\SelfXService\Logs\Install.log` (written only while that folder is protected as the installation leaves it). An
  update that was interrupted is finished or rolled back only once the runtime is there; until then the version of before stays as it is.
- A missing PowerShell 7 is only a **warning**. SelfX then starts no scripts, but checks again
  before every start and works as soon as PowerShell 7 is there.
- An **unsafe** PowerShell 7 is a hard stop instead (see the table below).

| Situation on the device | Installer | Service |
|---|---|---|
| Windows older than 25H2 | Stops before any change, exit code 1. An existing installation stays unchanged. | not affected |
| The .NET 10 runtime is missing or older than 10.0.16; only .NET 8, 9 or 11, only x86 or only a preview | Stops before any change, exit code 1618. An existing installation stays unchanged. | does not start; a version up to 3.1.2 brings its own runtime and keeps running |
| The .NET runtime is registered in another folder, is a link, can be changed by normal users (also a folder above it that users may delete), or the probe fails | Stops before any change, exit code 1. | does not restart for this runtime; when the runtime it runs with becomes unprotected, it starts nothing as SYSTEM (R43, event 4021) |
| A machine variable `DOTNET_ROLL_FORWARD`, `DOTNET_ROLL_FORWARD_TO_PRERELEASE` or `DOTNET_ROLL_FORWARD_ON_NO_CANDIDATE_FX` (or the same in the value `Environment` of the service) with another value than `LatestPatch` | Stops before any change, exit code 1. Remove the variable and restart the device. | does not restart itself for a new patch; on a runtime it does not accept it ends at once (exit code 3, event 4023) |
| PowerShell 7 is missing or older than the minimum version ([3.2](#32-powershell-7-as-its-own-win32-app)) | **Warning** in the installation log, the installation continues in Windows PowerShell 5.1. | starts no script and reports the reason |
| The folder `%ProgramFiles%\PowerShell\7` or `pwsh.exe` can be changed by normal users | Stops before any change, exit code 1. | starts nothing |

### 3.6 Assignment

Assign the app to a device group as *Required*. Start with a small pilot group.

## Step 4: Test

Test on a device that is not in production:

1. New installation: the SelfX window, the status icon next to the clock and the shortcuts
   appear.
2. Run an action as a **normal user** (without administrator rights).
3. Update from the previous version.
4. Uninstall and detection.
5. On a device with several users: keep a second user signed in.
6. Installation without PowerShell 7 (warning, SelfX works by itself later) and on
   Windows 11 24H2 (stops with exit code 1).
7. Installation without the .NET runtime (nothing is changed, exit code 1618) and an Autopilot run with all three apps (the
   provisioning must not hang).

When `%ProgramData%\SelfXService` already exists and belongs to another account that keeps it in use (a standard user can create it
before the installation), SelfX does not use it: it creates its data folder as `%ProgramData%\SelfXService.<32 characters>` and notes
the name in `HKLM\SOFTWARE\SelfX\Service` (value `DataFolder`). `Install.log` and the lines below are then in that folder. The foreign
folder stays as it is; delete it by hand once nothing holds it any more. `Uninstall.ps1` keeps the fallback folder (with `-RemoveLogs`
empty) and the value `DataFolder`, so the next installation uses the same folder again.

Check on the device:

```powershell
Get-Service SelfXService
Get-Content "$env:ProgramData\SelfXService\Logs\Install.log" -Tail 20          # as administrator
Get-Content "$env:ProgramData\SelfXService\Logs\SelfXService.log" -Tail 20     # as administrator
Get-Content "$env:ProgramData\SelfXService\Logs\SelfXService.Requests.log" -Tail 20     # as administrator
```

Run the tests of the repository like this (each test ends with exit code 1 if it finds an
error; GitHub Actions runs the same tests for every pull request):

```powershell
Get-ChildItem '.\SelfX Service' -Filter 'Test-*.ps1' | ForEach-Object {
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File $_.FullName
    if ($LASTEXITCODE -ne 0) { Write-Warning "$($_.Name) failed" }
}
```

## Update to a new version

**From 3.1.2 or older:** deploy the .NET 10 runtime first ([3.3](#33-net-10-runtime-as-its-own-win32-app)), then SelfX. Without it the old
version keeps running and the update waits. Before the rollout, change every rule that names `%ProgramFiles%\SelfX` or `%ProgramData%\SelfX`
to `SelfXService` (ASR exclusions, AppLocker and App Control path rules, the published application on a terminal server, the data collection
rule of the inventory, the detection script of Intune Remediations); a rule with the former path can block SelfX after the update. Users must
pin a shortcut on the taskbar again. To go back to an older version, first uninstall the new one with its own `Uninstall.ps1`.

1. Always deploy the **whole package**. The window and the service must fit together.
2. The new version comes with the release. You do not change `Version.txt` or `$ExpectedVersion` yourself.
3. Download the new release (step 1), create the package again (step 2) and replace the AppLocker rules (not needed
   with publisher rules for a package signed by the same certificate, see
   [Set up once instead of per version](#set-up-once-instead-of-per-version)).
4. Upload the new `.intunewin` **and** the new detection script to the same Intune app.
5. Before packaging, check the support contacts in `Tool_Config.xml` and `Health_Config.xml`
   (see [Configuration](Configuration.md)).
6. If only the settings change, a [second package for the configuration](#second-intune-package-the-configuration-only) is enough.

## Uninstall

`Uninstall.ps1` removes the service, `%ProgramFiles%\SelfXService` (with `App`, `Config` and `System`), the shortcuts (the configured name, *SelfX Service* and the old
default name; only plain shortcut files that point to `SelfX.exe` of the install folder), the entry under Apps
& features, the autostart of the status icon, the status cache and the reports. Open SelfX
windows and status icons are closed first. If another program keeps a file open, the uninstaller
tries again for up to 90 seconds. Then it ends with 1618 (try again). While `Install.ps1` runs, or the service restarts for a new .NET patch,
the uninstaller changes nothing and ends with 1618 as well (it holds the same lock `<install folder>.InstallLock`). Without a usable .NET
runtime the delete helper cannot run: a work folder of an interrupted update is then removed only when every entry in it is as `Install.ps1`
creates it (no link, only SYSTEM and administrators may change it); otherwise it stays and a line names it, and an entry in use ends the run with 1618. `App\SelfXService.exe` stays until every other file is gone, so the
next run, or a new installation, can finish the work.

- The logs are kept. With `-RemoveLogs`, the contents of `%ProgramData%\SelfXService` are deleted as well; the empty folder stays,
  and only SYSTEM and the administrators can open it. The folder itself is never deleted: it is protected first and emptied afterwards.
  When it cannot be protected (for example it belongs to another account and is in use), it is not emptied and the exit code is 1.
  When an entry in it stays in use (for example a report that a user holds open), the exit code is 1618 and `App\SelfXService.exe` stays
  for the next run, which finishes the work.
  The same happens when SelfX was uninstalled before without `-RemoveLogs`: the delete helper is gone with the program folder, so
  the folder is not touched and the output says so. Install SelfX again and uninstall it with `-RemoveLogs`, or delete the folder as
  an administrator.
- What a version up to 3.1.2 left in `%ProgramFiles%\SelfX` and `%ProgramData%\SelfX` is removed too, only files of SelfX; its logs only
  with `-RemoveLogs`.
- Settings of single users (`HKCU\Software\SelfX`, `%LOCALAPPDATA%\SelfX`) and the folder of the user in *Downloads*
  (`SelfX Reports`, `SelfX-Berichte` ...) are not removed.
- Without a usable .NET runtime the service, the program and the registration are removed all the same. `%ProgramData%\SelfXService` stays with its
  rights, also with `-RemoveLogs`, because the tool that deletes safely there needs .NET. The output says so; the exit code is 0.
- The .NET runtime is never removed: other programs use it. Intune does not remove dependencies either.
- The result is in `%ProgramData%\SelfXService\Logs\Uninstall.log`.

## Optional building blocks

### Windows Server (terminal server)

SelfX runs on Windows Server 2022 and 2025 with Desktop Experience. There it takes the mode
`TerminalServer` from Windows: only actions for the own session are offered, and the service refuses
the others ([Configuration, Terminal server](Configuration.md#terminal-server-windows-server)).

**Intune cannot install apps on Windows Server.** Only Windows Server Insider Preview builds can be
enrolled in Intune; production servers cannot. Install SelfX by hand or with Configuration Manager:

1. Build the package with the assistant and answer *For which Windows is this package?* with
   `WindowsServer`. The assistant then asks who gets the device status (`TerminalServer_Health`), whether remote help is
   shown (`TerminalServer_RemoteHelp`), whether the status icon starts (`TerminalServer_Tray`) and
   writes the instructions `SelfX-Server-Guide.<language>.txt` instead of the Intune guide. No
   `.intunewin` file is built for it and `IntuneWinAppUtil.exe` is not needed.
2. Install the .NET 10 runtime (x64; [3.3](#33-net-10-runtime-as-its-own-win32-app), also for its updates on servers) and PowerShell 7 (MSI,
   machine-wide; minimum version in [3.2](#32-powershell-7-as-its-own-win32-app)) on the server.
3. Copy the folder `package` of the output folder unchanged to the server or to a share that only
   administrators can change. Users may only read it: `Install.ps1` checks every file against the file
   lists, but whoever can change the share can also change the lists.
4. In an elevated 64-bit Windows PowerShell in that folder:
   `%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1`
   (with `-TrustedSigner <thumbprint>` for a signed package). Uninstall: the same with `Uninstall.ps1`.
5. Configuration Manager: an application with the deployment type *Script Installer*, content = the
   copied folder, the commands above, installation behavior *Install for system*, not as a 32-bit
   process. Detection method: a custom PowerShell script with the content of
   `SelfX-Service-<version>.Detection.ps1`. It writes a line and exits with 0 when SelfX is installed and
   writes nothing otherwise, as Configuration Manager expects.

`Install.ps1` stops without a change on Server Core (no desktop for the window and the status icon), on a
domain controller and on Windows Enterprise multi-session. A Group Policy startup script is not a good
fit: `Install.ps1` installs again at every start (the service is stopped and the files are replaced).

### Second Intune package: the configuration only

The assistant can build a **second, small package** (`SelfX-Config-<version>.intunewin`) that holds only `Install.ps1`, `Detection.ps1` and
the folder `Config`. Install it with `Install.ps1 -ConfigOnly`. It replaces the settings of a SelfX that is **already installed** (support
address, logo, ticket routing, action lists, language) and nothing else: the service, the programs and the trust anchor are not touched and
nothing is restarted. An open SelfX window shows the new settings after it is closed and opened again.

**When is it worth it?** When the settings change often and the code rarely. The small package installs in seconds, you do not test the
whole product again, and the code package (the large one) stays as it is. If you change settings only together with a new version, one
package is simpler: stay with it.

**How to build and install both packages**

1. Build the full package with the assistant, answer *Full package with a separate configuration package* (console: `-SeparateConfig`). Its detection script does
   not compare the configuration, so the full package is not installed again when only the configuration changed.
2. Build the configuration package from the same release and the **same answers**: answer *Configuration package* (console: `-ConfigPackage`).
3. In Intune create **two apps**: the full app as before, and the configuration app with the install command
   `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1 -ConfigOnly` (the assistant writes the exact line in its instructions).
   Uninstall command: a command that does nothing (`...powershell.exe -NoProfile -Command exit 0`); the full app removes SelfX.
4. Add the **full app as a dependency** of the configuration app (*Automatically install: Yes*). Assign both to the same device groups.
5. Detection of the configuration app: the file `SelfX-Config-<version>.Detection.ps1` (it compares only the configuration).

**Updating the configuration later.** Build a new configuration package and upload it as a **new version of the configuration app**, or create a new app and add
the old one under *Supersedence* with *Uninstall previous version* set to **No**. Supersedence is for the configuration apps among themselves:
a newer configuration app replaces an older one, the devices install the new one and the old one is no longer required.

> **Never set supersedence between the configuration app and the full app.** The full app would be uninstalled by the supersedence and SelfX would be removed
> from the device.

**What `-ConfigOnly` checks (it stops before it changes anything)**

- SelfX is installed and has a trust anchor; the anchor is safe. The mode (Hash or Signature) is the one of the device. `-TrustedSigner` and
  `-AllowHashMode` cannot be combined with `-ConfigOnly`: a configuration package cannot change who is trusted.
- The package holds only `Install.ps1`, `Config` and `Detection.ps1` (it is neither run nor installed), no link, and every file is in `Config\SelfX.Config.json` with its SHA256. In the mode Signature the
  scripts and `Config\SelfX.Config.cat` must carry a valid signature of a signer of the device.
- `MinCodeVersion` in `SelfX.Config.json` (the code version the configuration is made for) must not be newer than the installed code version
  (`App\SelfX.Code.json`). Install the full package first when it is.
- Settings that only the full installation applies (shortcut name, shortcut on the desktop or in the Start menu, the entry of the status icon,
  the icon, `Service_Privileges`) must be the same as on the device. If they differ, the configuration package refuses with their names: change
  them with the full package. Everything else in `Tool_Config.xml` is read when SelfX runs and can change.
- `%ProgramData%\SelfXService` has the rights that the full installation gives it, and `Logs` is no link. Otherwise the package stops without a
  log: install the full package first.

The folder `Config` is exchanged by renaming: the new folder is copied next to the install folder and checked there, then `Config` is renamed to
`SelfXService.ConfigOld` (next to the install folder) and the new folder to `Config`; an error puts the old folder back. The folders next to the install folder are called `SelfXService.ConfigStage` and `SelfXService.ConfigOld`
(the service refuses to start scripts when the install folder holds anything but `App`, `Config` and `System`). Then the private copy `System\Config`
that the service reads is exchanged the same way (`SelfXService.SystemConfigStage`, `SelfXService.SystemConfigOld`; created with the rights of the private copy). An
installation without the folder `System` (before 3.1.2) is refused before anything changes: install the full package first. If only the private copy
fails, the window already shows the new configuration and the service keeps the one of before until the package runs again. A script of an action that is running holds files open: the
exchange waits and tries again for about 20 seconds, then it stops with exit code 1618 (transient failure) and Intune tries again later. The result is in
`%ProgramData%\SelfXService\Logs\Install.log`.

**Detection and the full package.** After a new code version the full package replaces `Config` with the configuration of its own build. The configuration
package then no longer matches (its digest differs) and Intune installs it again: the settings of the configuration package apply again. Build both packages from the same
release and the same answers, and roll out the full package first.

### Ticket routing with Intune

Only needed if you use the ticket function (`Ticket_Enabled`) with assignments by group tag or with a category in
`Ticket_Config.xml` (how it works: [Multiple organizations](Configuration.md#multi-org)). SelfX only reads the values. They
are in `HKLM\SOFTWARE\SelfX\Support`:

- `GroupTag` and `Category` (each up to 64 characters: letters, digits, space, `.`, `_`, `-`)

Hybrid devices are assigned by the OU of the computer account; nothing has to be set for that.

**Devices without a group tag:** a new Autopilot device has no group tag until its platform script has run on it. Until then
no assignment matches, and tickets go to the default mailbox (`Ticket_Mail` / `Support_Mail`). The subject of the ticket then
names no assignment. Check that the device is in the dynamic group (its `OrderID` must match the rule) and that the script
is assigned to that group. An Entra-only device has no OU, so the group tag is the only way to route it.

The package wizard writes the scripts: **one** `Set-SelfXGroupTag-<tag>.ps1` **per group tag** and **one**
`Set-SelfXCategory-<category>.ps1` **per category**. Each script sets exactly its one value and touches no other.
There are no scripts for combinations, and no two scripts overwrite each other.

How to proceed (*Devices > Scripts and remediations > Platform scripts*):

1. Create one platform script per script file. Settings: *Run this script using the logged on credentials* =
   **No** (runs as SYSTEM), *Run script in 64-bit PowerShell host* = **Yes**.
2. Assign each script to a dynamic Entra device group. The guide of the wizard names the rule of each script, for
   example `(device.devicePhysicalIds -any (_ -eq "[OrderID]:DE-IT1-BER"))` for a group tag or
   `(device.deviceCategory -eq "Kiosk")` for a category. The groups of one kind must not overlap: a device has
   exactly one group tag and at most one category.
3. Check on the device: `Get-ItemProperty 'HKLM:\SOFTWARE\SelfX\Support'`. Before deployment,
   `tools\Test-SelfXTicketRouting.ps1 -GroupTag ... -Category ... -OU ...` shows which assignment matches.

Intune runs a platform script again only when the script or its assignment changes. Upload newly generated scripts
and replace the old ones.

A script sets its value and never removes it. When a device loses its group tag or its category, the value stays in
`HKLM\SOFTWARE\SelfX\Support` until another script overwrites it or an administrator removes it. Intune does not run
the script again on its own after a successful run ([Use PowerShell scripts on Windows devices in Intune](https://learn.microsoft.com/intune/device-management/tools/run-powershell-scripts-windows)).

The script runs in Windows PowerShell 5.1 and PowerShell 7. An invalid value stops it before anything is written
(exit code 1).

```powershell
# Set-SelfXGroupTag-DE-IT1-BER.ps1 (example) - sets the one value GroupTag that SelfX reads for the ticket routing.
# Intune platform script: run as SYSTEM (not as the signed-in user), 64-bit. Sets only the value GroupTag and no other value.
$Value = 'DE-IT1-BER'

$ErrorActionPreference = 'Stop'
$key = 'HKLM:\SOFTWARE\SelfX\Support'    # below HKLM\SOFTWARE: only administrators can write, users can only read
$name = 'GroupTag'                        # Set-SelfXCategory-<category>.ps1: 'Category'
$text = $Value.Trim()
if ($text -notmatch '^[A-Za-z0-9._ -]{1,64}\z') { Write-Output "$name has an invalid value."; exit 1 }
if (-not (Test-Path -LiteralPath $key)) { New-Item -Path $key -Force | Out-Null }
New-ItemProperty -LiteralPath $key -Name $name -Value $text -PropertyType String -Force | Out-Null
Write-Output "SelfX value $name set."
exit 0
```

**Address by hand (without the wizard).** For a single device you can also set `TicketMail` (and optionally
`TicketCc`) in `HKLM\SOFTWARE\SelfX\Support`: exactly one plain address per value, shared mailboxes only. That
address wins over all assignments. The help window then shows no phone and no support hours of an assignment. The
scripts of the wizard never set these values.

### App Control for Business (WDAC)

SelfX does not need WDAC, and nothing of it is switched on in the package. If your organization
uses App Control for Business, you can use it in addition to prevent programs and scripts other
than the delivered SelfX ones from running on the devices. By default SelfX is allowed by hash;
for a package signed with the certificate of your company a signer rule is available
([Set up once instead of per version](#set-up-once-instead-of-per-version)).

1. **Base policy.** It belongs to your organization. It must allow supplemental policies (rule
   option 17) and allow the files signed by Microsoft, including
   `%ProgramFiles%\PowerShell\7\pwsh.exe`, the .NET runtime in `%ProgramFiles%\dotnet` and the Intune agent. `SelfXService.exe` and
   `SelfX.exe` load the DLLs of the runtime from there (see *.NET runtime* below).
2. **Build the package** (step 2).
3. **Create the supplemental policy**, in Windows PowerShell 5.1 on an administrator PC (module
   ConfigCI):

   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\New-SelfXWdacPolicy.ps1 -BasePolicyId {GUID of the base policy}
   ```

   The script writes the XML and the `.cip` file to `build\wdac`. It contains hash rules for all
   programs, libraries and scripts of the package. It changes nothing on the PC. The wizard (`New-SelfXPackage.ps1`) runs this
   script for you when you give the ID of the base policy; the script then reads the package folder `package` of the result
   (folders `App`, `Config` and `Bin`) and the generated detection script (`-DetectionFile`), as Intune runs it.
4. **Deploy** with Intune (App Control for Business policy) to the same devices as the SelfX
   package. The policy must be on the device before the package.
5. **Audit mode first.** Whether the policies audit or enforce is decided by the base policy
   (rule option 3, "Audit Mode"). In audit mode everything keeps running, and Windows logs what
   would be blocked (log `Microsoft-Windows-CodeIntegrity/Operational`, event 3076). Check on a
   test device that no event is created for SelfX. Only then does the organization remove
   option 3.
6. **For every new version**, create the policy again and deploy it with the package, because
   every script change changes its hash. For staged rollouts, create the policy with
   `-PolicyId {new GUID}` per version and remove the old one when all devices are updated.

**.NET runtime.** The files of the runtime are signed by Microsoft (`O=Microsoft Corporation`, most with the name `.NET`), as are the .NET files of
PowerShell 7. The SelfX policies hold no rule for them. Allow them by signer, never by a path such as `%ProgramFiles%\dotnet\*` and not by
hash (every patch has new hashes):

- App Control: a base policy that allows Microsoft-signed files by publisher already covers them. Otherwise create signer rules with
  `New-CIPolicy -Level Publisher -ScanPath "$env:ProgramFiles\dotnet" -UserPEs` and merge them into your policy.
- AppLocker: needed only with the rule collection for DLLs. Use a publisher rule made from `coreclr.dll` and one from
  `System.Private.CoreLib.dll` of the runtime, without file name and version.

Notes: switch on rule option 19 ("Dynamic Code Security") only after a test in audit mode,
because SelfX scripts use `Add-Type`. A local administrator can replace an unsigned policy. The
template has not yet been tried on a device.

### Set up once instead of per version

With the default hash rules, AppLocker and App Control have to be replaced for every new version,
because every changed file has a new hash. For a package that is signed with the code signing
certificate of your company, **publisher rules** replace them: you create them once, and they stay
the same for every later version that is signed with the same certificate.

Requirements:

- The package is signed (trust mode signature, see
  [Optional: signed package](#optional-signed-package-trust-mode-signature) and
  [Architecture](Architecture.md#trust-modes-hash-and-signature)).
- The certificate chain of the signing certificate is trusted on the PC where you create the rules.
  A file whose signature Windows does not accept (changed after signing, certificate not trusted)
  stops both scripts; so does a file without signature (AppLocker) or a package whose `Install.ps1`
  is not signed (App Control).
- Windows PowerShell 5.1 (`powershell.exe`). For App Control also the module ConfigCI.

**AppLocker.** Give the script signed files of the package, separated by `|`: at least one program
and one script, for example:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\New-SelfXAppLockerRules.ps1 -Mode Publisher -PathList "C:\Package\Bin\SelfXService.exe|C:\Package\Bin\SelfX.exe|C:\Package\Install.ps1" -OutputFile C:\Package\SelfX.AppLocker.Publisher.xml -RuleNamePrefix SelfX
```

- The script reads the publisher name from the signature (it is never a parameter) and writes
  **one publisher rule for each rule collection** (Exe, Dll, Script): Allow, for the SID `S-1-1-0`
  (Everyone), without product, file name or version range. No hash rules.
- All files must be signed by the same certificate. The rules have fixed IDs: a second run for the
  same publisher gives the same file.
- Take over the rules once and delete the hash rules of earlier SelfX versions. A new version signed
  with the same certificate needs no change. A renewed certificate with the same subject (same
  publisher name) needs none either; with another subject create the rules again, add them before
  the first package with the new certificate reaches the devices, and remove the old ones when all
  devices are updated.
- Without `-Mode` (or with `-Mode Hash`) the script writes hash rules as before; that stays the
  default for a package that is not signed.

**App Control for Business (WDAC).** Step 3 of [App Control for Business (WDAC)](#app-control-for-business-wdac)
with the additional parameter `-Level Publisher`:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\New-SelfXWdacPolicy.ps1 -BasePolicyId {GUID of the base policy} -Level Publisher
```

- The policy contains a signer rule (certification authority and publisher name of the signing
  certificate, no version) instead of the hash rules. A file without signature gets a hash rule
  instead (fallback); with a fully signed package the policy contains no hash rule at all.
- The policy ID stays fixed. Deploy the policy once; a new signed version needs no new policy.
  Only when the signing certificate changes, create the policy again (during the change both
  certificates are in use: add `-AllowMultipleSigners`).
- The script stops before the scan for a file with an invalid signature, for files signed by
  different certificates (without `-AllowMultipleSigners`) and for a package whose `Install.ps1` is
  not signed (use the level Hash for it). After the scan it checks the policy: signer rules without
  file attribute, and no hash rule next to a signed file.
- The output lists the publishers that the policy trusts. Check that this is your signing
  certificate and nobody else.

What a publisher rule does **not** do:

- It trusts the **signer**, not a file or a version. Anyone who can sign with this certificate gets
  files allowed, so keep the key protected (smart card, HSM or a restricted signing host). To
  withdraw the trust, replace the certificate and the rules.
- It does not stop an older, still correctly signed SelfX version from running. The version bound
  comes from the file lists and, in the mode signature, from the checks of `Install.ps1` and of the
  service ([Architecture](Architecture.md#the-limit-local-administrator)).
- The limit for a local administrator stays: only App Control in enforce mode helps against them.

The scripts are covered by automatic tests; the generated policies have not yet been tried on a
device. Test them in audit mode first.

### Defender ASR: rule for executable files

If your devices use the attack surface reduction (ASR) rule **Block executable files from running unless they meet a prevalence,
age, or trusted list criterion** (ID `01443614-cd74-433a-b99e-2ecdc07bfc25`), Defender can block programs of SelfX. This section
explains the cause, how to find the blocked file and what you can do about it. It follows the documentation of Microsoft and the
way the package is built; **it has not been tried on a device on which the rule is active.**

**What the rule does.** It stops executable files (for example `.exe`, `.dll`, `.scr`) from starting unless they meet a trust
criterion. It needs cloud-delivered protection. The cloud protection of Microsoft decides from prevalence, age and a trusted list;
you cannot set these criteria. The user sees a notification, the rule creates no alert in the Defender portal ([ASR rules
reference](https://learn.microsoft.com/en-us/defender-endpoint/attack-surface-reduction-rules-reference), [ASR
FAQ](https://learn.microsoft.com/en-us/defender-endpoint/attack-surface-reduction-faq)).

**Why SelfX can be affected.** `SelfXService.exe`, `SelfX.exe`, `SelfXAudio.dll`, `SelfXDisturb.dll` and `SelfXNative.dll` come from the release workflow and exist only in your package, so only on your devices. A program that Microsoft has not seen before may not meet the criteria, and the FAQ says that a new
version of an app can be blocked while it builds reputation. This is a conclusion from the way SelfX is built, not a statement of
Microsoft about SelfX.

**1. Find the blocked file.** Copy `tools\Get-SelfXAsrEvents.ps1` to the device and run it there (read only; elevated if the log
cannot be read otherwise):

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Get-SelfXAsrEvents.ps1 -SelfXOnly
```

The script reads the events 1121 (rule fired in block mode) and 1122 (rule fired in audit mode) of the log `Microsoft-Windows-Windows
Defender/Operational` for this one rule and shows `Time`, `Mode` (`Block` or `Audit`), `File` (the blocked file),
`StartedBy` (the process that wanted to start it) and `InSelfXFolder`. Without `-SelfXOnly` it shows the events for all programs;
`-Days` (default 30) and `-MaxEvents` (default 100) limit the list. It changes nothing and shows no user name: it never reads the
fields `User` and the command lines, and the profile folder of a user in a path is shown as `<user>`. A path outside the local
profile folders is shown as the event reports it, so look at the output before you pass it on. In Defender for Endpoint the same
events are available in advanced hunting as `AsrUntrustedExecutableBlocked` and `AsrUntrustedExecutableAudited`.

No events can mean that the rule is off, that the file is excluded (excluded files write no events) or that nothing was blocked.
The names of the event fields (`ID`, `Path`, `Process Name`) are not described by Microsoft; they come from an example event. If
the script reports events that it could not assign to a rule, the layout of the events differs from that example.

**2. Audit mode first.** Set the rule to **Audit** on the pilot devices. The rule then writes event 1122 and blocks nothing. The
FAQ recommends audit mode for rules in general to find the programs that need an exclusion, and for this rule if you update apps
often.

**3. Exclude exactly the SelfX files, for this rule only.** In Intune open *Endpoint security > Attack surface reduction* and the
policy of the type *Attack surface reduction rules*. After the rule is set to Audit, Block or Warn, the setting **ASR Only Per Rule
Exclusions** appears for this rule ([configure ASR rules and
exclusions](https://learn.microsoft.com/en-us/defender-endpoint/attack-surface-reduction-rules-configure)). Add only the files that
the events name, at most these five:

```
C:\Program Files\SelfXService\App\SelfXService.exe
C:\Program Files\SelfXService\App\SelfX.exe
C:\Program Files\SelfXService\App\Audio\SelfXAudio.dll
C:\Program Files\SelfXService\App\Disturb\SelfXDisturb.dll
C:\Program Files\SelfXService\App\Native\SelfXNative.dll
```

- Do **not** exclude the folder `C:\Program Files\SelfXService` and do not use a wildcard. Do **not** use the global setting *Attack
  Surface Reduction Only Exclusions*: it applies to every ASR rule on the device.

- The rule honors per-rule exclusions ([ASR rules overview](https://learn.microsoft.com/en-us/defender-endpoint/attack-surface-reduction-rules-overview)).
  An exclusion applies only when the program starts: restart the service `SelfXService` or the device. Excluded files write no
  events, so the list of the script gets shorter after the exclusion; the proof is that the notification stops and SelfX starts.
- An exclusion lowers the protection. It applies to the path: another file at the same path would not be checked by this rule
  either. Users have only read and execute rights in the folder; the file lists, the file check of the service and, if you use
  them, AppLocker or App Control still protect the content. A local administrator can change both (see
  [Architecture](Architecture.md#the-limit-local-administrator)).

**4. Signing is no guarantee.** The documentation of Microsoft for this rule does not say that signed files pass. A signed package
(trust mode Signature) can therefore still be blocked, and there is no guarantee that signing solves the block: test your signed
package in audit mode. According to the ASR rules overview the rule honors indicators of compromise for files and certificates, so an
*Allow* indicator for the signing certificate in Defender for Endpoint is one more option. This was not tried with SelfX.

<a id="debug-mode-with-intune"></a>
### Debug mode with Intune

The debug mode of the service writes a run file per action and more lines into the logs, for at most 72 hours
(details: [Debug mode](Configuration.md#debug-mode)). Switch it on with a platform script for the devices that you
look at, not for all devices. The installation of SelfX creates the key `HKLM\SOFTWARE\SelfX\Diagnostics`
with the right rights; the script only sets the value and changes nothing on a device without SelfX:

```powershell
# Switches the debug mode of SelfX on for 24 hours. Intune: Devices > Scripts, run as SYSTEM (not with the
# credentials of the user), "Run script in 64 bit PowerShell Host" = Yes. Windows PowerShell 5.1.
# The installation of SelfX creates the key with its rights; this script only sets the value.
$ErrorActionPreference = 'Stop'
$hours = 24    # at most 72; the service cuts a later time
$key = 'HKLM:\SOFTWARE\SelfX\Diagnostics'
if (-not (Test-Path -LiteralPath $key)) {
    Write-Output 'SelfX is not installed on this device (no key HKLM\SOFTWARE\SelfX\Diagnostics). Nothing was changed.'
    exit 0
}
$until = [datetime]::UtcNow.AddHours($hours).ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture)
New-ItemProperty -LiteralPath $key -Name 'DebugUntilUtc' -PropertyType String -Value $until -Force | Out-Null
Write-Output "SelfX debug mode on until $until (UTC)."
```

To switch it off earlier, run a second script with
`Remove-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\SelfX\Diagnostics' -Name 'DebugUntilUtc'`. The service notices both
within 15 seconds (event 4016 on, 4017 off). Read the run files as administrator in `%ProgramData%\SelfXService\Logs\Runs`. An Intune platform script runs once per
device; to switch on again, change the script or assign it again.

## Background: what the installation does

`Install.ps1` runs with administrator rights, in Intune as SYSTEM. It checks **right at the
start**, before it changes anything: Windows version, folder rights of PowerShell 7, the programs
in `Bin` (SHA256 manifest), the file list and the .NET runtime (version, place, rights and a start of the checked `SelfXService.exe` with
it). If something does not match, it ends with exit code 1 (1618 for a missing or too old .NET runtime) and the existing installation
stays unchanged. Then:

1. It copies the new version into the work folder `%ProgramFiles%\SelfXService.UpdateStage` and checks it there against both
   lists while the installed version keeps running (details in [Update with a way back](#update-with-a-way-back)).
2. It stops the service, exchanges the content of `%ProgramFiles%\SelfXService` (the folder itself stays) and so creates two folders in it:
   `App` (code: programs, libraries, scripts and language files of the project, `Uninstall.ps1`,
   the licence texts in `App\Licenses`, `SelfX.Code.json`) and `Config` (configuration: the settings files, `Branding`, your own
   scripts and language files, `SelfX.Config.json`). Users may only read and run there; SYSTEM
   and administrators have full control (the same rights as before). It also writes a private copy of both folders into
   `System\App` and `System\Config`, which only SYSTEM and administrators can open; the service reads and starts only this copy,
   so a user who holds a file of `App` or `Config` open cannot stop its actions. The copy takes the same disk space again.
3. It installs `SelfXService.exe` (the service) and `SelfX.exe` (a small starter without a
   console window that starts SelfX or the status icon with a hidden PowerShell 7) into `App`.
   For the status icon `SelfX.exe` keeps running as long as the icon runs: the icon belongs to its
   hidden window, so Windows calls it *SelfX Service* in the taskbar settings (one process per
   signed-in user, about 7 MB private memory and 26 MB working set, measured on Windows 11 26H2;
   on a terminal server multiply by the users with the status icon).
   It checks the installed files and the private copy against both lists once more; besides `App`, `Config` and `System`
   nothing may be left in `%ProgramFiles%\SelfXService`.
4. It registers and starts the service `SelfXService` (LocalSystem, automatic start, restart
   after a failure) and limits its rights. Before, it creates the key `HKLM\SOFTWARE\SelfX\Service` (owner Administrators;
   SYSTEM and Administrators full control, users read; not inherited), in which the service publishes the name of its pipe
   when another process holds the fixed name (see [Architecture](Architecture.md#pipe-protocol)). A key that is not as
   expected is deleted and created again. `Uninstall.ps1` removes it.
5. It creates shortcuts on the public desktop and in the Start menu and an entry under Apps &
   features (name: *SelfX Service*). On an update it removes the shortcut of the old default name
   in these two places, but only a plain shortcut file that points to
   `SelfX.exe` of the install folder. A pinned icon of the old shortcut (taskbar, Start menu) is gone with
   it: pin the new one again (hint for administrators).
6. If `Show_Tray_Icon` = `True` (default), it creates the autostart `SelfXTray`. As SYSTEM the
   installer starts the status icon in every active user session with the normal rights of the
   user. With a manual installation it appears at the next sign-in. On Windows Server (mode `TerminalServer`) this
   needs `TerminalServer_Tray` = `On` as well (default `Off`): without it there is no autostart and an old one is removed
   ([Configuration](Configuration.md#terminal-server-tray)).

### Which PowerShell runs the installation

Intune starts `Install.ps1` and `Uninstall.ps1` with Windows PowerShell 5.1 (`powershell.exe`). Before they change anything,
both look for PowerShell 7:

- **PowerShell 7 is there and safe:** the script starts itself once more in `%ProgramFiles%\PowerShell\7\pwsh.exe` and ends
  with its exit code. Intune sees the result of the run in PowerShell 7. Used only when the file is at this fixed path, has at
  least the minimum version, can be changed only by SYSTEM, administrators and TrustedInstaller, is no link, has a valid
  signature of the signer *Microsoft Corporation* whose chain ends in one of two Microsoft roots, and starts and answers
  within 30 seconds (a short probe with `-Version` just before). The new process gets a fixed command line (`-NoProfile
  -NonInteractive -ExecutionPolicy Bypass -File` with the own path and the parameters of the call; `-InstallFolder` only as a
  full path) and starts in `System32`. The installer passes the module folders of PowerShell 7 and of Windows; PowerShell 7
  puts the module folder of the running account in front of them when it starts (as SYSTEM the one of the system profile,
  which only administrators can change). Every other environment variable comes from the caller.
- **PowerShell 7 is missing, too old or does not start:** the run stays in Windows PowerShell 5.1 with a warning. Autopilot
  keeps working. The probe only shows that `pwsh.exe` starts: an error that comes up only when the script is read comes back
  as the exit code of PowerShell 7.
- **A 32-bit Windows PowerShell** never starts PowerShell 7. `Install.ps1` stops as before and asks for the 64-bit
  PowerShell (`sysnative`); `Uninstall.ps1` stays in 5.1 with a warning.
- **PowerShell 7 can be changed by normal users:** the run stays in 5.1, and `Install.ps1` stops before any change (as
  before, see [3.5](#35-autopilot-and-the-status-page-esp)).

`Uninstall.ps1` leaves the install folder before the restart, so it can also be started from `%ProgramFiles%\SelfXService\App`. The
waiting Windows PowerShell 5.1 is not ended when `Install.ps1` closes the SelfX processes.

`Install.log` and `Uninstall.log` say in one line which PowerShell ran and why, for example
`This run uses PowerShell 7.6.6 (started by Windows PowerShell 5.1 after the check of PowerShell 7).`,
or the warning `Windows PowerShell 5.1…: PowerShell 7 is not used: … This run stays in Windows PowerShell 5.1.`

Starting `Install.ps1` by hand from a PowerShell 7 window (as an administrator) also works now: Windows PowerShell 5.1
started through `Start-Process` or `cmd.exe` inherits the module folders of PowerShell 7, and SelfX loads the modules it
needs from the folder of Windows PowerShell itself. `Collect-DeviceLogs.ps1` does the same when it is started by hand in
Windows PowerShell 5.1 (for example with Shift+F10 during the ESP); the report names the PowerShell of the run.

### Update with a way back

An update does not leave a device without SelfX while the installer can move files and register the service. What comes back on a
failure, and when a second run is needed, is listed below. The order:

1. **Check without a change.** Windows, the signatures in the trust mode signature, the programs in `Bin`, both lists of the
   package, the version, `Tool_Config.xml` and PowerShell 7. A failure ends with exit code 1 before `%ProgramData%\SelfXService` or the
   install folder is touched; the reason is shown on the console, not in `Install.log` (the log starts after these checks).
2. **Stage.** The new `App`, `Config` and the private copy `System` are copied into `%ProgramFiles%\SelfXService.UpdateStage` (next to the install folder, same drive)
   and checked there. The folder gets its rights when it is created: only SYSTEM and administrators, so no user can hold
   a file of the new version open. The installed version and its service keep running. A failure here changes nothing on the installed version.
3. **Exchange.** Only now the service stops and every SelfX process ends (windows and status icons of all users, checks and actions
   of the service; a running action is ended too). The state of before (layout, trust anchor, version in Apps & features) is written
   to `%ProgramFiles%\SelfXService.UpdateOld\SelfX.Update.json` and flushed to the disk. Then the content of `%ProgramFiles%\SelfXService` is moved
   into `SelfXService.UpdateOld` and the new `App`, `Config` and `System` are moved in. These are renames on the same drive, so they take moments.
   Locked entries are retried for 20 seconds. The folder `%ProgramFiles%\SelfXService` itself stays, so `App\SelfX.exe` keeps its path:
   the entry of the status icon in the taskbar settings and the choice "always show" stay.
4. **Finish.** A second check of the installed files, then the read rights of the users, event log, trust anchor, debug key, service, shortcuts, Apps &
   features, autostart of the status icon. The service stays registered when it already points to `App\SelfXService.exe` and runs as
   LocalSystem in its own process. For another path, another account or type it is changed in place and checked again; when
   `Service_Privileges` changes to `Default`, its list of privileges is removed. A registered service is never deleted for this, so a
   program that keeps the service open cannot block the update. Then the empty protected folder
   `SelfXService.UpdateDone` is created: from this moment the new version counts. The work folders are deleted and the status icon
   starts again in every active session.

**When a step of 3 or 4 fails** (also when `SelfXService.UpdateDone` cannot be created), the version of before comes back in two phases.
First every new entry is taken out of the install folder; then `SelfX.Update.json` becomes `SelfX.Undo.json`. Then the files of
before come back, then its trust anchor, its version in Apps & features and its service; the status icon starts again. The
installation ends with exit code 1, the reason is in `Install.log`, and the status icon shows no "updated" notice.
On a terminal server the autostart of the status icon follows the rule of the running installer: a `Tool_Config.xml` of before
without `TerminalServer_Tray` counts as `Off`, so the version of before runs there without the status icon (see
[Status icon on a terminal server](Configuration.md#terminal-server-tray)).

- When registering the service of before fails too (for example a service that Windows keeps "marked for deletion"), the files
  of before are already back. `SelfXService.UpdateOld` stays with `SelfX.Undo.json`; the next run repeats only the registration.
- When the state file cannot be read, the files still come back. The trust anchor is not written back, Apps & features and the
  autostart are kept, and `App\SelfXService.exe` decides about the service: when it is there, the service is registered and
  started; when it is not, a registered service is only started if its program exists, and never deleted.

The time without a running service is the exchange and the finish (step 3 and 4), not the copy and the check of all files.

**Power loss in the middle.** The next run of the package finds the work folders first and cleans up:

| Found | Meaning | What the installer does | Detection script |
|---|---|---|---|
| nothing, or only `SelfXService.UpdateStage` / `SelfXService.UpdateFailed` | the run stopped while copying, or a rest | deletes them, installs | checks the files |
| `SelfXService.UpdateDone` (protected) | the new version was complete | deletes `SelfXService.UpdateOld` without going back, then the rest, installs | checks the files |
| `SelfXService.UpdateOld` with `SelfX.Update.json` (or a file that cannot be read) | the exchange did not finish | takes the new entries out, puts the version of before back, then installs | "not installed" |
| `SelfXService.UpdateOld` with `SelfX.Undo.json` | the way back did not finish | brings back what is still in it, registers the version of before again, then installs | "not installed" |
| a work folder that is a junction, a link, a file, not protected, or `SelfXService.UpdateDone` of that kind | not made by the installer | never uses or follows it; removes it with the delete helper (link-safe) | as the other rows |

While `SelfXService.UpdateOld` exists without `SelfXService.UpdateDone`, the detection script reports "not installed", so Intune runs the package
again. A configuration package (`-ConfigOnly`) is refused in that state. After an interrupted update the installer compares the
package with the trust mode in the state file, the mode it goes back to; otherwise the trust anchor of the device counts.

The work folders lie next to the install folder. With `-InstallFolder` set to another folder, the folder above it must not be
writable for normal users. `-InstallFolder` must be a full path (drive letter and backslash, or a UNC path); `Install.ps1` and
`Uninstall.ps1` stop on anything else. Both also stop before any change when the folder is a drive or share root, the Windows folder or
a folder below it, Program Files, Program Files (x86) or ProgramData, when the path contains `.` or `..` segments, `/` or a device prefix
(`\\?\`, `\\.\`), or when the folder already exists with other content than SelfX. A folder that does not exist yet, is empty, holds
SelfX, has a work folder of an update next to it or is the one named in Apps & Features is accepted. To use a folder with other content,
empty it first. Delete code follows no junction: a junction in the install folder is moved with the rest and removed
as a link, its target stays. A link that was in the install folder before the update makes `SelfXService.UpdateOld` unsafe: after an
interrupted update that folder is discarded, so the version of before does not come back (the service refuses such an installation
anyway).

A SelfX window that was open is not opened again after the update. The status icon that the installer starts again (as SYSTEM
in every active session) tells each user once, in a short notification, that SelfX Service was updated (details in the
Configuration guide, section *Notice after an update*); there is none when nothing is stored for the user yet (a user who never used SelfX; the uninstaller keeps the settings of the
users, so the notice can also come after an uninstall and a new installation). With a manual installation
the icon starts at the next sign-in and shows the notice then.

**Move from the former folders.** Until 3.1.2 the program was in `%ProgramFiles%\SelfX` and the data in `%ProgramData%\SelfX`. The update
installs into `%ProgramFiles%\SelfXService` and leaves the former files alone until `SelfXService.UpdateDone` exists. On the way back it
registers the former version again at its place. While it runs, it also holds the lock `SelfX.InstallLock`, so a package of an older version cannot run
at the same time. At the end it removes there only what is proven to be of SelfX:

- `App`, `Config` and `System` in `%ProgramFiles%\SelfX`, each only with its file list. Other files stay, and the folder goes only when it is empty.
- `Reports`, `Cache` and `Inventory` in `%ProgramData%\SelfX`, only while SYSTEM or Administrators own the folder and nobody else has a
  right on it. The logs stay there as an archive.

A failure of this clean-up is a line in `Install.log` and no failure of the installation; the next full package tries again.

**Licence texts on the device.** `%ProgramFiles%\SelfXService\App\Licenses` holds the licence texts of SelfX (`LICENSE.md`,
`NOTICE.en.md`, `NOTICE.md`, `THIRD-PARTY-NOTICES.txt`) and of the third-party code inside `SelfXService.exe` and `SelfX.exe` (native starter of .NET with the
licence and third-party notices of the .NET runtime and the Microsoft .NET Library License, `System.ServiceProcess.ServiceController`,
`System.Diagnostics.EventLog`). They are code files, listed in
`SelfX.Code.json`, and are part of the `.intunewin`. The configuration package carries the same texts in its folder `Licenses`;
`Install.ps1 -ConfigOnly` does not install them (the texts of the full package stay on the device). The package has no third-party DLL and no Windows SDK projection.

**Package layout.** The package has the
folders `App` and `Config` instead of `Sources`; build it with `tools\New-SelfXIntuneWin.ps1`
(the repository keeps the folder `Sources`).

### Logs

| Log | Location | Who can read it |
|---|---|---|
| Installation | `%ProgramData%\SelfXService\Logs\Install.log` | administrators, SYSTEM |
| Service (audit trail) | `%ProgramData%\SelfXService\Logs\SelfXService.log` (rotates at 5 MB, keeps `.old`, `.2.old`, `.3.old`) | administrators, SYSTEM |
| Service (requests) | `%ProgramData%\SelfXService\Logs\SelfXService.Requests.log` (rotates at 5 MB, keeps `.old`, `.2.old`, `.3.old`) | administrators, SYSTEM |
| Scripts | `%ProgramData%\SelfXService\Logs` (one file per script and day) | administrators, SYSTEM |
| Window, status icon, user actions | `%ProgramData%\SelfXService\Logs\Users\<SID>` (on a terminal server `%LOCALAPPDATA%\SelfX\Logs`, see [Configuration](Configuration.md#terminal-server-log-place)) | each user only their own folder |

Both service logs have one entry per line, starting with date and time. `SelfXService.log` is the audit trail: lines of the
service, the start and end line of every action and the problems of the checks before a start. Below the end line of an action
follow at most 8 lines and 256 characters of the output of the script; when the output is longer, a line
`[output shortened; the whole output of run <run id> is in SelfXService.Requests.log]` follows. `SelfXService.Requests.log` holds
the refusals and errors of requests (at most 20 lines a minute, the rest counted in one line), the status checks of the window and the
whole output of every action (standard output and errors, at most 20,000 characters) below `Output of run <run id> of '<script>' for
<SID>: <n> characters.`, one indented line per output line. A user can start at most 20 actions as SYSTEM per hour (then `BUSY`,
reason code R39), each problem of the checks before a start (R21 to R30, R32, R42, R43) reaches `SelfXService.log` at most once per code and
hour, and both limits are kept over a restart in `%ProgramData%\SelfXService\Cache\AuditLimits.json`, so no user can push the start and end
lines of actions out of `SelfXService.log` in a short time (details: [Architecture](Architecture.md#two-service-logs)). A file of the
check that another program holds is R40, one line in `SelfXService.Requests.log`. The service starts every PowerShell 7 child with `NO_COLOR=1` and without an
inherited `TERM`, `COLORTERM`, `FORCE_COLOR` or `CLICOLOR_FORCE`, so PowerShell's own output (errors, warnings,
formatting) is plain text. A program that a script starts inherits `NO_COLOR` too, but only one that respects it writes
without colour; the colour codes of any other show up as `?[...`. Every line is still cleaned (control characters and
Unicode line separators become `?`) and cut at 1,000 characters, so output cannot look like an entry of its own.
Cut output ends with `[output cut at 20000 characters]`. Text from a request stays one line of at
most 600 characters. The status data of a successful health run is not copied into the log. When a
process started by a script keeps the output open after PowerShell has ended, the service waits at
most 10 seconds, logs `Output of '<script>' is still open ...`, keeps the output read until then and
reports the exit code of the script; the run slot is free again. One file of 5 MB of `SelfXService.Requests.log` holds about 240
runs with the full 20,000 characters of output (fewer with non-ASCII text) and many more usual runs; one file of
`SelfXService.log` holds about 5,000 runs.

Files older than `Log_Retention_Days` (default 90) are deleted automatically (see
[Logs and retention](Configuration.md#logs-and-retention)).

### Windows event log

The service writes its events to its own log **SelfX** (Event Viewer: *Applications and Services
Logs* > *SelfX*, source `SelfXService`), so that Defender for Endpoint, Intune or a SIEM can
evaluate them. `Install.ps1` creates the log (at most 20 MB, the oldest entries are overwritten
when it is full); `Uninstall.ps1` removes it. Only SYSTEM and administrators can write to it, so another program of a user cannot add
events under the name of SelfX. When the log cannot be created, the installation continues with a warning in
`Install.log`; the service then writes only its two logs `SelfXService.log` and `SelfXService.Requests.log`.

Like the Application log, the log can be read by every signed-in user. Therefore the entries
contain no request texts, no user names, no paths from user profiles and no detail texts of the
health checks. The SID of the user who started an action is written only when
`EventLog_CallerSid` = `True` in `Tool_Config.xml` (default `False`, see
[Configuration](Configuration.md#logs-and-retention)). Every field is cleaned (control characters
removed, `%` becomes `_`) and shortened (field 1 to 800, the other fields to 256 characters); an
empty field is `-`.

Rate limit per event ID: security events (4001-4008) at most 10 entries in 10 minutes,
operational events (4010-4014, 4016, 4017, 4024, 4025) at most 20 entries per minute (event 4015 is written by the repair script itself, at most once per cooldown of the repair). After that, 4099 reports the
number of entries that were left out, about 15 seconds after the window has ended, also when no further event of
that ID follows. When the service stops (also on a restart or when Windows shuts down), it writes 4099 at once for
every window that still holds a count; an entry that is limited while the service stops gets a second 4099 of that
ID (the sum is the number left out). Each count is reported once. At a shutdown of Windows the report is not
guaranteed: Windows gives services only a short time to stop and may already have stopped the event log. The same events are written on Windows 11 and on a terminal
server. Every rejected request counts for 4002 and 4099, also when `SelfXService.Requests.log` leaves its line out: that log
keeps at most 20 rejected requests per minute and names the rest in one line (`Rate limit: n further rejected
request(s) ...`) about 15 seconds after that minute at the latest and when the service stops.

| ID | Level | Meaning |
|---|---|---|
| 4001 | Error | The pipe name already belongs to another process. The service accepts connections on a fallback name and publishes it in `HKLM\SOFTWARE\SelfX\Service` (see [Architecture](Architecture.md#pipe-protocol)); windows and status icons that do not read it reach the service only after a restart. When no fallback name can be created either, the service accepts no connections and tries again every second. The SelfX log names both names. |
| 4002 | Warning | A request or connection was rejected (invalid, not allowed, limit). |
| 4003 | Warning | PowerShell 7 is not protected against changes by users, is not signed by Microsoft as expected, or `pwsh.exe` cannot be opened for the signature check (for example because another program holds it); actions as SYSTEM are not started. The text names the reason. |
| 4004 | Error | `%ProgramData%\SelfXService` is not protected (link, foreign owner, or a right for another account to change it); the service writes nothing there until an administrator repairs it: remove the right of the other account by hand; for a link or a foreign owner reinstall SelfX. |
| 4005 | Error | Installed scripts or configurations do not match `SelfX.Code.json` and `SelfX.Config.json`; the service starts nothing. With `Service_FileCheck` = `Audit` only a warning. Also written with its own text (*The SelfX installation folder or a file in it can be changed by normal users, its private copy for SYSTEM can be opened by them, or its rights cannot be read ...*) when an identity other than SYSTEM, Administrators and TrustedInstaller may change the install folder, `App`, `Config` or an entry below them, may open anything in the private copy `System`, or when the rights cannot be read: then always an error, also with `Audit` and in both trust modes. The SelfX log names the folder or file and the SID. |
| 4006 | Error | The trust anchor `HKLM\SOFTWARE\SelfX\Trust` is missing, invalid or can be changed by an identity other than SYSTEM and Administrators; the service starts nothing. Install SelfX again. |
| 4007 | Error | Trust mode signature: an installed script or library has no valid signature of an allowed signer, or a signed catalog (`SelfX.Code.cat`, `SelfX.Config.cat`) is missing or does not match; the service starts nothing, also with `Service_FileCheck` = `Audit`. The SelfX log names the file and the reason. |
| 4008 | Warning | Terminal server (Windows Server, mode `TerminalServer`): a request for an action that is not classified `TerminalServer` = `Show` was refused. The SelfX log names the action. |
| 4009 | - | Not used (formerly a warning about the mode; the mode comes from Windows). The ID stays free. |
| 4010 | Information | An action was started as SYSTEM (also a repair of a health check). |
| 4011 | Information | An action as SYSTEM ended with exit code 0. |
| 4012 | Warning / Error | An action as SYSTEM failed: Warning for an exit code other than 0, Error for a timeout or when PowerShell 7 could not be started. |
| 4013 | Warning | A row of the health checks changed to the status *Error*. The service keeps the status of the rows it reported in `ProgramData\SelfXService\Cache\Health.reported.json` (type, name and status only; SYSTEM and administrators) and takes that file over at its next start when it is at most 24 hours old: a row that it reported before the restart is not reported again. Without that file, or when it is older, the first check after the start reports every row in *Error* once. A row whose event the rate limit left out, or that could not be written, counts as not reported and is reported by the next check. |
| 4014 | Warning | An Intune app (Win32 app of the Intune Management Extension) changed to *failed* in the local cache of the Intune Management Extension. Written after a health check, only when the app was not failed before. The service keeps the last state per app in `ProgramData\SelfXService\Cache\Apps.reported.json` (app ID and state only; SYSTEM and administrators) and takes that file over at its next start when it is at most 24 hours old: an app that is still failed is not reported again after a restart. Without that file, or when it is older, the first check after the start reports every failed app once. An app whose event the rate limit left out, or that could not be written, counts as not reported and is reported by the next check. An app that the cache no longer lists is forgotten (the file holds at most 200 apps). |
| 4015 | Warning | The rebuild of the Windows search (`SelfX_Search_ResetIndex.ps1`, SYSTEM) failed after `LastResetUtc` was written: `Reset` failed or did not answer in time (exit code 20), or `WSearch` did not stop or start in time (22). Written by the script, not by the service; 4012 follows with the exit code. |
| 4016 | Information | Debug mode of the service is on: an administrator set `DebugUntilUtc` in `HKLM\SOFTWARE\SelfX\Diagnostics` (see [Debug mode](Configuration.md#debug-mode)). Written again when the end time changes. |
| 4017 | Information | Debug mode of the service is off. |
| 4018 | Warning | The key `HKLM\SOFTWARE\SelfX\Diagnostics` can be changed by an account other than SYSTEM and Administrators (or such an account owns it); debug mode stays off. Written once until the key is protected again. |
| 4019 | Warning | The policy key `HKLM\SOFTWARE\Policies\SelfX` (or its sub key `BlockedActions`) can be changed by an account other than SYSTEM and Administrators (or such an account owns it); no policy applies, also no blocked action ([Policies](Policies.md)). Written once until the key is protected again; when the rate limit left it out, it is written at the next check. |
| 4020 | Warning | The service key `HKLM\SOFTWARE\SelfX\Service` can be changed by an account other than SYSTEM and Administrators (or such an account owns it), or the service cannot write it; the service does not publish its pipe name there. Windows and status icons then use the fixed name. Written when the service starts listening; install SelfX again to repair the key. |
| 4021 | Error | The .NET runtime that the service runs with (`%ProgramFiles%\dotnet`) can be changed by an account other than SYSTEM, Administrators and TrustedInstaller, contains a link, or its rights cannot be read; the service starts no action and no check as SYSTEM (reason code R43) until it is protected again. Checked at the start of the service and every 5 minutes; written when the state changes. |
| 4022 | Error | The service was stopped to use a newer patch of the .NET runtime and could not be started again. Written by `SelfXService.exe /restartservice`. Start the service `SelfXService` or restart the device. |
| 4023 | Error | The service was started on a runtime that it does not accept (not a stable 10.0.x from 10.0.16 on, for example because of a machine variable `DOTNET_ROLL_FORWARD`); it ends with exit code 3. |
| 4024 | Warning | Windows could not install an open update at least twice in the last 30 days since its last success (row *Updates to install*). Written after a health check, also without an open window: once per update and error code (at most 10 updates and five codes per update), and again when the update failed again after it was no longer open. A single failure writes nothing, because Windows tries again by itself. The service keeps what it reported in `ProgramData\SelfXService\Cache\Windows.reported.json` (update ID and error codes, status of the certificates; SYSTEM and administrators), with the rules of 4014 for a restart and for an event that could not be written: after a start with a file older than 24 hours, for example after a weekend, the first check reports the problem again. |
| 4025 | Warning | Secure Boot is on, but Windows has not replaced the certificates of 2011 with those of 2023 (row *Secure Boot certificates*). Written after a health check when the status or the error code changed; the certificates being in place writes nothing. The same file and rules as 4024. Not written while the row is switched off (`<SecureBoot Enabled="false" />` or the policy `Health_SecureBoot`), while Secure Boot is off and when Windows reports no known status. |
| 4099 | Warning | Further events of one ID were not written (rate limit). Written about 15 seconds after the window has ended, and when the service stops for every count that is still open (at a shutdown of Windows not guaranteed). |

#### Fields for a SIEM

Every entry carries its values as separate strings (insertion strings; in the XML view of Event
Viewer `EventData`, in PowerShell `(Get-WinEvent -LogName SelfX).Properties`). Field 1 is always
a fixed English text; the order of the fields does not change: a new field is only added at the end (the run ID in
4010-4012 since protocol 1.3.0). Event Viewer shows field 1 as the description.

| ID | Field 1 | Field 2 | Field 3 | Field 4 | Field 5 | Field 6 | Field 7 |
|---|---|---|---|---|---|---|---|
| 4001-4008 | fixed text | - | - | - | - | - | - |
| 4010 | fixed text | script (file name from the catalog) | SID of the caller or `-` | caller is an elevated administrator: `True` / `False` | run ID | - | - |
| 4011 | fixed text | script | result: `ExitCode` | exit code: `0` | duration in seconds | SID of the caller or `-` | run ID |
| 4012 | fixed text | script | result: `ExitCode`, `Timeout`, `StartError`, `PrivilegeError` (the service could not remove `SeLoadDriverPrivilege` from the script) or `ServiceStopped` (the stop of the service ended the run; exit code `-`) | exit code, `-` without one | duration in seconds | SID of the caller or `-` | run ID |
| 4013 | fixed text | type of the check (`Id` in `Health_Config.xml`, for example `Disk`, `Services`) | name of the row (for example the drive or the service, can be empty = `-`) | previous status (`OK`, `Pending`, `Unknown`, or `-` when the service knew no status of the row: first check without `Health.reported.json`, or a new row) | - | - | - |
| 4014 | fixed text | app ID (GUID of the Intune app, lower case) | error code as `0x` and eight hex digits (for example `0x87D1041C`) | previous state (`EnforcementState` of the cache, for example `2000`, or `-` at the first check) | - | - | - |
| 4015 | fixed text | exit code (`20` or `22`) | HRESULT as `0x` and eight hex digits (`0x00000000` for 22) | step: `Reset`, `Stop` or `Start` | - | - | - |
| 4016 | fixed text | end time in UTC (`yyyy-MM-ddTHH:mm:ssZ`) | cut to 72 hours: `True` / `False` | - | - | - | - |
| 4017 | fixed text | reason: `Expired`, `Removed`, `Invalid` or `Unsafe` | - | - | - | - | - |
| 4018 | fixed text | - | - | - | - | - | - |
| 4019 | fixed text | - | - | - | - | - | - |
| 4020 | fixed text | - | - | - | - | - | - |
| 4021-4023 | fixed text | - | - | - | - | - | - |
| 4024 | fixed text | KB number (for example `KB5143579`, or `-` for an update without one, such as a driver) | error code of the last attempt as `0x` and eight hex digits (for example `0x800F081F`) | number of failed attempts | update ID (GUID of the update in Windows Update, lower case) | - | - |
| 4025 | fixed text | status as Windows reports it: `NotStarted` or `InProgress` | error code as `0x` and eight hex digits, or `-` without an error | ID of the event that Windows wrote for the error in the log *System* (for example `1795`), or `-` | previous status (`NotStarted`, `InProgress`, `Updated`, or `-` when the service knew none) | - | - |
| 4099 | fixed text | event ID that was limited (for example `4002`) | number of entries left out in that window | - | - | - | - |

The run ID (8 characters such as `K7M2QX4P`) is the same value as in the start and end line of `SelfXService.log`, in
every line of the script log (`[Run <run id>]`), in the answer to the window and in the ticket that is opened from the result of the run (see [Architecture](Architecture.md#pipe-protocol); what it is and how to use it: [Run ID](Configuration.md#run-id)). 4010 and its 4011 or 4012
carry the same run ID; `-` when there is none. A query on 4012 that reads field 7 finds the run in the log.

Example (PowerShell, as administrator or user):
`Get-WinEvent -FilterHashtable @{ LogName = 'SelfX'; Id = 4012 } | ForEach-Object { $_.Properties[1].Value }`
lists the scripts of the failed actions.

Event 4014 takes its values only from the service's own reading of the local cache of the Intune
Management Extension (`HKLM\SOFTWARE\Microsoft\IntuneManagementExtension\Win32Apps`, read only): no
app name, no user, no detail text, nothing that a client sent. An entry without a valid error code
or with an ID that is not a GUID is not written. The row `Applications` itself still gets 4013.

The events 4024 and 4025 come from what Windows stores on the device (update history, registry), read by the health check as
SYSTEM: no title of an update, no user, no detail text. Their rows are *Pending*, never *Error*, so 4013 does not name them.

### The file lists `SelfX.Code.json` and `SelfX.Config.json`

The package build writes the SHA256 of every installed file to one of two lists. `SelfX.Code.json`
holds the programs, libraries and the scripts, language files and images of the project;
`SelfX.Config.json` holds the settings files, everything below `Branding` and your own scripts and
language files. Every file is in exactly one list; a file in both lists, in none, or in the wrong
list is refused. The lists are created again with every build; you do not have to maintain
anything by hand. A changed company logo changes only `SelfX.Config.json`.

- `Install.ps1` checks before and after copying that every file matches the list and that no
  file without an entry is in the package.
- The service checks before **every** start (action, health check, background check) that all
  listed files are unchanged, that no file without an entry is in the folder and that no link is
  in the way. On a deviation it starts nothing and writes event 4005.
- Before the file check, the service checks the rights of the installation: only SYSTEM,
  Administrators and TrustedInstaller may change the install folder, `App`, `Config` and every
  file and folder below them, and nobody else may remove or take over a folder above them (the same
  rule as for PowerShell 7). In the private copy `System`, which the service reads and starts from, no
  other identity may have any right at all, no entry may be a link and the owner must be SYSTEM or
  Administrators. Otherwise it starts nothing and writes event 4005 with its own text,
  also with `Service_FileCheck` = `Audit` and in both trust modes. While `Config` is missing for a
  moment (update with the configuration package) or `System` is missing, it starts nothing and writes only the SelfX log.
  `Install.ps1` sets these rights with every full installation and removes rules of other identities
  on the install folder, `App` and `Config`.
- Before that, the service reads the trust anchor that `Install.ps1` wrote (event 4006 when it is
  missing, invalid or not protected). A device installed with `-TrustedSigner` additionally checks
  signatures before every start: the two lists against the signed catalogs, every listed script and
  library by its embedded signature, the settings files against `SelfX.Config.cat` (event 4007). The
  checked files stay open, and so unchangeable, until the script has ended. Revocation is checked
  from the local cache only, so the service does not wait on a device without a network
  ([Architecture](Architecture.md#the-mode-signature-in-the-service)).
- For the first rollout you can set `Service_FileCheck` to `Audit` (log only).
- The libraries `Audio\SelfXAudio.dll` (action "No
  sound on this PC"), `Disturb\SelfXDisturb.dll` (hint before disruptive actions) and `Native\SelfXNative.dll` (taskbar identity of the window,
  icon handles of the status icon, check that the pipe belongs to the service, DPI of the UI thread, Mica and frame of the window) are also checked **when loaded** and kept open meanwhile, so that they cannot
  be replaced between the check and loading.
- Limit: the check detects accidents (broken or partial update) and a replaced `SelfX.exe`, but
  not an attacker with administrator rights. The folder rights and App Control help against
  that.

Which file belongs to which class, the split into the code list and the configuration list and the
planned trust modes are described in [Architecture](Architecture.md).

### Execution policy `-ExecutionPolicy Bypass`

The service, the starter, the window, the status icon and the health check start PowerShell with
`-ExecutionPolicy Bypass`. This is intended: the scripts are in the protected installation
folder, and the execution policy is not a security boundary anyway. The file list and App Control
provide protection.

If your group policy enforces `AllSigned`, `Bypass` has no effect. Then sign all SelfX scripts
(the files in `Sources`, all check and action scripts, also `Collect-DeviceLogs.ps1`) with a
trusted code signing certificate. There is no signing concept of its own.

### Service privileges

The service runs as LocalSystem. `Install.ps1` limits its token with `sc.exe privs` to the
required rights (`Service_Privileges` = `Restricted`, default). Dangerous rights such as
`SeTcbPrivilege`, `SeDebugPrivilege`, `SeCreateTokenPrivilege` and `SeSecurityPrivilege` are then
not held by the service.

| Right | Purpose |
|---|---|
| `SeChangeNotifyPrivilege` | every process |
| `SeImpersonatePrivilege` | check the pipe client |
| `SeCreateGlobalPrivilege` | global objects of the service |
| `SeShutdownPrivilege` | action Restart |
| `SeSystemtimePrivilege` | synchronize the time |
| `SeBackupPrivilege`, `SeRestorePrivilege`, `SeTakeOwnershipPrivilege` | file repairs (for example spooler) |
| `SeManageVolumePrivilege` | disk check |
| `SeLoadDriverPrivilege` | restart the network adapters (Windows refuses the restart of a network adapter without it); only `SelfX_Device_AirePlaneMode.ps1` keeps it |

The service removes `SeLoadDriverPrivilege` for good from every other script it starts, right after
the start. In the token of the service the right is present but not enabled, so a script would have
to enable it itself. If the removal fails, the script is ended and the action fails (event 4012 with
the result `PrivilegeError`).

Check: `sc.exe qprivs SelfXService`. If setting fails, `Install.ps1` only reports a warning
(Autopilot never fails because of it). `Service_Privileges` = `Default` keeps all rights and is
meant only for troubleshooting. Test every system action once on a test device before
deployment.

## Troubleshooting

| Message or situation | Meaning and solution |
|---|---|
| Installation ends with exit code 1618 | Transient: another run of `Install.ps1` is in progress (for example Intune and a run by hand), a folder of SelfX is in use (a file in it is open, for example a script of a running action or a `SelfX.exe` that still runs), the service does not stop within 60 seconds (for example an action of the service hangs) or stays registered, or files stay in use at the uninstallation, or the .NET 10 runtime is missing or too old (the output names the minimum version; install it, [3.3](#33-net-10-runtime-as-its-own-win32-app)). Nothing was changed, or the version of before runs again. Intune tries again three times, five minutes apart. If it stays: close the program that holds the file (the message names the folder) or restart the device. When the run continued an interrupted update, the next try finishes its way back. |
| Installation ends with exit code 1 | For a failure after the start of the log, the last line of `Install.log` names the reason; the checks before it (signature, hash, file lists, Windows version, rights, `-InstallFolder`) write no log, run the install command in an elevated console to read their text. The existing installation stays unchanged or, when the update failed after the exchange, comes back (`The update failed, the version of before was put back and runs again: …`). |
| `The update failed (…) and the way back did not finish (…)` | Rare: also the way back failed (for example a service that Windows keeps marked for deletion, or a file locked by another program). The message says whether the files of before are already back in the install folder or still in `%ProgramFiles%\SelfXService.UpdateOld`. Run the package again (Intune does it by itself, the detection reports "not installed"); it finishes the way back first. If the service stays marked for deletion, close the Services console or restart the device first. |
| `Work folders of an interrupted update found: …` in `Install.log` | An earlier run stopped in the middle (power loss, ended task). `RolledBack`: the version of before was put back first, then the package was installed. `Completed`: the earlier run was complete, only the work folders were removed. `Discarded`: a work folder that the installer did not make was removed without being used. Nothing to do. |
| `Trust mode Signature: … have no valid signature of an allowed signer` | A program or script of the package is not signed, was changed after signing, is signed by a certificate that is not in `-TrustedSigner`, or its certificate chain is not trusted on the device (reason in brackets: `NotSigned`, `HashMismatch`, `SignerNotAllowed`, `NotTrusted`). This message is not in `Install.log`: run the install command in an elevated console to read it. |
| `The package is signed … but -TrustedSigner was not given` | A signed package was installed without `-TrustedSigner`. Add the parameter to the install command. |
| Intune does not detect an update | You did not upload the detection script of this version. Upload `build\SelfX-Service-<version>.Detection.ps1`, not a copy from the repository. |
| Defender blocks a SelfX program (Defender notification, event 1121 for the rule `01443614-cd74-433a-b99e-2ecdc07bfc25`) | The ASR rule for executable files decided against the file. Find the file with `tools\Get-SelfXAsrEvents.ps1` and follow [Defender ASR: rule for executable files](#defender-asr-rule-for-executable-files). |
| The service does not start, or `SelfX.exe` ends at once without a window | The .NET 10 runtime was removed or is too old. Install it again ([3.3](#33-net-10-runtime-as-its-own-win32-app)) and restart the device. `Detection.ps1` reports SelfX as not installed, so Intune brings it back together with its dependency. |
| SelfX starts no action | PowerShell 7 is missing or too old (warning in `Install.log`). Install the current PowerShell 7 ([3.2](#32-powershell-7-as-its-own-win32-app))). |

## Deployment checklist

1. Configuration adjusted (branding, support contacts, features) and all XML files valid.
2. `Version.txt` and `$ExpectedVersion` are the same and new; history added in `Detection.ps1`.
3. All tests run without errors.
4. Release archive downloaded and SHA256 checked, AppLocker rules replaced (if used).
5. Package built; `.intunewin` **and** `…Detection.ps1` from `build` used.
6. The .NET 10 runtime (x64) and PowerShell 7 set up as Win32 apps and as dependencies, Microsoft Update or WSUS on for both; requirement
   rule Windows 11 25H2 set; none of the three apps blocks the ESP.
7. Checked on a test device (new installation, update, uninstall, standard user, Autopilot; if your tenant uses the ASR rule for
   executable files, also its events: [Defender ASR](#defender-asr-rule-for-executable-files)).
8. Deploy to a pilot group first, then broadly.
