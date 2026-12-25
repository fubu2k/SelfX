<#
.SYNOPSIS
    Install SelfX files, the local Windows service, and machine-wide shortcuts.

.DESCRIPTION
    Runs elevated, normally as SYSTEM via Intune/SCCM, started with 64-bit Windows PowerShell 5.1 (powershell.exe). PowerShell 7 first (P7):
    Windows PowerShell 5.1 starts the script once in PowerShell 7 at its fixed path (%ProgramFiles%\PowerShell\7\pwsh.exe, minimum version,
    rights, no link, signed under a Microsoft root) and ends with its exit code; without a usable PowerShell 7 it runs on in 5.1 with a
    warning. Install.log names the PowerShell of the run.
    Requires Windows 11 25H2 (build 26200) or newer, or Windows Server 2022 or 2025 with Desktop Experience (build 20348 or newer;
    there SelfX works as on a terminal server). On older builds, on Server Core, on a domain controller and on Windows Enterprise
    multi-session it stops before anything is changed.
    Update with a way back (R3): after every check of the package, App (code) and Config (configuration) are copied into the work folder
    InstallFolder.UpdateStage next to the install folder (rights SYSTEM and administrators full control, users read and execute from the
    moment it is created) and checked there while the installed version keeps running. Only then the service is stopped, open SelfX windows
    and status icons of all users are closed (they keep App\Native\SelfXNative.dll and SelfX.exe loaded), the content of InstallFolder
    (default ProgramFiles\SelfXService; the folder itself is kept, so the paths of SelfXService.exe and SelfX.exe do not change) is moved into
    InstallFolder.UpdateOld and the new App and Config are moved in (renames on the same volume, locked entries are retried for 20 seconds).
    The service stays registered when its path is the same. The update is complete when the empty protected folder InstallFolder.UpdateDone
    exists. A failure before that puts the version of before back (files, trust anchor, version in Apps & Features, service, status icon; a
    version before 3.1.0 gets its files back, its service only when it is still registered with an existing program) and ends with exit
    code 1. A run that stopped in the middle (power loss) is finished (UpdateDone) or undone (UpdateOld, with the phase of the way back in
    SelfX.Update.json / SelfX.Undo.json) at the next start; a work folder that is a junction, a link or not protected is never used and is
    removed with the delete helper.
    Move from the folders until 3.1.2 (ProgramFiles\SelfX, ProgramData\SelfX): the version there keeps its files until the new one is
    complete. A failure registers it again at its place. At the end App, Config and System are removed there (only with the lists of SelfX;
    other files stay), and Reports, Cache and Inventory of the former data folder (only with the rights of SelfX). Its logs stay.
    Private copy for SYSTEM (F15/F16/F24): App and Config are written a second time into InstallFolder\System\App and System\Config,
    with rights for SYSTEM and Administrators only (owner SYSTEM or Administrators, not inherited, no other identity), every folder and
    file created with these rights in the same call. Users read App and Config (window, catalog, language files, user scripts); anyone
    who can read a file can lock it, so the service reads, checks and starts only the private copy. Both copies must match the same lists
    (Test-SelfXInstalledFiles); -ConfigOnly replaces Config and then System\Config.
    The package's App and Config end up in InstallFolder\App and InstallFolder\Config, with Uninstall.ps1 in App; Install.ps1 installs the service SelfXService.exe and the console-less
    starter SelfX.exe (SelfXLauncher.cs) used by the shortcuts and the status icon. Both are .NET 10
    programs that use the .NET 10 runtime (x64) of the device and are built centrally by
    tools\Build-SelfXBinaries.ps1 into the folder Bin of the package (installed into App). Before anything on the device is
    changed, Install.ps1 checks them: the manifest Bin\SelfX.Binaries.json must list the SHA256 of the
    sources in the package and of each file. A missing Bin folder or any failed check stops the
    installation with the old installation still in place (nothing is compiled on the device any more).
    .NET runtime: before anything is changed, the runtime Microsoft.NETCore.App 10.0.x (stable, $SelfXMinimumRuntime or newer) must be in its
    default folder, only SYSTEM, administrators and TrustedInstaller may change it, and SelfXService.exe of the checked package must start with it
    (/runtimeprobe). A missing or too old runtime ends the run with 1618 (Intune tries again), an unsafe one, a failed probe or a variable
    DOTNET_ROLL_FORWARD* of the machine or the service with another value than LatestPatch with 1; the installed version keeps running in every
    case, and an interrupted update is finished or rolled back only once the runtime is there. The line of such a stop also goes into
    Logs\Install.log when ProgramData\SelfXService is protected. SelfX never downloads or installs the runtime. -ConfigOnly makes the same check.
    Trust mode (docs\Architecture.md): without -TrustedSigner the mode is Hash, as before (the files need no signature;
    AppLocker/WDAC allow them with hash rules). With -TrustedSigner <thumbprint>[,<thumbprint>] the mode is Signature:
    every .exe, .dll, .ps1, .psm1 and .psd1 of the package must have an Authenticode signature with the status Valid of one of
    the given signers (SHA1 thumbprints, 40 hexadecimal characters), Config\SelfX.Config.cat must be signed by one of them and
    match the folder Config, and SelfX.Code.cat (top of the package) must be signed by one of them and match everything else in
    the package (App, Bin, Service, the scripts at the top; so SelfX.Code.json, the language files and the images are covered
    too). SelfX.Code.json and SelfX.Config.json are checked in both modes. Any difference stops the installation before
    anything on the device is changed. The two catalogs are installed next to the lists (App\SelfX.Code.cat,
    Config\SelfX.Config.cat): the service checks the lists against them before every start. The revocation check
    is the one of Windows (Get-AuthenticodeSignature): a revocation list that cannot be reached does not make a signature
    invalid. After the files are installed, the anchor is written to HKLM\SOFTWARE\SelfX\Trust: Mode (Hash or Signature) and
    Signers (REG_MULTI_SZ, only in the mode Signature); SYSTEM (S-1-5-18) and Administrators (S-1-5-32-544) have full control,
    users (S-1-5-32-545) can read. A device whose anchor says Signature is installed in the mode Hash only with the explicit
    switch -AllowHashMode (protection against a downgrade); -AllowHashMode together with -TrustedSigner is an error.
    Parameters are bound by name only.
    Mode -ConfigOnly (package of the assistant that holds only Install.ps1, Config, Detection.ps1 and the licence texts in Licenses): replaces the folder Config of an existing
    installation and nothing else; the service, the programs, the shortcuts and the trust anchor are not touched and nothing is
    restarted (the service reads its settings anew at every use; an open SelfX window keeps its texts until it is closed). The
    trust mode is the one of the anchor on the device: -TrustedSigner and -AllowHashMode are errors. Mode Signature: Install.ps1
    and every script of the package must be signed by a signer of the anchor, Config\SelfX.Config.cat must be signed by one of
    them and match Config; mode Hash: no catalog. Config\SelfX.Config.json must list exactly the files of Config and must have
    MinCodeVersion; the installed code (ToolVersion of App\SelfX.Code.json) must not be older. Settings that are applied only at
    installation (shortcuts, status icon entry, icon, service privileges) must not differ from the installed Tool_Config.xml: such
    a change needs the full package. The new folder is built next to the install folder (InstallFolder.ConfigStage), checked
    there, and exchanged by two renames (the old one becomes InstallFolder.ConfigOld); an error at any step puts the old folder
    back. A script of an action that is running keeps the folder locked: the exchange is retried for 20 seconds, then it stops
    and the old configuration stays. No change before all checks have passed. Exits 0 or 1 as the full installation does.
    Creates the Windows event log SelfX (Applications and Services Logs, source SelfXService, 20 MB, oldest entries overwritten)
    and moves the source of older versions out of the Application log; a failure there is a warning and does not stop the installation.
    Registers and starts an automatic LOCAL SYSTEM service with recovery restart actions.
    Creates the key of the debug mode HKLM\SOFTWARE\SelfX\Diagnostics with the rights of the trust anchor (owner Administrators,
    SYSTEM and Administrators full control, users read, not inherited); a value DebugUntilUtc stays, every other value and sub key
    is removed; a key that is already as expected is not touched (its last write time starts the 72 hours of the debug mode).
    Creates the key HKLM\SOFTWARE\SelfX\Service with the same rights, in which the service publishes the name of its pipe (value
    PipeName) when another process holds the fixed name; a key that is not as expected is deleted and created again.
    Restricts installed files against user modification and ProgramData\SelfXService logs and the
    status cache to SYSTEM/administrators. Creates ProgramData\SelfXService\Logs\Users, in which users
    may only create their own log folder (CREATOR OWNER) and cannot list or read other folders
    (logs of the SelfX window, the status icon and the user actions, SelfXLog.ps1). Creates configured public desktop/Start Menu shortcuts (and removes the shortcut of the old default name) and the
    HKLM Apps & Features entry, using Brand_Icon when a valid .ico exists. When Show_Tray_Icon
    is True in Tool_Config.xml (on Windows Server also TerminalServer_Tray = On, default Off), the HKLM Run entry "SelfXTray" starts the
    status icon (SelfX_Tray.ps1) at every sign-in for all users; otherwise the entry is removed. When the installer runs as SYSTEM,
    the new status icon is then started right away in every active user session with the
    (not elevated) rights of the signed-in user (SelfXSessionStarter.dll from Bin, loaded from the package);
    in other contexts it appears at the next sign-in. A failed start is logged and does not
    fail the installation. Reinstallation
    removes local customizations in InstallFolder and interrupts service actions. No Windows
    restart is requested. Exits 0 on success or 1 for caught installation failures; initial
    privilege, edition and bitness checks throw before the installation try block.

.NOTES
    Name    : Install.ps1
    Package : SelfX Service
    Context : Installer (SYSTEM via Intune/SCCM)
    Version : 3.1.29
    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               Code and configuration in two folders: the package has App\ and Config\, the device gets
                                              InstallFolder\App (programs, libraries, scripts, Uninstall.ps1, SelfX.Code.json) and InstallFolder\Config
                                              (settings, Branding, own scripts and language files, SelfX.Config.json), rights unchanged; an
                                              installation in the old layout is removed completely before the copy, and afterwards the install
                                              folder may hold nothing but App and Config; a package in the old layout (Sources) is refused
    3.1.0    2026-11-27  fubu2k               Text overrides: Texts/<culture>.xml is accepted in SelfX.Config.json (placement rule); nothing below Texts
                                              may be in SelfX.Code.json
    3.1.0    2026-11-27  fubu2k               Security: trust mode Signature with -TrustedSigner (every .exe, .dll and script of the package signed by
                                              an allowed signer, signed catalogs Config\SelfX.Config.cat and SelfX.Code.cat, checked before anything
                                              is changed); trust anchor HKLM\SOFTWARE\SelfX\Trust (Mode, Signers) in both modes; -AllowHashMode for
                                              the change from Signature to Hash; parameters are bound by name only
    3.1.0    2026-11-27  fubu2k               Trust mode Signature: the signed catalogs are installed (SelfX.Code.cat into App, Config\SelfX.Config.cat
                                              into Config) and compared with the checked catalogs after the copy; the service reads them
    3.1.0    2026-11-27  fubu2k               Mode -ConfigOnly: a package with only Install.ps1 and Config replaces the folder Config of an existing
                                              installation (checks like the full installation, MinCodeVersion, no change of install-time settings,
                                              exchange by rename with rollback); service, programs and trust anchor stay untouched
    3.1.0    2026-11-28  fubu2k               Windows Server 2022 and 2025 with Desktop Experience (build 20348 or newer) are supported next to
                                              Windows 11 25H2; Server Core, domain controllers and Windows Enterprise multi-session stop the
                                              installation before anything is changed (Test-SelfXWindowsSupport)
    3.1.0    2026-11-28  fubu2k               New library Disturb\SelfXDisturb.dll (state of the notification area): expected, checked and installed like
                                              Audio\SelfXAudio.dll
    3.1.0    2026-11-28  fubu2k               New library Native\SelfXNative.dll (native calls of the window and the status icon): expected, checked and
                                              installed like Disturb\SelfXDisturb.dll. Before the payload is replaced, open SelfX windows are closed
                                              too (like the status icons and like Uninstall.ps1), because they keep the library loaded
    3.1.0    2026-11-29  fubu2k               New library Search\SelfXSearch.dll (state of the Windows Search catalog, read only, loaded by the health collection as
                                              SYSTEM): expected, checked and installed like Native\SelfXNative.dll
    3.1.0    2026-11-28  fubu2k               Trust mode Signature: Detection.ps1 at the top of the package needs no embedded signature (exactly this one
                                              path, Test-SelfXUnsignedPackageFile); a full package still covers it with SelfX.Code.cat
    3.1.0    2026-11-28  fubu2k               Own event log SelfX (Applications and Services Logs) with the source SelfXService, 20 MB, oldest entries
                                              overwritten (Initialize-SelfXEventLog); the source of older versions is moved out of the Application log
                                              (its old entries stay there); a failure is a warning, not a stop
    3.1.0    2026-11-28  fubu2k               -ConfigOnly: the package may hold Detection.ps1 at the top (the configuration package of the wizard keeps
                                              it); it is neither run nor installed
    3.1.0    2026-11-28  fubu2k               sc.exe and icacls.exe with the full path of System32 (no search through PATH as SYSTEM)
    3.1.0    2026-11-29  fubu2k               Settings file Assist_Config.xml (on-premises AI interface) in the list of the configuration files
    3.1.0    2026-11-29  fubu2k               New program Assist\SelfX.Assist.exe (MCP client of the AI help): expected, checked and installed like the other files
                                              of Bin; a running request is ended before the payload is replaced; event source SelfXAssist in the log SelfX
    3.1.0    2026-11-29  fubu2k               On-premises AI interface removed: no program Assist\SelfX.Assist.exe, no settings file Assist_Config.xml,
                                              no event source SelfXAssist
    3.1.0    2026-11-29  fubu2k               Windows SDK projection removed: no Bin\WinRT and no App\WinRT (an update removes the old folder with the
                                              rest of the install folder); a package with Bin\WinRT or with an unexpected entry in Bin\SelfX.Binaries.json
                                              is refused; before the install folder is emptied every SelfX process is ended (window, status icon, checks
                                              and actions of the service: PowerShell and SelfX.exe with a file of the install folder, Select-SelfXProcess)
    3.1.0    2026-11-29  fubu2k               S1: the install folder, App and Config get their inherited rights back first (/reset, each folder alone,
                                              no /T), then the three rules (Set-SelfXInstallFolderRights): a rule of another identity from before no
                                              longer survives an update. S4: both icacls calls of Logs\Users are checked and stop the installation
                                              (Initialize-SelfXUserLogFolder); sc.exe description and failure write a warning when they fail
    3.1.0    2026-11-29  fubu2k               An update removes the shortcut of the old default name at the public desktop and the machine Start Menu, but only a plain
                                              file that points to SelfX.exe of the install folder (no link is followed; a company name is never touched)
    3.1.0    2026-11-29  fubu2k               Apps & Features: DisplayName is SelfX Service (the key name SelfX and the Publisher SelfX stay)
    3.1.0    2026-11-30  fubu2k               An empty Shortcut_Name does not stop the cleanup of the old shortcut (empty string allowed)
    3.1.1    2026-12-02  fubu2k               B47: SeLoadDriverPrivilege in the list of the service (restart of the network adapters); set on every
                                              installation and update; the service removes it from every other script
    3.1.1    2026-12-03  fubu2k               R1-R: creates HKLM\SOFTWARE\SelfX\Diagnostics with the rights of the trust anchor and checks it
                                              (Set-SelfXDiagnosticsKey, Test-SelfXDiagnosticsKeyState); DebugUntilUtc stays; a clean key is not touched
    3.1.1    2026-12-03  fubu2k               R1-R review: a repair of an unsafe or inherited owner or rights also deletes DebugUntilUtc
    3.1.2    2026-12-03  fubu2k               R3: update with a way back: the new App and Config are copied and checked in InstallFolder.UpdateStage
                                              before the service is stopped, exchanged by renames (old content in InstallFolder.UpdateOld), and a
                                              failure puts the version of before back with its anchor, service and status icon
                                              (Invoke-SelfXPayloadExchange, Undo-SelfXPayloadExchange); an interrupted run is finished or undone at the
                                              next start (Restore-SelfXInterruptedUpdate); the service is stopped instead of deleted until the files
                                              are exchanged; Clear-SelfXInstallFolder removed. -ConfigOnly: Reset-SelfXConfigFolderRights resets only
                                              the folder Config (no /T, no /C); a configuration package is refused while an update is unfinished
    3.1.3    2026-12-03  fubu2k               R3-R: the way back keeps its phase (SelfX.Update.json is renamed to SelfX.Undo.json once every new entry is out;
                                              then only the rest comes back, Revert and RestoreService can run again); the state file is flushed before the
                                              first move and an unreadable one never counts as "no installation"; the service stays registered when its path
                                              is the same (Set-SelfXServiceRegistration; deleted only for another path or the change to Service_Privileges =
                                              Default) and a deleted service that stays registered stops with a message; the update is complete when the
                                              protected folder UpdateDone exists; the layout of before is kept in the state file and a version before 3.1.0
                                              is put back without registering its service; the steps are named functions (Install-SelfXRegistration,
                                              Restore-SelfXRegistration, Restore-SelfXService, Test-SelfXTrayRestart); after an interrupted update the trust
                                              mode of the state of before is compared with the package; every check that changes nothing comes before the
                                              data folder; limits as constants; Test-SelfXWorkFolderSafe never enters a junction
    3.1.4    2026-12-03  fubu2k               R3-R2: the way back removes UpdateDone first; a kept service must also run as LocalSystem in its own process
                                              (Get-SelfXServiceConfig; another account, another type or an unreadable value registers it anew); the run that
                                              finishes an interrupted update stands inside the Try whose Finally starts the status icon again; the clean-up
                                              after a complete update stops at the first work folder it cannot remove (UpdateDone stays while UpdateOld is there)
    3.1.5    2026-12-04  fubu2k               P7: PowerShell 7 first (Get-SelfXPowerShell7Restart, Start-SelfXPowerShell7: once, fixed path and command line,
                                              exit code of the child); runs in PowerShell 7 (the refusal of PowerShell 7 is gone); SHA256 through .NET
                                              (Get-SelfXFileSha256 instead of Get-FileHash); Microsoft.PowerShell.Security loaded from $PSHOME; the event log
                                              through [System.Diagnostics.EventLog] with the message file of the .NET Framework; one line in Install.log
    3.1.6    2026-12-04  fubu2k               P7-R: probe of pwsh.exe before the restart (Test-SelfXPowerShell7Start: -Version, exit code 0 within 30 s);
                                              signer Microsoft Corporation besides the root; PowerShell 7 starts in System32 (New-SelfXPowerShell7StartInfo) and
                                              -InstallFolder is passed only as a full path; the 64-bit check comes before the restart (a 32-bit PowerShell never
                                              starts PowerShell 7); the waiting Windows PowerShell 5.1 of the restart is not ended (Get-SelfXRestartParentId)
    3.1.7    2026-12-04  fubu2k               P7-R14: stops when -InstallFolder is not a full path (drive letter and backslash, or a UNC path)
    3.1.8    2026-12-04  fubu2k               P7-N2: the subject of the signer of pwsh.exe is read by Test-SelfXSignerSubject (same text in the three
                                              scripts); a subject with a quotation mark is refused, the run then stays in Windows PowerShell 5.1
    3.1.9    2026-12-04  fubu2k               R5b (from main): on Windows Server the Run entry of the status icon only with TerminalServer_Tray = On (default Off; Test-SelfXTrayWanted,
                                              parameter WindowsKind of Install-SelfXRegistration and Restore-SelfXService); an update removes the entry of before on a server
    3.1.10   2026-12-04  fubu2k               P7-N3: stops before any change when -InstallFolder is a root, the Windows folder or a folder below it,
                                              Program Files, Program Files (x86), ProgramData, a path that GetFullPath changes, a device path, or a folder
                                              with other content than SelfX (Test-SelfXInstallFolderTarget, same text in Uninstall.ps1)
    3.1.11   2026-12-04  fubu2k               E2 (R6b): exit codes for Intune as named constants: 0 success, 1618 transient failure (folder in use, service does not stop or
                                              disappear; Intune "Retry"), 1 every other failure; a refused package, signature, hash, Windows version, unsafe rights and a failed
                                              way back are never transient
    3.1.12   2026-12-04  fubu2k               R6b-R8: Move-SelfXFolderWithRetry registers a transient failure only for a folder in use (Test-SelfXFolderInUse:
                                              access denied, sharing or lock violation), not for a missing folder or a target that exists; R6b-R5,
                                              R6b-R10: the comment of the exit code block names the interrupted update and the unhandled exception
    3.1.13   2026-12-04  fubu2k               R6b-R12: Stop-SelfXService sends the stop without waiting and waits at most 60 s for the state Stopped;
                                              a service that does not stop by then ends the run with 1618 instead of holding it without a limit
    3.1.14   2026-12-05  fubu2k               -ConfigOnly: the package may hold the folder Licenses at the top (the licence texts that the configuration
                                              package of the wizard carries); only files with the fixed names of the licence texts, no sub folder; it is
                                              neither run nor installed
    3.1.15   2026-12-05  fubu2k               R7: the source of SelfXService.exe is the folder Service\SelfXService (partial files); every .cs file of it
                                              must match SelfX.Binaries.json, and a source of the folder that the manifest lists but the package
                                              does not have, a sub folder, a link or another file in the folder stops the installation
    3.1.16   2026-12-06  fubu2k               F1: Initialize-SelfXDataFolder is one call of the helper (/securedata:): ProgramData\SelfX is created with its
                                              final owner and rights in one step, an existing folder is judged, locked and then cleaned on one handle; a
                                              link, a file, a folder of another owner or one that another account may change is deleted and created again;
                                              no Get-Item, New-Item or icacls on the path any more
    3.1.17   2026-12-06  fubu2k               F15/F16/F24: private copy InstallFolder\System (System\App, System\Config) for the service, readable only by
                                              SYSTEM and Administrators: Copy-SelfXSystemCopy (every folder and file created with its rights in one call,
                                              a file checked on its own handle before it is written), Test-SelfXPrivateTree; Test-SelfXInstalledFiles
                                              checks both copies against the same lists and allows System in the install folder; the update moves
                                              System with App and Config; -ConfigOnly replaces Config and then System\Config (work folders
                                              InstallFolder.SystemConfigStage and .SystemConfigOld) and refuses an installation without the private copy
    3.1.18   2026-12-06  fubu2k               F9: creates HKLM\SOFTWARE\SelfX\Service (key in which the service publishes its pipe name) with the rights
                                              of the trust anchor (Set-SelfXServiceKey, Test-SelfXServiceKeyState); a key that is not as expected is
                                              deleted and created again with its owner and rights in one step; a clean key is not touched
    3.1.19   2026-12-06  fubu2k               One run at a time (Enter-SelfXInstallLock): every run (also -ConfigOnly) creates InstallFolder.InstallLock
                                              with CreateNew, no sharing, DeleteOnClose and the rights of the private copy in one call, and keeps it open
                                              until it ends; while another run holds it, the run changes nothing and ends with 1618. A file left at the
                                              name (power loss) is deleted (DeleteFile removes a link, never its target) and the lock is taken again; a
                                              folder or a junction at the name stops the run (exit code 1)
    3.1.20   2026-12-08  fubu2k               New folders ProgramFiles\SelfXService and ProgramData\SelfXService. Move from the former folders (until 3.1.2):
                                              the version there is registered again after a failure (layout Former, Restore-SelfXFormerRegistration); at the
                                              end only its own files are removed (Remove-SelfXFormerInstallation); the lock of the former folder is held too
    3.1.21   2026-12-08  fubu2k               Installation on the rest of an uninstallation that ended with 1618: folders without a file count as empty
                                              (Test-SelfXInstallFolderTarget); a program to which neither the service nor the entry in Apps & Features points
                                              is no version to go back to (Test-SelfXUninstallRest), so a failure registers no service from the rest
    3.1.22   2026-12-09  fubu2k               Windows Server with Desktop Experience is recognised by ServerLevels\Server-Gui-Shell (the name Windows writes) or
                                              ServerGuiShell (Get-SelfXServerGuiShell); before, every server was refused as Server Core
    3.1.23   2026-12-09  fubu2k               The programs use the .NET 10 runtime of the device: version, place, rights and a probe before the first change, also
                                              with -ConfigOnly (Test-SelfXDotNetRuntime, Test-SelfXRuntimeProbe, Assert-SelfXRuntime); missing or too old = 1618;
                                              the helper runs without DOTNET_*, CORECLR_* and COMPlus_* (Invoke-SelfXWithoutRuntimeVariables)
    3.1.24   2026-12-09  fubu2k               Review of the .NET runtime: a folder above it may not be deleted by others (Delete, GENERIC_ALL); a variable
                                              DOTNET_ROLL_FORWARD* of the machine or the service stops the run with 1 (Get-SelfXRollForwardProblem); the
                                              line of a run without runtime also goes into Install.log under the rule of -ConfigOnly
                                              (Start-SelfXCheckedTranscript); the lock block SELFX-LOCK is shared with Uninstall.ps1    3.1.25   2026-12-09  fubu2k               Comment in the catch of Get-SelfXServerGuiShell: an unreadable value counts as no desktop (fail closed)
    3.1.26   2026-12-13  fubu2k               F33: a registered service is never deleted to register it again (a handle that a standard user holds on it would
                                              keep it marked for deletion, so neither the new nor the old version could start it): another path, account or
                                              type is changed in place (Set-SelfXServiceConfig, Win32_Service.Change) and read again; the change to
                                              Service_Privileges = Default removes the list of required privileges (Remove-SelfXServicePrivilegeList)
    3.1.27   2026-12-13  fubu2k               F24: the delete helper and its list are taken from the private copy System\App when it is there (a user
                                              cannot hold them with an oplock); a delete helper that ended at its time limit makes the data folder
                                              step end with 1618; the exit code block names this case
    3.1.28   2026-12-13  fubu2k               F34: a data folder that belongs to another account and cannot be replaced is left alone: the run takes
                                              the published folder, the fixed one or a new fallback SelfXService.<32 hex> and publishes the name in
                                              HKLM\SOFTWARE\SelfX\Service (value DataFolder, Publish-SelfXDataFolder); Get-SelfXDataRoot (block SELFX-
                                              DATAROOT); the service key may hold DataFolder
    3.1.29   2026-12-25  fubu2k               A program that a user holds open cannot keep the run waiting or stop the service: files that users
                                              may read are opened with a time limit (Open-SelfXFileLimited), SelfXService.exe is pinned before the
                                              service stops, -ConfigOnly and the way back read the private copy System.
    3.1.29   2026-12-25  fubu2k               The way back gives the rights again before it exchanges the folders; the file lists are checked
                                              before users get rights; the work folders of an update give users no right.
    3.1.29   2026-12-25  fubu2k               The shortcut is written in a private folder and moved into place; the event log SelfX can be written
                                              only by SYSTEM and administrators (Set-SelfXEventLogRights); the folders above the installation and
                                              above PowerShell 7 may not be deleted or replaced by another account.
#>

# Parameters are bound by name only: a thumbprint that is separated by a space instead of a comma must not become the install folder.
[CmdletBinding(PositionalBinding = $false)]
param(
	[string]$InstallFolder = (Join-Path $env:ProgramFiles 'SelfXService'),
	# Trust mode Signature: SHA1 thumbprints (40 hexadecimal characters) of the allowed signers, separated by commas.
	[string[]]$TrustedSigner = @(),
	# Allows the mode Hash on a device whose trust anchor says Signature.
	[switch]$AllowHashMode,
	# Configuration package: replaces only the folder Config of an existing installation (see the description).
	[switch]$ConfigOnly
)

$ErrorActionPreference = 'Stop'
$ServiceName = 'SelfXService'
$ServiceDisplayName = 'SelfX Service'
# The default name of the shortcut before the product name SelfX Service. An update removes a shortcut of this name (Remove-SelfXOwnShortcut).
$LegacyShortcutName = 'SelfX (Self fix)'
$PackageFolder = Split-Path -Parent $MyInvocation.MyCommand.Path
# Package: App (code) and Config (configuration); device: InstallFolder\App and InstallFolder\Config.
$ConfigSource = Join-Path $PackageFolder 'Config'
$BinFolder = Join-Path $PackageFolder 'Bin'
$AppFolder = Join-Path $InstallFolder 'App'
$ConfigFolder = Join-Path $InstallFolder 'Config'
# F34: the data folder is the fixed ProgramData\SelfXService or the fallback that an earlier run published (Get-SelfXDataRoot); the
# preparation below may choose a new fallback when the fixed folder belongs to another account.
# SELFX-DATAROOT-BEGIN (F34: the same text in Install.ps1, Uninstall.ps1, Detection.ps1, Sources\SelfXPaths.ps1, Collect-DeviceLogs.ps1 and
# tools\Intune\Detect-SelfXHealth.ps1; a test compares them)
# The data folder is ProgramData\SelfXService, or the fallback ProgramData\SelfXService.<32 lower-case hexadecimal characters> that
# Install.ps1 uses and publishes in HKLM\SOFTWARE\SelfX\Service (value DataFolder) when the fixed folder belongs to another account and
# cannot be replaced (a standard user created it before the installation and holds it open). The value is read only while the key is
# owned by SYSTEM or Administrators and no other identity may change it, and used only in that exact form; anything else, also a key or
# value that cannot be read, means the fixed name. The root is the folder CommonApplicationData of Windows, never a variable of the caller.
function Get-SelfXDataRoot {
	$SelfXDataBase = [Environment]::GetFolderPath('CommonApplicationData')
	$SelfXDataName = 'SelfXService'
	$SelfXDataHive = $null
	$SelfXDataKey = $null
	try {
		$SelfXDataHive = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry64)
		$SelfXDataKey = $SelfXDataHive.OpenSubKey('SOFTWARE\SelfX\Service', $false)
		if ($null -ne $SelfXDataKey) {
			$SelfXDataAcl = $SelfXDataKey.GetAccessControl([System.Security.AccessControl.AccessControlSections]'Access, Owner')
			$SelfXDataOwner = $SelfXDataAcl.GetOwner([System.Security.Principal.SecurityIdentifier])
			$SelfXDataWriters = @('S-1-5-18', 'S-1-5-32-544')
			$SelfXDataWrite = [int][System.Security.AccessControl.RegistryRights]'SetValue, CreateSubKey, CreateLink, Delete, ChangePermissions, TakeOwnership'
			$SelfXDataWrite = $SelfXDataWrite -bor 0x10000000 -bor 0x40000000
			$SelfXDataSafe = ($null -ne $SelfXDataOwner) -and ($SelfXDataWriters -contains $SelfXDataOwner.Value)
			foreach ($SelfXDataRule in $SelfXDataAcl.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier])) {
				if ($SelfXDataRule.AccessControlType -ne [System.Security.AccessControl.AccessControlType]::Allow) { continue }
				if (-not ([int]$SelfXDataRule.RegistryRights -band $SelfXDataWrite)) { continue }
				if ($SelfXDataWriters -notcontains $SelfXDataRule.IdentityReference.Value) { $SelfXDataSafe = $false }
			}
			if ($SelfXDataSafe -and (@($SelfXDataKey.GetValueNames()) -ccontains 'DataFolder') -and ($SelfXDataKey.GetValueKind('DataFolder') -eq [Microsoft.Win32.RegistryValueKind]::String)) {
				$SelfXDataValue = $SelfXDataKey.GetValue('DataFolder', $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
				if (($SelfXDataValue -is [string]) -and ($SelfXDataValue -cmatch '\ASelfXService\.[0-9a-f]{32}\z')) { $SelfXDataName = $SelfXDataValue }
			}
		}
	}
	catch { $SelfXDataName = 'SelfXService' }
	finally {
		if ($null -ne $SelfXDataKey) { $SelfXDataKey.Dispose() }
		if ($null -ne $SelfXDataHive) { $SelfXDataHive.Dispose() }
	}
	return (Join-Path $SelfXDataBase $SelfXDataName)
}
# SELFX-DATAROOT-END
$DataFolder = Get-SelfXDataRoot
$LogFolder = Join-Path $DataFolder 'Logs'
# The folders until 3.1.2. An update moves the program out of them (Get-SelfXFormerLayout, Restore-SelfXFormerRegistration,
# Remove-SelfXFormerInstallation). No move when -InstallFolder names the former folder itself.
$FormerInstallFolder = Join-Path $env:ProgramFiles 'SelfX'
$FormerDataFolder = Join-Path $env:ProgramData 'SelfX'
$MoveFromFormer = -not [string]::Equals($InstallFolder.TrimEnd('\'), $FormerInstallFolder, [StringComparison]::OrdinalIgnoreCase)
$UninstallKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\SelfX'
$PowerShellExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
# R3: limits of the update with a way back (Invoke-SelfXPayloadExchange, Restore-SelfXInterruptedUpdate).
$UpdateStateMaxBytes = 65536          # largest state file SelfX.Update.json / SelfX.Undo.json that is read
$ServiceDeleteWaitSeconds = 30        # wait for Windows to remove a deleted service
$UpdateMoveAttempts = 10              # tries of one rename (a file held by another program)
$UpdateMoveDelaySeconds = 2           # pause between the tries

function Get-SelfXWindowsInfo {
	# Facts of the running Windows from the registry (not from [Environment]::OSVersion, which an application manifest can falsify).
	# A value that cannot be read stays empty (0 for the build); Test-SelfXWindowsSupport then stops the installation.
	$CurrentVersion = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
	$Info = [ordered]@{ Build = 0; ProductType = ''; InstallationType = ''; EditionId = ''; ServerGuiShell = 0 }
	Try { $Info.Build = [int](Get-ItemProperty -LiteralPath $CurrentVersion -Name CurrentBuildNumber -ErrorAction Stop).CurrentBuildNumber } Catch { $Info.Build = 0 }
	Try { $Info.ProductType = [string](Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\ProductOptions' -Name ProductType -ErrorAction Stop).ProductType } Catch { $Info.ProductType = '' }
	Try { $Info.InstallationType = [string](Get-ItemProperty -LiteralPath $CurrentVersion -Name InstallationType -ErrorAction Stop).InstallationType } Catch { $Info.InstallationType = '' }
	Try { $Info.EditionId = [string](Get-ItemProperty -LiteralPath $CurrentVersion -Name EditionID -ErrorAction Stop).EditionID } Catch { $Info.EditionId = '' }
	$Info.ServerGuiShell = Get-SelfXServerGuiShell -Path (Join-Path $CurrentVersion 'Server\ServerLevels')
	return [pscustomobject]$Info
}

function Get-SelfXServerGuiShell {
	# 1 when the key ServerLevels says that the desktop (Desktop Experience) is installed, otherwise 0. Microsoft Learn ("Detecting Minimal
	# Server Interface and Server Core") names the value ServerGuiShell, but Windows Server 2022 and 2025 write Server-Gui-Shell: both
	# count. Only administrators and Windows can write this key. Server Core has neither value; a value that cannot be read counts as 0.
	param([Parameter(Mandatory = $true)][string]$Path)
	ForEach($Name in @('Server-Gui-Shell', 'ServerGuiShell'))
	{
		Try { If([int](Get-ItemProperty -LiteralPath $Path -Name $Name -ErrorAction Stop).$Name -eq 1) { return 1 } }
		Catch {
			# Fail closed: a value that is missing or cannot be read is no desktop; the next name is tried, then 0 (Server Core).
			$null = $_
		}
	}
	return 0
}

function Test-SelfXWindowsSupport {
	# SelfX Service runs on Windows 11 25H2 (build 26200) or newer and on Windows Server 2022 or 2025 with Desktop Experience
	# (build 20348 or newer). Everything else stops the installation before anything is changed (hard abort):
	#  - Windows Enterprise multi-session (EditionID ServerRdsh; it reports the product type of a server),
	#  - Server Core (no desktop: the window and the status icon cannot run),
	#  - a domain controller (ProductType LanmanNT), an unknown product type, values that cannot be read.
	# Returns Kind ('Client' or 'Server') and Build. The mode of SelfX follows the product type: Client on Windows 11, TerminalServer on
	# Windows Server (SelfXEnvironment.ps1, SelfXService.cs).
	param(
		$Info = $null,
		[int]$MinimumClientBuild = 26200,
		[int]$MinimumServerBuild = 20348
	)
	If($null -eq $Info) { $Info = Get-SelfXWindowsInfo }
	$Need = "SelfX Service needs Windows 11 25H2 (build $MinimumClientBuild) or newer, or Windows Server 2022 or 2025 with Desktop Experience (build $MinimumServerBuild or newer)."
	$Build = [int]$Info.Build
	$ProductType = "$($Info.ProductType)".Trim()
	$InstallationType = "$($Info.InstallationType)".Trim()
	$EditionId = "$($Info.EditionId)".Trim()
	If($Build -le 0) { throw "The Windows build number cannot be read. $Need" }
	If($EditionId -ieq 'ServerRdsh') { throw "Windows Enterprise multi-session is not supported. $Need" }
	If($ProductType -ieq 'WinNT')
	{
		If($Build -lt $MinimumClientBuild) { throw "Windows build $Build is not supported. $Need" }
		return [pscustomobject]@{ Kind = 'Client'; Build = $Build }
	}
	If($ProductType -ieq 'ServerNT')
	{
		If($InstallationType -ieq 'Server Core' -or ($InstallationType -ieq 'Server' -and [int]$Info.ServerGuiShell -ne 1)) { throw "Windows Server Core is not supported: SelfX needs the desktop (Desktop Experience). $Need" }
		If($InstallationType -ine 'Server') { throw "This kind of Windows (installation type '$InstallationType') is not supported. $Need" }
		If($Build -lt $MinimumServerBuild) { throw "Windows Server build $Build is not supported. $Need" }
		return [pscustomobject]@{ Kind = 'Server'; Build = $Build }
	}
	If($ProductType -ieq 'LanmanNT') { throw "A domain controller is not supported. $Need" }
	If(-not $ProductType) { throw "The product type of Windows cannot be read. $Need" }
	throw "The product type '$ProductType' is not supported. $Need"
}

function Test-SelfXPowerShell7 {
	# Checks the PowerShell 7 that the service, the window and the status icon start (fixed machine-wide path, no PATH
	# search). Returns an object with Ready, Version and Reason.
	#  - pwsh.exe missing or older than the minimum (7.6 is based on .NET 10, the LTS release): Ready = $false with a
	#    reason, and the installation goes on. Autopilot installs apps in any order and must never fail because of this;
	#    until PowerShell 7 is there the service starts no script and says so.
	#  - neither the folder nor pwsh.exe may be changeable by normal users (the service runs it as SYSTEM): THROWS, the
	#    installation stops before anything is changed. The service checks this again before every start.
	#    (The Store version lives in a user-specific folder and is not usable for the service.)
	param(
		[string]$Executable = (Join-Path $env:ProgramFiles 'PowerShell\7\pwsh.exe'),
		[version]$MinimumVersion = '7.6.0',
		# Tests only: the first folder above the file that is no longer checked, and the SIDs that count as trusted.
		[string]$StopBefore = '',
		[string[]]$TrustedSids = @('S-1-5-18', 'S-1-5-32-544', 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464')
	)
	If(-not (Test-Path -LiteralPath $Executable -PathType Leaf)) { return [pscustomobject]@{ Ready = $false; Version = $null; Reason = "PowerShell 7 was not found at '$Executable'. Install PowerShell $MinimumVersion or newer (MSI, machine-wide); SelfX works as soon as it is there (docs\Installation.md)." } }
	$Info = [Diagnostics.FileVersionInfo]::GetVersionInfo($Executable)
	$Found = [version]('{0}.{1}.{2}' -f $Info.FileMajorPart, $Info.FileMinorPart, $Info.FileBuildPart)
	If($Found -lt $MinimumVersion) { return [pscustomobject]@{ Ready = $false; Version = $Found; Reason = "PowerShell $Found was found at '$Executable'; version $MinimumVersion or newer is required." } }
	# Same rule as the service before every start (SelfXService.cs, IsPathChainProtected): only SYSTEM, Administrators and
	# TrustedInstaller may change pwsh.exe, its folder or (as far as removing or taking over the folder) the folders above it.
	# Every other identity counts as a normal user (Everyone, Users, Authenticated Users, a domain group, a single account).
	# The rules are read as SIDs, so an unknown or orphaned SID cannot slip through; when the rights cannot be read: refused.
	$Direct = [int][Security.AccessControl.FileSystemRights]'WriteData, AppendData, Delete, DeleteSubdirectoriesAndFiles, ChangePermissions, TakeOwnership'
	# Above: also Delete on the folder itself (rename it away and put another one there) and GENERIC_ALL, the same mask as the service (0x100D0040);
	# numbers, because Windows PowerShell 5.1 refuses GENERIC_ALL as a value of FileSystemRights.
	$Above = 0x100D0040
	$Checks = @(@((Split-Path -Parent $Executable), $Direct), @($Executable, $Direct))
	$Limit = $(If($StopBefore) { [IO.Path]::GetFullPath($StopBefore).TrimEnd('\') } Else { $null })
	$Parent = Split-Path -Parent (Split-Path -Parent $Executable)
	While($Parent)
	{
		If($Limit -and ($Parent.TrimEnd('\') -ieq $Limit)) { break }
		# Nobody can rename or delete the root of a drive: Delete there says nothing.
		$Next = Split-Path -Parent $Parent
		$Checks += ,@($Parent, $(If($Next) { $Above } Else { 0x100C0040 }))
		$Parent = $Next
	}
	ForEach($Check in $Checks)
	{
		$Item = $Check[0]; $Dangerous = $Check[1]
		Try { $Rules = (Get-Acl -LiteralPath $Item -ErrorAction Stop).GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]) }
		Catch { throw "The rights of '$Item' could not be read ($($_.Exception.GetType().Name)). PowerShell 7 is not used." }
		ForEach($Rule in $Rules)
		{
			If($Rule.AccessControlType -ne 'Allow') { continue }
			# A rule that only applies to child items (for example CREATOR OWNER in Program Files) says nothing about this item.
			If($Rule.PropagationFlags -band [Security.AccessControl.PropagationFlags]::InheritOnly) { continue }
			If(([int]$Rule.FileSystemRights -band $Dangerous) -eq 0) { continue }
			If($TrustedSids -contains $Rule.IdentityReference.Value) { continue }
			throw "'$Item' can be changed by normal users ($($Rule.IdentityReference.Value)). PowerShell 7 must be installed machine-wide in a folder that only administrators can change."
		}
	}
	return [pscustomobject]@{ Ready = $true; Version = $Found; Reason = '' }
}

# SELFX-RUNTIME-BEGIN (the same block in Install.ps1 and Uninstall.ps1; Test-DotNetRuntime.ps1 compares them)
# SelfXService.exe and SelfX.exe bring no .NET runtime. They use the .NET 10 runtime (x64) that is installed on the device; this is the
# oldest accepted patch (the same value as SelfXMinimumRuntime of the build, SelfXRuntime.cs and Detection.ps1).
$script:SelfXMinimumRuntime = '10.0.16'

function Get-SelfXDotNetLocation {
	# Where the programs look for .NET (AppHostDotNetSearch = Global): the registered place, otherwise the default place; never DOTNET_ROOT and
	# never PATH. The installers of .NET write the value InstallLocation into the 32-bit view of the registry for every architecture, and the
	# native starter reads it there. Default is ProgramFiles\dotnet; on a device with ARM64 the x64 version is in ProgramFiles\dotnet\x64.
	# Returns Default and Registered ('' without a value). Hive, SubKey, ProgramFiles and Architecture are parameters for the tests only.
	param(
		[ValidateSet('LocalMachine', 'CurrentUser')][string]$Hive = 'LocalMachine',
		[string]$SubKey = 'SOFTWARE\dotnet\Setup\InstalledVersions\x64',
		[string]$ProgramFiles = [Environment]::GetFolderPath('ProgramFiles'),
		[string]$Architecture = ''
	)
	If(-not $Architecture) { $Architecture = "$([Microsoft.Win32.Registry]::GetValue('HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager\Environment', 'PROCESSOR_ARCHITECTURE', ''))" }
	$Default = Join-Path $ProgramFiles 'dotnet'
	If($Architecture -ieq 'ARM64') { $Default = Join-Path $Default 'x64' }
	$Registered = ''
	$Base = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]$Hive, [Microsoft.Win32.RegistryView]::Registry32)
	Try
	{
		$Key = $Base.OpenSubKey($SubKey, $false)
		If($null -ne $Key) { Try { $Registered = "$($Key.GetValue('InstallLocation', ''))" } Finally { $Key.Dispose() } }
	}
	Finally { $Base.Dispose() }
	return [pscustomobject]@{ Default = $Default; Registered = $Registered }
}

function Get-SelfXRuntimeRightProblem {
	# '' when only the trusted identities own the file or folder and may change it, otherwise the reason. By SID. A rule that applies only to
	# child items says nothing about the item itself. Parent: a folder above the .NET folder (only rights that remove, replace or take over
	# what is below it count, and its owner is not compared). Throws when the rights cannot be read (the caller refuses the runtime).
	param([Parameter(Mandatory = $true)]$Item, [Parameter(Mandatory = $true)][string[]]$TrustedSids, [switch]$Parent)
	If(-not $Parent -and ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return "'$($Item.FullName)' is a link" }
	$Sections = [Security.AccessControl.AccessControlSections]'Owner, Access'
	If('System.IO.FileSystemAclExtensions' -as [type]) { $Acl = [IO.FileSystemAclExtensions]::GetAccessControl($Item, $Sections) } Else { $Acl = $Item.GetAccessControl($Sections) }
	# WriteData, AppendData, DeleteSubdirectoriesAndFiles, Delete, ChangePermissions, TakeOwnership, GENERIC_ALL and GENERIC_WRITE.
	$Dangerous = 0x500D0046
	# Parent: DeleteSubdirectoriesAndFiles, Delete (rename the folder away and put another one in its place), ChangePermissions, TakeOwnership
	# and GENERIC_ALL; the same as RuntimeParentChangeRights of the service.
	If($Parent) { $Dangerous = 0x100D0040 }
	Else
	{
		$Owner = $Acl.GetOwner([Security.Principal.SecurityIdentifier])
		If($null -eq $Owner -or $TrustedSids -notcontains $Owner.Value) { return "'$($Item.FullName)' belongs to another account ($(If($null -ne $Owner) { $Owner.Value } Else { 'unknown' }))" }
	}
	ForEach($Rule in $Acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]))
	{
		If($Rule.AccessControlType -ne [Security.AccessControl.AccessControlType]::Allow) { continue }
		If($Rule.PropagationFlags -band [Security.AccessControl.PropagationFlags]::InheritOnly) { continue }
		If(([int]$Rule.FileSystemRights -band $Dangerous) -eq 0) { continue }
		If($TrustedSids -contains $Rule.IdentityReference.Value) { continue }
		return "'$($Item.FullName)' can be changed by normal users ($($Rule.IdentityReference.Value))"
	}
	return ''
}

function Test-SelfXDotNetRuntime {
	# Looks for the runtime Microsoft.NETCore.App 10.0.x (x64) as the programs do, without starting anything. Returns Ready, Version and Reason.
	#  - no 10.0.x from MinimumVersion on (missing, too old, only another major version, only x86, only a preview): Ready = $false. The
	#    highest patch counts as a version (10.0.10 is newer than 10.0.9); a version folder without its list (deps.json) is ignored, as the
	#    native starter does.
	#  - another registered place, a link, or a file or folder that another account owns or may change: THROWS. The service runs this code as
	#    SYSTEM. Also when the rights cannot be read. Checked: the .NET folder, host\fxr, shared and the version folder with all entries, and
	#    the folders above.
	param(
		$Location = $null,
		[version]$MinimumVersion = $script:SelfXMinimumRuntime,
		# Tests only: the first folder above that is no longer checked, and the SIDs that count as trusted.
		[string]$StopBefore = '',
		[string[]]$TrustedSids = @('S-1-5-18', 'S-1-5-32-544', 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464')
	)
	If($null -eq $Location) { $Location = Get-SelfXDotNetLocation }
	$Root = [IO.Path]::GetFullPath($Location.Default).TrimEnd('\')
	If($Location.Registered -and ($Location.Registered.TrimEnd('\') -ine $Root)) { throw "The .NET runtime is registered in '$($Location.Registered)'. SelfX uses only a runtime in the default folder '$Root'." }
	$Need = "SelfX needs the .NET 10 runtime (x64) $MinimumVersion or a newer 10.0 patch. Install dotnet-runtime-10.0.x-win-x64.exe from Microsoft first (docs\Installation.md)."
	$HostFolder = Join-Path $Root 'host\fxr'
	$Framework = Join-Path $Root 'shared\Microsoft.NETCore.App'
	If(-not (Test-Path -LiteralPath $Framework -PathType Container) -or -not (Test-Path -LiteralPath $HostFolder -PathType Container)) { return [pscustomobject]@{ Ready = $false; Version = $null; Reason = "The .NET runtime was not found in '$Root'. $Need" } }
	$Found = $null
	$Names = New-Object System.Collections.Generic.List[string]
	ForEach($Folder in @(Get-ChildItem -LiteralPath $Framework -Directory -Force -ErrorAction Stop))
	{
		$Names.Add($Folder.Name)
		If($Folder.Name -cnotmatch '^10\.0\.(0|[1-9][0-9]{0,4})\z') { continue }
		If(-not (Test-Path -LiteralPath (Join-Path $Folder.FullName 'Microsoft.NETCore.App.deps.json') -PathType Leaf)) { continue }
		If(($null -eq $Found) -or ([version]$Folder.Name -gt $Found)) { $Found = [version]$Folder.Name }
	}
	If(($null -eq $Found) -or ($Found -lt $MinimumVersion)) { return [pscustomobject]@{ Ready = $false; Version = $Found; Reason = "No usable .NET runtime was found in '$Framework' (versions there: $(If($Names.Count) { ($Names | Select-Object -First 10) -join ', ' } Else { 'none' })). $Need" } }
	Try
	{
		$Open = New-Object System.Collections.Stack
		$Items = @((Get-Item -LiteralPath $Root -Force -ErrorAction Stop), (Get-Item -LiteralPath (Join-Path $Root 'host') -Force -ErrorAction Stop), (Get-Item -LiteralPath (Join-Path $Root 'shared') -Force -ErrorAction Stop), (Get-Item -LiteralPath $Framework -Force -ErrorAction Stop))
		$Problem = ''
		ForEach($Item in $Items) { If(-not $Problem) { $Problem = Get-SelfXRuntimeRightProblem -Item $Item -TrustedSids $TrustedSids } }
		$Open.Push((Get-Item -LiteralPath $HostFolder -Force -ErrorAction Stop))
		$Open.Push((Get-Item -LiteralPath (Join-Path $Framework "$Found") -Force -ErrorAction Stop))
		While(-not $Problem -and $Open.Count -gt 0)
		{
			# Checked before its content is listed: a link is never followed.
			$Item = $Open.Pop()
			$Problem = Get-SelfXRuntimeRightProblem -Item $Item -TrustedSids $TrustedSids
			If(-not $Problem -and $Item.PSIsContainer) { ForEach($Child in @(Get-ChildItem -LiteralPath $Item.FullName -Force -ErrorAction Stop)) { $Open.Push($Child) } }
		}
		$Limit = $(If($StopBefore) { [IO.Path]::GetFullPath($StopBefore).TrimEnd('\') } Else { $null })
		For($Above = $Items[0].Parent; -not $Problem -and ($null -ne $Above); $Above = $Above.Parent)
		{
			If($Limit -and ($Above.FullName.TrimEnd('\') -ieq $Limit)) { break }
			$Problem = Get-SelfXRuntimeRightProblem -Item $Above -TrustedSids $TrustedSids -Parent
		}
	}
	Catch { throw "The rights of the .NET runtime in '$Root' could not be read ($($_.Exception.GetType().Name)). It is not used." }
	If($Problem) { throw "The .NET runtime is not used: $Problem. Only SYSTEM, administrators and TrustedInstaller may change it." }
	return [pscustomobject]@{ Ready = $true; Version = $Found; Reason = '' }
}

function Test-SelfXRuntimeProbe {
	# Starts the checked SelfXService.exe once with the fixed switch /runtimeprobe: it loads everything it needs, writes one line with the version
	# and changes nothing. '' when it ends with 0 within TimeoutSeconds and the line names Version, otherwise the reason. The variables that
	# influence a .NET program are removed for this process only; a process that has not ended in time is ended.
	param(
		[Parameter(Mandatory = $true)][string]$Exe,
		[Parameter(Mandatory = $true)][version]$Version,
		[int]$TimeoutSeconds = 60,
		# Tests only: a stand-in program (cmd.exe) needs its own arguments.
		[string]$Arguments = '/runtimeprobe'
	)
	$Start = New-Object System.Diagnostics.ProcessStartInfo
	$Start.FileName = $Exe
	$Start.Arguments = $Arguments
	$Start.UseShellExecute = $false
	$Start.CreateNoWindow = $true
	$Start.RedirectStandardInput = $true
	$Start.RedirectStandardOutput = $true
	$Start.RedirectStandardError = $true
	$Start.WorkingDirectory = [Environment]::SystemDirectory
	ForEach($Name in @($Start.EnvironmentVariables.Keys)) { If("$Name" -match '^(DOTNET|CORECLR|COMPLUS|COREHOST)_') { $Start.EnvironmentVariables.Remove("$Name") } }
	Try { $Process = [System.Diagnostics.Process]::Start($Start) }
	Catch { return "$($_.Exception.GetBaseException().GetType().Name)" }
	Try
	{
		$Output = $Process.StandardOutput.ReadToEndAsync()
		$null = $Process.StandardError.ReadToEndAsync()
		If(-not $Process.WaitForExit($TimeoutSeconds * 1000))
		{
			Try { $Process.Kill() } Catch { return "no answer within $TimeoutSeconds s; it could not be ended ($($_.Exception.GetType().Name))" }
			$null = $Process.WaitForExit(5000)
			return "no answer within $TimeoutSeconds s"
		}
		If($Process.ExitCode -ne 0) { return ('exit code 0x{0:X8}' -f $Process.ExitCode) }
		If(-not $Output.Wait(5000) -or ("$($Output.Result)".Trim() -cne "SELFX-RUNTIME-OK $Version")) { return 'unexpected answer' }
		return ''
	}
	Finally { $Process.Dispose() }
}

function Invoke-SelfXWithoutRuntimeVariables {
	# Runs Action while the variables that influence a .NET program are not set in this process (DOTNET_STARTUP_HOOKS loads foreign code,
	# DOTNET_ROLL_FORWARD chooses another runtime, CORECLR_* loads a profiler), and sets them again afterwards. The helper is started with the call
	# operator, which passes its arguments unchanged; Windows PowerShell 5.1 has no argument list to do that with an environment of its own.
	# Only this process is concerned; nothing on the device changes.
	# [NullString]: PowerShell passes $null as an empty text, which .NET 9 and newer keep as an empty variable instead of removing it.
	param([Parameter(Mandatory = $true)][scriptblock]$Action)
	$SelfXRuntimeVariables = @{}
	ForEach($Entry in @([Environment]::GetEnvironmentVariables().GetEnumerator())) { If("$($Entry.Key)" -match '^(DOTNET|CORECLR|COMPLUS|COREHOST)_') { $SelfXRuntimeVariables["$($Entry.Key)"] = "$($Entry.Value)" } }
	Try
	{
		ForEach($Name in @($SelfXRuntimeVariables.Keys)) { [Environment]::SetEnvironmentVariable($Name, [NullString]::Value) }
		& $Action
	}
	Finally { ForEach($Name in @($SelfXRuntimeVariables.Keys)) { [Environment]::SetEnvironmentVariable($Name, $SelfXRuntimeVariables[$Name]) } }
}
# SELFX-RUNTIME-END

function Get-SelfXRollForwardProblem {
	# '' or the reason: DOTNET_ROLL_FORWARD, DOTNET_ROLL_FORWARD_TO_PRERELEASE or DOTNET_ROLL_FORWARD_ON_NO_CANDIDATE_FX with another value than
	# LatestPatch, as a variable of the machine (Session Manager\Environment) or in the value Environment of the service key. The probe runs without
	# them, the service does not: with one of them it could start on another runtime than the probe, or not start after an update of .NET. Only the
	# registry counts, never the variables of this process. An empty value counts as not set (the same rule as FindRollForwardProblem of the
	# service). Throws when the values cannot be read. Hive, EnvironmentKey and ServiceKey are parameters for the tests only.
	param(
		[ValidateSet('LocalMachine', 'CurrentUser')][string]$Hive = 'LocalMachine',
		[string]$EnvironmentKey = 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment',
		[string]$ServiceKey = 'SYSTEM\CurrentControlSet\Services\SelfXService'
	)
	$Names = @('DOTNET_ROLL_FORWARD', 'DOTNET_ROLL_FORWARD_TO_PRERELEASE', 'DOTNET_ROLL_FORWARD_ON_NO_CANDIDATE_FX')
	$Base = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]$Hive, [Microsoft.Win32.RegistryView]::Registry64)
	Try
	{
		$Key = $Base.OpenSubKey($EnvironmentKey, $false)
		If($null -ne $Key)
		{
			Try
			{
				ForEach($Name in $Names)
				{
					$Value = "$($Key.GetValue($Name, '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames))"
					If($Value -and ($Value -ine 'LatestPatch')) { return "the machine variable $Name is set" }
				}
			}
			Finally { $Key.Dispose() }
		}
		$Key = $Base.OpenSubKey($ServiceKey, $false)
		If($null -ne $Key)
		{
			Try
			{
				ForEach($Line in @($Key.GetValue('Environment', @(), [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)))
				{
					$Parts = "$Line".Split([char[]]'=', 2)
					If(($Parts.Count -eq 2) -and ($Names -contains $Parts[0]) -and $Parts[1] -and ($Parts[1] -ine 'LatestPatch')) { return "the variable $($Parts[0]) of the service is set" }
				}
			}
			Finally { $Key.Dispose() }
		}
	}
	Finally { $Base.Dispose() }
	return ''
}

function Start-SelfXCheckedTranscript {
	# Starts the transcript Logs\Install.log for a run that stops before its own transcript (no .NET runtime): only when ProgramData\SelfXService is
	# protected as the installation leaves it and Logs is a folder and no link (the rule of -ConfigOnly). Returns $true when it runs; otherwise the
	# line goes only to the output. Changes nothing else.
	Try
	{
		If(-not (Test-Path -LiteralPath $LogFolder -PathType Container)) { return $false }
		If(-not (Test-SelfXPrivateData -DataFolder $DataFolder)) { return $false }
		If((Get-Item -LiteralPath $LogFolder -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { return $false }
		Start-Transcript -Path (Join-Path $LogFolder 'Install.log') -Append | Out-Null
		return $true
	}
	Catch { return $false }
}

function Assert-SelfXRuntime {
	# The whole check of the .NET runtime for Exe (the SelfXService.exe that this run starts as its helper). Returns the version. Throws with a plain
	# text; a missing or too old runtime is a transient failure (1618): the dependency can still arrive (Intune, Autopilot). A variable
	# DOTNET_ROLL_FORWARD* of the machine or the service is permanent (1): an administrator has to remove it.
	param([Parameter(Mandatory = $true)][string]$Exe)
	$Runtime = Test-SelfXDotNetRuntime
	If(-not $Runtime.Ready) { Register-SelfXTransientFailure; throw "$($Runtime.Reason) Nothing was changed." }
	$RollForward = Get-SelfXRollForwardProblem
	If($RollForward) { throw "The .NET runtime is not used: $RollForward. SelfX accepts only LatestPatch there; remove the variable or set it to LatestPatch and restart the device. Nothing was changed." }
	$Problem = Test-SelfXRuntimeProbe -Exe $Exe -Version $Runtime.Version
	If($Problem) { throw "SelfXService.exe does not start with the .NET runtime $($Runtime.Version) of this device ($Problem). Repair the .NET runtime. Nothing was changed." }
	return $Runtime.Version
}

function Test-SelfXInstallFolderTarget {
	# P7-N3 (same text in Install.ps1 and Uninstall.ps1): '' when InstallFolder may be the install folder of SelfX; otherwise the reason.
	# Install.ps1 moves everything in that folder aside during an update, deletes it at the end and sets the rights of the folder;
	# Uninstall.ps1 deletes the folder. A wrong value must stop both before any change. The value must be a full path that GetFullPath
	# leaves as it is (no '.' or '..' segment, no '/', no doubled '\', no device path \\?\ or \\.\); it must not be a drive or share root,
	# the Windows folder or a folder below it, Program Files, Program Files (x86) or ProgramData. A folder that exists and holds a file or a link
	# must hold SelfX (App\SelfXService.exe or Config\Tool_Config.xml, or SelfXService.exe or Tool_Config.xml of a version before 3.1.0),
	# have a work folder of an update next to it, or be the folder that Apps & Features names (RegisteredFolder). Only reads.
	param(
		[Parameter(Mandatory = $true)][AllowEmptyString()][string]$InstallFolder,
		[AllowEmptyString()][string]$RegisteredFolder = ''
	)
	If($InstallFolder -match '^\\\\[?.]\\') { return 'it is a device path (\\?\ or \\.\)' }
	If($InstallFolder -notmatch '^([A-Za-z]:\\|\\\\[^\\])') { return 'it is not a full path' }
	Try { $Full = [System.IO.Path]::GetFullPath($InstallFolder).TrimEnd('\') }
	Catch { return "it is not a valid path ($($_.Exception.GetType().Name))" }
	If(-not [string]::Equals($InstallFolder.TrimEnd('\'), $Full, [StringComparison]::OrdinalIgnoreCase)) { return "it is not a plain full path (it stands for $Full)" }
	If([string]::Equals("$([System.IO.Path]::GetPathRoot($Full))".TrimEnd('\'), $Full, [StringComparison]::OrdinalIgnoreCase)) { return 'it is a drive or share root' }
	$Windows = [Environment]::GetFolderPath('Windows').TrimEnd('\')
	If($Windows -and ([string]::Equals($Windows, $Full, [StringComparison]::OrdinalIgnoreCase) -or $Full.StartsWith($Windows + '\', [StringComparison]::OrdinalIgnoreCase))) { return 'it is the Windows folder or a folder below it' }
	ForEach($Name in @('ProgramFiles', 'ProgramFilesX86', 'CommonApplicationData'))
	{
		$Protected = [Environment]::GetFolderPath($Name).TrimEnd('\')
		If($Protected -and [string]::Equals($Protected, $Full, [StringComparison]::OrdinalIgnoreCase)) { return "it is a protected folder ($Protected)" }
	}
	If(Test-Path -LiteralPath $Full -PathType Leaf) { return 'it is a file, not a folder' }
	If(-not (Test-Path -LiteralPath $Full -PathType Container)) { return '' }
	If($RegisteredFolder -and [string]::Equals($RegisteredFolder.TrimEnd('\'), $Full, [StringComparison]::OrdinalIgnoreCase)) { return '' }
	ForEach($Mark in @('App\SelfXService.exe', 'Config\Tool_Config.xml', 'SelfXService.exe', 'Tool_Config.xml'))
	{
		If(Test-Path -LiteralPath (Join-Path $Full $Mark) -PathType Leaf) { return '' }
	}
	ForEach($Suffix in @('.UpdateStage', '.UpdateOld', '.UpdateDone', '.UpdateFailed', '.ConfigStage', '.ConfigOld'))
	{
		If(Test-Path -LiteralPath ($Full + $Suffix)) { return '' }
	}
	# Empty folders do not count: the uninstallation can leave them behind while another program has them open. A link counts and is not followed.
	Try { $Entries = @(Get-ChildItem -LiteralPath $Full -Recurse -Force -ErrorAction Stop | Where-Object { -not $_.PSIsContainer -or ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) } | Select-Object -First 1) }
	Catch { return "its content cannot be read ($($_.Exception.GetType().Name))" }
	If($Entries.Count -eq 0) { return '' }
	return 'the folder exists and holds no installation of SelfX (no App\SelfXService.exe, no Config\Tool_Config.xml, not named in Apps & Features)'
}

function Test-SelfXFormerProgram {
	# Same text in Install.ps1 and Uninstall.ps1 (Test-Uninstall.ps1 compares them). Until 3.1.2 the program was in ProgramFiles\SelfX. $true only
	# when Folder and its App are plain folders (no link) and App holds SelfXService.exe and SelfX.Code.json, so a folder of that name
	# that another program uses never counts. Only reads.
	param([Parameter(Mandatory = $true)][string]$Folder)
	ForEach($Path in @($Folder, (Join-Path $Folder 'App')))
	{
		$Item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
		If(($null -eq $Item) -or -not $Item.PSIsContainer -or ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $false }
	}
	return (Test-Path -LiteralPath (Join-Path $Folder 'App\SelfXService.exe') -PathType Leaf) -and (Test-Path -LiteralPath (Join-Path $Folder 'App\SelfX.Code.json') -PathType Leaf)
}

function Test-SelfXPrivateData {
	# Same text in Install.ps1 and Uninstall.ps1. $true only when DataFolder (ProgramData\SelfXService, until 3.1.2 ProgramData\SelfX) is a plain folder
	# with the rights that the installation gives it: owner SYSTEM or Administrators, not inherited, and no allow rule for anybody else. Another
	# account can then neither change nor replace it (users may create entries in ProgramData, but not delete or rename those of others). A
	# folder with other rights is not ours and is left alone; so is one whose rights cannot be read. TrustedSids is a parameter for the tests only.
	param([Parameter(Mandatory = $true)][string]$DataFolder, [string[]]$TrustedSids = @('S-1-5-18', 'S-1-5-32-544'))
	Try
	{
		$Item = Get-Item -LiteralPath $DataFolder -Force -ErrorAction Stop
		If(-not $Item.PSIsContainer -or ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $false }
		$Acl = Get-Acl -LiteralPath $DataFolder -ErrorAction Stop
		If($TrustedSids -notcontains $Acl.GetOwner([Security.Principal.SecurityIdentifier]).Value) { return $false }
		If(-not $Acl.AreAccessRulesProtected) { return $false }
		ForEach($Rule in @($Acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])))
		{
			If(($Rule.AccessControlType -eq 'Allow') -and ($TrustedSids -notcontains $Rule.IdentityReference.Value)) { return $false }
		}
		return $true
	}
	Catch { return $false }
}

function Remove-SelfXFormerInstallation {
	# Same text in Install.ps1 and Uninstall.ps1. Removes what a version up to 3.1.2 left in its former folders, and nothing else:
	#   DataFolder (only with the rights of SelfX, Test-SelfXPrivateData): the entries of DataNames. The folder itself stays protected.
	#   Next to Folder: the work folders of an interrupted update or configuration update (fixed names).
	#   Folder (only with the program of SelfX, Test-SelfXFormerProgram): Config, System and at last App, each only with its own list. Each one is
	#   first renamed to a work folder in one step and then deleted: while a file in it is open the rename fails and the folder stays complete
	#   with its list, and a rest of a started delete has a name that the next run removes. App proves that the rest is ours, so it goes last.
	#   Folder itself is removed only when it is empty: files of another program stay where they are.
	# DataOnly: only DataFolder (the install folder is the former folder itself). One entry that is in use does not stop the others.
	# Delete is called with one path, does not follow links and throws when the path is still there. A failure is a line, never an error; the
	# caller checks what is left (Test-SelfXFormerLeft in Uninstall.ps1).
	param(
		[Parameter(Mandatory = $true)][string]$Folder,
		[Parameter(Mandatory = $true)][string]$DataFolder,
		[Parameter(Mandatory = $true)][scriptblock]$Delete,
		[string[]]$DataNames = @('Reports', 'Cache', 'Inventory'),
		[string[]]$TrustedSids = @('S-1-5-18', 'S-1-5-32-544'),
		[int]$Attempts = 10,
		[int]$DelaySeconds = 2,
		[switch]$DataOnly
	)
	If(Test-SelfXPrivateData -DataFolder $DataFolder -TrustedSids $TrustedSids)
	{
		ForEach($Name in $DataNames)
		{
			$Path = Join-Path $DataFolder $Name
			If(-not (Test-Path -LiteralPath $Path)) { continue }
			Try { $null = & $Delete $Path; "Former data folder removed: $Path." }
			Catch { "The former data folder could not be removed completely: $($_.Exception.Message)" }
		}
	}
	If($DataOnly) { return }
	ForEach($Suffix in @('.ConfigStage', '.ConfigOld', '.ConfigStage.Failed', '.SystemConfigStage', '.SystemConfigOld', '.SystemConfigStage.Failed', '.UpdateStage', '.UpdateOld', '.UpdateDone', '.UpdateFailed'))
	{
		If(-not (Test-Path -LiteralPath ($Folder + $Suffix))) { continue }
		Try { $null = & $Delete ($Folder + $Suffix); "Former work folder removed: $Folder$Suffix." }
		Catch { "The former work folder could not be removed completely: $($_.Exception.Message)" }
	}
	If(-not (Test-SelfXFormerProgram -Folder $Folder)) { return }
	Try
	{
		ForEach($Part in @(@('Config', 'SelfX.Config.json', '.ConfigOld'), @('System', 'App\SelfX.Code.json', '.SystemConfigOld'), @('App', 'SelfX.Code.json', '.UpdateFailed')))
		{
			$Path = Join-Path $Folder $Part[0]
			$Item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
			If(($null -eq $Item) -or -not $Item.PSIsContainer -or ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
			If(-not (Test-Path -LiteralPath (Join-Path $Path $Part[1]) -PathType Leaf)) { continue }
			For($Attempt = 1; $true; $Attempt++)
			{
				Try { [IO.Directory]::Move($Path, ($Folder + $Part[2])); break }
				Catch { If($Attempt -ge $Attempts) { throw }; Start-Sleep -Seconds $DelaySeconds }
			}
			$null = & $Delete ($Folder + $Part[2])
		}
		If(@(Get-ChildItem -LiteralPath $Folder -Force | Select-Object -First 1).Count -eq 0) { [IO.Directory]::Delete($Folder, $false); "Former install folder removed: $Folder." }
		Else { "Former program of SelfX removed from $Folder; other files in that folder were kept." }
	}
	Catch { "The former program of SelfX could not be removed completely: $($_.Exception.Message)" }
}

function Import-SelfXSecurityModule {
	# P7 (same text in Install.ps1, Uninstall.ps1 and Collect-DeviceLogs.ps1; Test-InstallBinaries.ps1 compares them): Get-Acl, Set-Acl,
	# Get-AuthenticodeSignature and Test-FileCatalog come from Microsoft.PowerShell.Security. Windows PowerShell 5.1 that inherited the
	# module path of PowerShell 7 (started through cmd.exe or Start-Process from PowerShell 7) finds the module of PowerShell 7 first and
	# cannot load it. The module is loaded from the folder of the running PowerShell ($PSHOME: System32\WindowsPowerShell\v1.0 or
	# %ProgramFiles%\PowerShell\7, both writable for administrators only), never through a search of PSModulePath.
	Import-Module -Name (Join-Path $PSHOME 'Modules\Microsoft.PowerShell.Security\Microsoft.PowerShell.Security.psd1') -ErrorAction Stop
}

function Test-SelfXSignerSubject {
	# P7-N2 (same text in the three scripts): '' when the subject of a signer certificate, as Decode(UseNewLines) gives it, has exactly one
	# line CN=<SignerName> and exactly one line O=<SignerName> (compared exactly, with case); otherwise the reason. Windows puts a value with a
	# comma, plus sign, equals sign, quotation mark or line break in quotation marks, but a line break stays inside the value, so such a value
	# can hold lines that look like fields. A subject with a quotation mark is therefore refused as a whole; the subject of PowerShell 7 has none.
	param(
		[Parameter(Mandatory = $true)][AllowEmptyString()][string]$Subject,
		[Parameter(Mandatory = $true)][string]$SignerName
	)
	If($Subject.Contains([string][char]34)) { return 'its signer name cannot be read safely' }
	$Fields = @(($Subject -split "`r?`n") | Where-Object { $_ })
	$Names = @($Fields | Where-Object { $_.StartsWith('CN=', [StringComparison]::Ordinal) })
	$Organizations = @($Fields | Where-Object { $_.StartsWith('O=', [StringComparison]::Ordinal) })
	If($Names.Count -ne 1 -or $Organizations.Count -ne 1 -or $Names[0] -cne "CN=$SignerName" -or $Organizations[0] -cne "O=$SignerName") { return "its signer is not $SignerName" }
	return ''
}

function Test-SelfXPowerShell7Signature {
	# P7 (same text in the three scripts): '' when the file has a valid Authenticode signature, its chain ends in one of the fixed
	# Microsoft roots (Microsoft Root Certificate Authority 2011 and 2010, by thumbprint) and its signer certificate names Microsoft
	# Corporation as name (CN) and as organization (O); otherwise the reason. Windows checks the signature (Get-AuthenticodeSignature); the
	# chain is built again only to read its root (no lookup of revocation lists). Name and organization come from the parsed fields of the
	# subject, one line per field (Test-SelfXSignerSubject), compared exactly, never by a text search in the whole subject. A subject with a
	# value in quotation marks is refused, because such a value can hold separators and line breaks that look like other fields.
	# To maintain: when Microsoft signs PowerShell 7 with another signer, under another root or with a subject that needs quotation marks,
	# this check fails and the run stays in Windows PowerShell 5.1 with a warning line until RootThumbprint, SignerName or this rule are updated.
	param(
		[Parameter(Mandatory = $true)][string]$Path,
		[string[]]$RootThumbprint = @('8F43288AD272F3103B6FB1428485EA3014C0BCFE', '3B1EFD3A66EA28B16697394703A72CA340A05BD5'),
		[string]$SignerName = 'Microsoft Corporation'
	)
	Try { $Signature = Get-AuthenticodeSignature -LiteralPath $Path -ErrorAction Stop }
	Catch { return "its signature could not be read ($($_.Exception.GetType().Name))" }
	If($null -eq $Signature -or "$($Signature.Status)" -ne 'Valid' -or $null -eq $Signature.SignerCertificate) { return "it has no valid signature ($($Signature.Status))" }
	$Chain = New-Object System.Security.Cryptography.X509Certificates.X509Chain
	Try
	{
		$Chain.ChainPolicy.RevocationMode = [System.Security.Cryptography.X509Certificates.X509RevocationMode]::NoCheck
		$null = $Chain.Build($Signature.SignerCertificate)
		$Count = $Chain.ChainElements.Count
		If($Count -lt 2) { return 'its signature does not end in a root certificate' }
		$Root = "$($Chain.ChainElements[$Count - 1].Certificate.Thumbprint)".ToUpperInvariant()
		If($RootThumbprint -notcontains $Root) { return "it is not signed under a Microsoft root of the list (root $Root)" }
	}
	Finally { $Chain.Dispose() }
	$Certificate = $Signature.SignerCertificate
	$SubjectReason = Test-SelfXSignerSubject -Subject $Certificate.SubjectName.Decode([System.Security.Cryptography.X509Certificates.X500DistinguishedNameFlags]::UseNewLines) -SignerName $SignerName
	If($SubjectReason -eq "its signer is not $SignerName")
	{
		$Found = "$($Certificate.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false))" -replace '[\x00-\x1F]', ' '
		return "its signer is '$Found', not $SignerName (root $Root)"
	}
	If($SubjectReason) { return "$SubjectReason (root $Root)" }
	return ''
}

function ConvertTo-SelfXRestartArgument {
	# P7 (same text in the three scripts): the bound parameters as arguments for pwsh.exe -File. Only the names in Allowed are passed, each
	# with its kind (Switch, Text, TextList, Path, Int, Sid). A value must reach the new process unchanged: no quotation mark, no control
	# character, no leading '-' and no trailing '\' (both would change how the command line is read), at most 4096 characters. A Path must be
	# a full path (drive or \\server): the new process starts in System32, where a relative path would name another folder. Returns an
	# object with Arguments (the text after -File <script>) and Reason ('' = all parameters can be passed).
	param(
		[Parameter(Mandatory = $true)][AllowEmptyCollection()][System.Collections.IDictionary]$Bound,
		[Parameter(Mandatory = $true)][hashtable]$Allowed
	)
	$Parts = New-Object System.Collections.Generic.List[string]
	ForEach($Name in @($Bound.Keys | Sort-Object))
	{
		$Kind = "$($Allowed[$Name])"
		$Value = $Bound[$Name]
		If($Kind -eq 'Switch')
		{
			If($Value -isnot [System.Management.Automation.SwitchParameter] -and $Value -isnot [bool]) { return [pscustomobject]@{ Arguments = ''; Reason = "-$Name is not a switch" } }
			If([bool]$Value) { $Parts.Add("-$Name") }
			continue
		}
		If($Kind -eq 'Int')
		{
			If($Value -isnot [int]) { return [pscustomobject]@{ Arguments = ''; Reason = "-$Name is not a whole number" } }
			$Text = ([int]$Value).ToString([Globalization.CultureInfo]::InvariantCulture)
		}
		ElseIf($Kind -eq 'TextList') { $Text = (@($Value) | ForEach-Object { "$_" }) -join ',' }
		ElseIf(($Kind -eq 'Text') -or ($Kind -eq 'Sid') -or ($Kind -eq 'Path')) { $Text = "$Value" }
		Else { return [pscustomobject]@{ Arguments = ''; Reason = "-$Name cannot be passed on" } }
		If($Kind -eq 'Sid' -and $Text -notmatch '^S-1-\d+(-\d+)+\z') { return [pscustomobject]@{ Arguments = ''; Reason = "-$Name is not a SID" } }
		If($Kind -eq 'Path' -and $Text -notmatch '^([A-Za-z]:\\|\\\\[^\\])') { return [pscustomobject]@{ Arguments = ''; Reason = "the value of -$Name is not a full path" } }
		If($Text.Length -lt 1 -or $Text.Length -gt 4096 -or $Text -notmatch '^[^"\x00-\x1F]+\z' -or $Text.StartsWith('-') -or $Text.EndsWith('\')) { return [pscustomobject]@{ Arguments = ''; Reason = "the value of -$Name cannot be passed on unchanged" } }
		$Parts.Add("-$Name")
		$Parts.Add('"' + $Text + '"')
	}
	return [pscustomobject]@{ Arguments = ($Parts -join ' '); Reason = '' }
}

# SELFX-EXITCODES-BEGIN (E2, R6b: the same block in Install.ps1 and Uninstall.ps1 and in tools\SelfXPackage.Common.ps1; a test compares them)
# Exit codes of the package for Intune (Win32 app, return codes): 0 = success; 1618 = transient failure, a new try makes sense (Intune
# default type "Retry": 3 tries, 5 minutes apart); every other failure ends with 1 (Intune type "Failed"). Only the places that call
# Register-SelfXTransientFailure are transient: a folder that cannot be renamed because a file in it is open or the access is refused (not
# a missing folder, not a target that exists), a service that does not stop or does not disappear, files that stay in use at the
# uninstallation, a .NET runtime that is missing or too old (Assert-SelfXRuntime), a delete helper that ended at its time limit (an entry
# held with an oplock, Invoke-SelfXSafeDelete). A refused package, a wrong signature or hash, an unsupported Windows, an unsafe folder or rights, a service that sc.exe
# cannot delete, a way back that fails in the same run and everything not named here is permanent: the default is 1, never 1618. When the
# continuation of an interrupted update stops at a folder or a service in use, the run ends with 1618 and the next try continues it. An
# unhandled exception before the Try block ends through PowerShell with 1 (the same value as SelfXExitFailed).
$script:SelfXExitSuccess = 0
$script:SelfXExitFailed = 1
$script:SelfXExitRetry = 1618
$script:SelfXTransientFailure = $false
function Register-SelfXTransientFailure { $script:SelfXTransientFailure = $true }
function Get-SelfXFailureExitCode { If($script:SelfXTransientFailure) { return $script:SelfXExitRetry } Else { return $script:SelfXExitFailed } }
# SELFX-EXITCODES-END

function Get-SelfXPowerShell7Restart {
	# P7 (same text in the three scripts): decides whether this run continues in PowerShell 7. Only Windows PowerShell 5.1 (edition Desktop)
	# starts PowerShell 7; PowerShell 7 itself never does (its edition is Core), so a second start or a loop cannot happen and no caller can
	# ask for one. A 32-bit Windows PowerShell on 64-bit Windows never starts it (its Program Files is the folder of 32-bit programs).
	# PowerShell 7 is used only at its fixed machine-wide path (no search through PATH, no path from the environment) when
	# Test-SelfXPowerShell7 accepts it (minimum version, rights of the file and the folders above), neither the file nor its folder is a link,
	# Microsoft signed it (Test-SelfXPowerShell7Signature) and it starts and answers (Test-SelfXPowerShell7Start, the last step). Returns
	# Restart, Executable, Arguments (fixed: -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "<this script>" and the checked
	# parameters, never -Command) and Line (one line for the log: which PowerShell runs and why).
	param(
		[Parameter(Mandatory = $true)][string]$ScriptPath,
		[Parameter(Mandatory = $true)][AllowEmptyCollection()][System.Collections.IDictionary]$Bound,
		[Parameter(Mandatory = $true)][hashtable]$Allowed,
		[string]$Edition = "$($PSVersionTable.PSEdition)",
		[string]$Executable = (Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'PowerShell\7\pwsh.exe'),
		# Tests only: the bitness of this process and of Windows.
		[bool]$Is64BitProcess = [Environment]::Is64BitProcess,
		[bool]$Is64BitSystem = [Environment]::Is64BitOperatingSystem
	)
	$Version = "$($PSVersionTable.PSVersion)"
	If($Edition -ne 'Desktop')
	{
		# Only for the log line (nothing is decided with it): a start by Windows PowerShell 5.1 of System32 is the restart of P7.
		$Parent = ''
		Try { $Parent = "$((Get-Process -Id $PID -ErrorAction Stop).Parent.Path)" } Catch { $Parent = '' }
		$Why = $(If($Parent -ieq (Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe')) { ' (started by Windows PowerShell 5.1 after the check of PowerShell 7)' } Else { '' })
		return [pscustomobject]@{ Restart = $false; Executable = ''; Arguments = ''; Line = "This run uses PowerShell $Version$Why." }
	}
	$Stay = 'This run stays in Windows PowerShell 5.1.'
	If($Is64BitSystem -and -not $Is64BitProcess) { return [pscustomobject]@{ Restart = $false; Executable = ''; Arguments = ''; Line = "PowerShell 7 is not used: this is a 32-bit PowerShell. $Stay" } }
	Try { $Check = Test-SelfXPowerShell7 -Executable $Executable }
	Catch { return [pscustomobject]@{ Restart = $false; Executable = ''; Arguments = ''; Line = "PowerShell 7 is not used: $($_.Exception.Message) $Stay" } }
	If(-not $Check.Ready) { return [pscustomobject]@{ Restart = $false; Executable = ''; Arguments = ''; Line = "PowerShell 7 is not used: $($Check.Reason) $Stay" } }
	ForEach($Item in @($Executable, (Split-Path -Parent $Executable)))
	{
		$Found = Get-Item -LiteralPath $Item -Force -ErrorAction SilentlyContinue
		If($null -eq $Found -or ($Found.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return [pscustomobject]@{ Restart = $false; Executable = ''; Arguments = ''; Line = "PowerShell 7 is not used: '$Item' is missing or a link. $Stay" } }
	}
	$Problem = Test-SelfXPowerShell7Signature -Path $Executable
	If($Problem) { return [pscustomobject]@{ Restart = $false; Executable = ''; Arguments = ''; Line = "PowerShell 7 is not used: '$Executable' $Problem. $Stay" } }
	$Script = [IO.Path]::GetFullPath($ScriptPath)
	If($Script -notmatch '^[^"\x00-\x1F]+\z' -or $Script.StartsWith('-')) { return [pscustomobject]@{ Restart = $false; Executable = ''; Arguments = ''; Line = "PowerShell 7 is not used: the path of this script cannot be passed on unchanged. $Stay" } }
	$Passed = ConvertTo-SelfXRestartArgument -Bound $Bound -Allowed $Allowed
	If($Passed.Reason) { return [pscustomobject]@{ Restart = $false; Executable = ''; Arguments = ''; Line = "PowerShell 7 is not used: $($Passed.Reason). $Stay" } }
	$Probe = Test-SelfXPowerShell7Start -Executable $Executable
	If($Probe) { return [pscustomobject]@{ Restart = $false; Executable = ''; Arguments = ''; Line = "PowerShell 7 is not used: it could not be started ($Probe). $Stay" } }
	$Arguments = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + $Script + '"'
	If($Passed.Arguments) { $Arguments += ' ' + $Passed.Arguments }
	return [pscustomobject]@{ Restart = $true; Executable = $Executable; Arguments = $Arguments; Line = "PowerShell $($Check.Version) was found and checked: this run continues in PowerShell 7." }
}

function New-SelfXPowerShell7StartInfo {
	# P7 (same text in the three scripts): how pwsh.exe is started, the same for the probe (Test-SelfXPowerShell7Start) and for the restart
	# (Start-SelfXPowerShell7). No shell, the working folder is System32 (the caller may run from the install folder that Uninstall.ps1
	# deletes). The child inherits the environment of this process; PSModulePath is set to the fixed module folders of PowerShell 7 and of
	# Windows, and PowerShell 7 puts the module folder of the running account in front of them at its start (Documents\PowerShell\Modules;
	# as SYSTEM the one of the system profile, which only administrators can change).
	param([Parameter(Mandatory = $true)][string]$Executable, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Arguments)
	$Start = New-Object System.Diagnostics.ProcessStartInfo
	$Start.FileName = $Executable
	$Start.Arguments = $Arguments
	$Start.UseShellExecute = $false
	$Start.WorkingDirectory = [Environment]::SystemDirectory
	$Start.EnvironmentVariables['PSModulePath'] = @((Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'PowerShell\Modules'), (Join-Path (Split-Path -Parent $Executable) 'Modules'), (Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\Modules')) -join ';'
	return $Start
}

function Test-SelfXPowerShell7Start {
	# P7 (same text in the three scripts): the probe before the restart. '' when the checked pwsh.exe starts and ends with exit code 0
	# within TimeoutSeconds, otherwise the reason (exit code <n>, no answer within <s> s, or the error of the start). pwsh.exe runs only with
	# the fixed text "-NoProfile -NonInteractive -Version" (it prints its version and ignores every other parameter), with the environment
	# and the working folder of the restart, without a window and without input; its output is neither read nor logged. A process that has
	# not ended in time is ended. The probe shows that pwsh.exe starts; an error that comes up only when the script is read still comes
	# back as the exit code of the restart.
	param(
		[Parameter(Mandatory = $true)][string]$Executable,
		[int]$TimeoutSeconds = 30,
		# Tests only: a stand-in program (cmd.exe) needs its own arguments.
		[string]$Arguments = '-NoProfile -NonInteractive -Version'
	)
	$Start = New-SelfXPowerShell7StartInfo -Executable $Executable -Arguments $Arguments
	$Start.CreateNoWindow = $true
	$Start.RedirectStandardInput = $true
	$Start.RedirectStandardOutput = $true
	$Start.RedirectStandardError = $true
	Try { $Process = [System.Diagnostics.Process]::Start($Start) }
	Catch { return "$($_.Exception.GetBaseException().GetType().Name)" }
	Try
	{
		# The output is drained so the process can never wait on a full pipe; it is not read.
		$null = $Process.StandardOutput.ReadToEndAsync()
		$null = $Process.StandardError.ReadToEndAsync()
		If(-not $Process.WaitForExit($TimeoutSeconds * 1000))
		{
			Try { $Process.Kill() } Catch { return "no answer within $TimeoutSeconds s; it could not be ended ($($_.Exception.GetType().Name))" }
			$null = $Process.WaitForExit(5000)
			return "no answer within $TimeoutSeconds s"
		}
		If($Process.ExitCode -ne 0) { return "exit code $($Process.ExitCode)" }
		return ''
	}
	Finally { $Process.Dispose() }
}

function Start-SelfXPowerShell7 {
	# P7 (same text in the three scripts): starts the checked pwsh.exe once with the fixed command line (New-SelfXPowerShell7StartInfo) and
	# waits for it. Returns the exit code of the child unchanged, $null when it could not be started (then nothing ran in PowerShell 7).
	param([Parameter(Mandatory = $true)]$Restart)
	$Start = New-SelfXPowerShell7StartInfo -Executable $Restart.Executable -Arguments $Restart.Arguments
	Try { $Process = [System.Diagnostics.Process]::Start($Start) }
	Catch { return $null }
	Try
	{
		$Process.WaitForExit()
		return $Process.ExitCode
	}
	Finally { $Process.Dispose() }
}

function Get-SelfXFileSha256 {
	# P7: SHA256 of a file as upper-case hexadecimal text, the same value as (Get-FileHash -Algorithm SHA256).Hash, without the module
	# Microsoft.PowerShell.Utility (Windows PowerShell 5.1 with the module path of PowerShell 7 cannot load Get-FileHash). The file is read
	# through one stream that others may read but not change while it is read. A file that cannot be read stops with its path.
	param([Parameter(Mandatory = $true)][string]$LiteralPath)
	Try { $Stream = [System.IO.File]::Open($LiteralPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read) }
	Catch { throw "The file '$LiteralPath' could not be read for its SHA256 ($($_.Exception.GetBaseException().GetType().Name))." }
	Try
	{
		$Sha = [System.Security.Cryptography.SHA256]::Create()
		Try { return ([System.BitConverter]::ToString($Sha.ComputeHash($Stream)) -replace '-', '') }
		Finally { $Sha.Dispose() }
	}
	Finally { $Stream.Dispose() }
}

function Get-SelfXProgramSourceFiles {
	# R7: the source files of one program, relative to the package folder with '/', sorted by ordinal name. A source file
	# Service/<name>.cs is the only source; a source folder Service/<name> means every .cs file directly in it (the service is one partial
	# class in several files). The folder holds nothing else: a sub folder, a link or another file throws, so the files that are compared
	# are exactly the files that the project builds. A missing file or folder and an empty folder throw. Same rule as
	# Get-SelfXProgramSourceFiles in tools\SelfXPackage.Common.ps1.
	param([Parameter(Mandatory = $true)][string]$PackageFolder, [Parameter(Mandatory = $true)][string]$Source)
	$Path = Join-Path $PackageFolder ($Source.Replace('/', '\'))
	If($Source -cmatch '^Service/[A-Za-z0-9_]+\.cs$')
	{
		If(-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "Source $Source is missing in the package." }
		return ,@($Source)
	}
	If($Source -cnotmatch '^Service/[A-Za-z0-9_]+$') { throw "Unsupported source '$Source'." }
	If(-not (Test-Path -LiteralPath $Path -PathType Container)) { throw "Source folder $Source is missing in the package." }
	If((Get-Item -LiteralPath $Path -Force).Attributes -band [System.IO.FileAttributes]::ReparsePoint) { throw "Source folder $Source is a link." }
	$Names = New-Object System.Collections.Generic.List[string]
	ForEach($Item in @(Get-ChildItem -LiteralPath $Path -Force))
	{
		If(($Item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -or $Item.PSIsContainer -or $Item.Name -cnotmatch '^[A-Za-z0-9_.-]+\.cs$')
		{
			throw "Source folder $Source holds '$($Item.Name)', which is no source file."
		}
		$Names.Add("$Source/$($Item.Name)")
	}
	If($Names.Count -eq 0) { throw "Source folder $Source is empty in the package." }
	$Sorted = $Names.ToArray()
	[Array]::Sort($Sorted, [System.StringComparer]::Ordinal)
	return ,$Sorted
}

function Test-SelfXPrebuiltBinaries {
	# Checks the prebuilt programs of the package (F9). Throws with a reason when any check fails; the caller
	# stops the installation then (fail closed, nothing is compiled instead).
	#  - all three files and the manifest SelfX.Binaries.json exist;
	#  - the manifest lists the SHA256 of the sources in this package (the files were built from them): for SelfXService.exe every
	#    .cs file of the folder Service\SelfXService, and no source of that folder that the package does not have (R7);
	#  - the manifest lists the SHA256 of the files (complete, unchanged copy).
	# The files are not signed (decision 2026-11-22: allow them by hash, no certificate).
	# Returns a hashtable <file name in Bin> -> SHA256 that was verified here. A caller that loads one of the files later
	# compares the bytes it really loads with this value (no second look at the staging folder: N4).
	param(
		[Parameter(Mandatory = $true)][string]$BinFolder,
		[Parameter(Mandatory = $true)][string]$PackageFolder
	)
	$Expected = [ordered]@{
		'SelfXService.exe'        = 'Service/SelfXService'
		'SelfX.exe'               = 'Service/SelfXLauncher.cs'
		'SelfXSessionStarter.dll' = 'Service/SelfXSessionStarter.cs'
		'Audio/SelfXAudio.dll'    = 'Service/SelfXAudio.cs'
		'Disturb/SelfXDisturb.dll' = 'Service/SelfXDisturb.cs'
		'Native/SelfXNative.dll'   = 'Service/SelfXNative.cs'
		'Search/SelfXSearch.dll'   = 'Service/SelfXSearch.cs'
	}
	$Verified = @{}
	$ManifestPath = Join-Path $BinFolder 'SelfX.Binaries.json'
	If(-not (Test-Path -LiteralPath $BinFolder -PathType Container)) { throw 'The folder Bin is missing in the package. Run tools\Build-SelfXBinaries.ps1 and build the package again (docs\Installation.md).' }
	If(-not (Test-Path -LiteralPath $ManifestPath -PathType Leaf)) { throw 'Bin\SelfX.Binaries.json is missing.' }
	Try { $Manifest = Get-Content -LiteralPath $ManifestPath -Raw | ConvertFrom-Json }
	Catch { throw "Bin\SelfX.Binaries.json is not valid JSON: $($_.Exception.Message)" }
	If(-not $Manifest -or "$($Manifest.ManifestVersion)" -ne '3' -or -not $Manifest.Sources -or -not $Manifest.Binaries) { throw 'Bin\SelfX.Binaries.json has an unknown format.' }
	ForEach($Name in $Expected.Keys)
	{
		$Source = $Expected[$Name]
		$SourceFiles = Get-SelfXProgramSourceFiles -PackageFolder $PackageFolder -Source $Source
		ForEach($SourceFile in $SourceFiles)
		{
			$SourcePath = Join-Path $PackageFolder ($SourceFile.Replace('/', '\'))
			If((Get-SelfXFileSha256 -LiteralPath $SourcePath) -ne "$($Manifest.Sources.$SourceFile)") { throw "Bin\$Name was not built from the $SourceFile of this package (rebuild with tools\Build-SelfXBinaries.ps1)." }
		}
		# A source of the folder that the program was built from but that the package does not have: the program is not from these sources.
		ForEach($Listed in @($Manifest.Sources.PSObject.Properties.Name | Where-Object { $_.StartsWith($Source + '/', [System.StringComparison]::Ordinal) }))
		{
			If($SourceFiles -cnotcontains $Listed) { throw "Bin\$Name was not built from the sources of this package: $Listed is missing (rebuild with tools\Build-SelfXBinaries.ps1)." }
		}
		$File = Join-Path $BinFolder $Name.Replace('/', '\')
		If(-not (Test-Path -LiteralPath $File -PathType Leaf)) { throw "Bin\$Name is missing." }
		$FileHash = (Get-SelfXFileSha256 -LiteralPath $File)
		If($FileHash -ne "$($Manifest.Binaries.$Name)") { throw "Bin\$Name does not match its SHA256 in the manifest." }
		$Verified[$Name] = $FileHash
	}
	# Nothing else: no other program or library (no third-party DLL, no Windows SDK projection).
	ForEach($Name in @($Manifest.Binaries.PSObject.Properties.Name))
	{
		If(-not $Expected.Contains($Name)) { throw "Bin\SelfX.Binaries.json lists an unexpected file '$Name'." }
	}
	If(Test-Path -LiteralPath (Join-Path $BinFolder 'WinRT')) { throw 'The package has the folder Bin\WinRT (Windows SDK projection); it is not part of SelfX any more. Build the package again.' }
	Return $Verified
}

function Test-SelfXListPlacement {
	# Placement rule: may this name be in this list? Same rule as Test-SelfXListPlacement in tools\SelfXPackage.Common.ps1 and
	# in the service (Test-ServicePipe.ps1 and Test-FileManifest.ps1 check that all copies answer alike). SelfX.Code.json
	# may hold any file that is not a settings file or below Branding; SelfX.Config.json only settings files, files below
	# Branding, own scripts in Scripts_to_run or HealthChecks, own language files and text overrides (Texts/<culture>.xml), so no program, library, Uninstall.ps1,
	# script of the project or image can be moved into the list that the company writes.
	param([string]$Name, [string]$List)
	If($Name -notmatch '^[A-Za-z0-9_][A-Za-z0-9_ .()\-]*(/[A-Za-z0-9_][A-Za-z0-9_ .()\-]*)*$' -or $Name -match '(^|/)\.\.?(/|$)') { return $false }
	$ConfigFiles = @('Health_Config.xml', 'Issues_List.xml', 'Network_Test_Config.xml', 'Ticket_Config.xml', 'Tool_Config.xml')
	$IsConfigFile = ($ConfigFiles -contains $Name) -or ($Name -match '^Branding/.+')
	# Nothing below Texts may be in the code list; the configuration list accepts only Texts/<culture>.xml (below).
	If($List -eq 'Code') { return (-not ($IsConfigFile -or ($Name -match '^Texts/.+'))) }
	If($IsConfigFile) { return $true }
	If($Name -match '^(Scripts_to_run|HealthChecks)/[A-Za-z0-9._-]+\.ps1$') { return $true }
	If($Name -match '^Languages/[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}\.xml$') { return $true }
	If($Name -match '^Texts/[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}\.xml$') { return $true }
	Return $false
}

function Read-SelfXFileList {
	# Reads SelfX.Code.json or SelfX.Config.json and returns its entries (Name, Hash). Throws when the file is not valid JSON, has an
	# unknown format, lists a name that is not allowed or lists a name in the wrong list (Test-SelfXListPlacement).
	# $Where is the place for the messages ('the package' or 'the installation folder').
	param(
		[Parameter(Mandatory = $true)][string]$Path,
		[Parameter(Mandatory = $true)][ValidateSet('SelfX.Code.json', 'SelfX.Config.json')][string]$ListName,
		[Parameter(Mandatory = $true)][string]$Where
	)
	$List = If($ListName -eq 'SelfX.Code.json') { 'Code' } Else { 'Config' }
	Try { $Manifest = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json }
	Catch { throw "$ListName in $Where is not valid JSON: $($_.Exception.Message)" }
	If(-not $Manifest -or "$($Manifest.ManifestVersion)" -ne '1' -or -not $Manifest.Files) { throw "$ListName in $Where has an unknown format." }
	$Entries = New-Object System.Collections.Generic.List[object]
	ForEach($Property in @($Manifest.Files.PSObject.Properties))
	{
		$Relative = "$($Property.Name)"
		If($Relative -notmatch '^[A-Za-z0-9_][A-Za-z0-9_ .()\-]*(/[A-Za-z0-9_][A-Za-z0-9_ .()\-]*)*$' -or $Relative -match '(^|/)\.\.?(/|$)') { throw "$ListName lists an unsupported name '$Relative'." }
		If(-not (Test-SelfXListPlacement -Name $Relative -List $List))
		{
			$Reason = If($List -eq 'Code') { 'it is a configuration file' } Else { 'it is not a configuration file or an own script or language file' }
			throw "$Relative must not be listed in $ListName ($Reason)."
		}
		$Entries.Add([pscustomobject]@{ Name = $Relative; Hash = "$($Property.Value)" })
	}
	Return $Entries.ToArray()
}

function Test-SelfXFileManifest {
	# Checks the package against App\SelfX.Code.json and Config\SelfX.Config.json. Code names are relative to the code folder:
	# Uninstall.ps1 (top of the package), the programs SelfXService.exe and SelfX.exe and the DLLs Audio/<name>, Disturb/<name>, Native/<name> and Search/<name>
	# (from Bin), everything else from App. Configuration names are relative to Config. Every file below App and Config, every DLL
	# of Bin\Audio, Bin\Disturb, Bin\Native and Bin\Search, Uninstall.ps1 and both programs must be listed in exactly one of the two lists and unchanged,
	# and nothing may be in App or Config that is not listed. Returns the number of checked files, or $null when the package has
	# neither list (the caller refuses it: no version). A package in the old layout (folder Sources), a mismatch, a missing list
	# or a file in both lists throws before anything is installed.
	# Config\SelfX.Config.cat (the signed catalog of the folder Config) is in no list: with -SignedPackage (trust mode Signature, the
	# catalog was checked by Test-SelfXPackageSignatures) it is skipped, without the switch it is refused like every unlisted file.
	param([Parameter(Mandatory = $true)][string]$PackageFolder, [switch]$SignedPackage)
	$AppSource = Join-Path $PackageFolder 'App'
	$ConfigSource = Join-Path $PackageFolder 'Config'
	If(Test-Path -LiteralPath (Join-Path $PackageFolder 'Sources')) { throw 'The package has the old layout (folder Sources). Build it again with tools\New-SelfXIntuneWin.ps1 (folders App and Config).' }
	$CodePath = Join-Path $AppSource 'SelfX.Code.json'
	$ConfigPath = Join-Path $ConfigSource 'SelfX.Config.json'
	$HasCode = Test-Path -LiteralPath $CodePath -PathType Leaf
	$HasConfig = Test-Path -LiteralPath $ConfigPath -PathType Leaf
	If(-not $HasCode -and -not $HasConfig) { return $null }
	If(-not $HasCode) { throw 'App\SelfX.Code.json is missing in the package (Config\SelfX.Config.json is present).' }
	If(-not $HasConfig) { throw 'Config\SelfX.Config.json is missing in the package (App\SelfX.Code.json is present).' }
	$ProgramNames = @('SelfXService.exe', 'SelfX.exe')
	$Listed = @{}
	ForEach($List in @(@{ Name = 'SelfX.Code.json'; Path = $CodePath }, @{ Name = 'SelfX.Config.json'; Path = $ConfigPath }))
	{
		$ListName = $List.Name
		ForEach($Entry in @(Read-SelfXFileList -Path $List.Path -ListName $ListName -Where 'the package'))
		{
			$Relative = $Entry.Name
			If($Listed.ContainsKey($Relative.ToLowerInvariant()))
			{
				If($Listed[$Relative.ToLowerInvariant()] -eq $ListName) { throw "$Relative is listed twice in $ListName." }
				throw "$Relative is listed in both SelfX.Code.json and SelfX.Config.json."
			}
			If($ListName -eq 'SelfX.Config.json') { $File = Join-Path $ConfigSource $Relative.Replace('/', '\') }
			ElseIf($Relative -eq 'Uninstall.ps1') { $File = Join-Path $PackageFolder 'Uninstall.ps1' }
			ElseIf(($Relative -like 'Audio/*') -or ($Relative -like 'Disturb/*') -or ($Relative -like 'Native/*') -or ($Relative -like 'Search/*') -or ($ProgramNames -contains $Relative)) { $File = Join-Path (Join-Path $PackageFolder 'Bin') $Relative.Replace('/', '\') }
			Else { $File = Join-Path $AppSource $Relative.Replace('/', '\') }
			If(-not (Test-Path -LiteralPath $File -PathType Leaf)) { throw "$Relative is listed in $ListName but missing in the package." }
			If((Get-SelfXFileSha256 -LiteralPath $File) -ne $Entry.Hash) { throw "$Relative does not match its SHA256 in $ListName." }
			$Listed[$Relative.ToLowerInvariant()] = $ListName
		}
	}
	# Every file of App, Config, of the libraries in Bin\Audio, Bin\Disturb, Bin\Native and Bin\Search must be listed in the list of its folder.
	$Folders = @(
		@{ Path = $AppSource; Prefix = ''; List = 'SelfX.Code.json' },
		@{ Path = $ConfigSource; Prefix = ''; List = 'SelfX.Config.json' },
		@{ Path = (Join-Path (Join-Path $PackageFolder 'Bin') 'Audio'); Prefix = 'Audio/'; List = 'SelfX.Code.json' },
		@{ Path = (Join-Path (Join-Path $PackageFolder 'Bin') 'Disturb'); Prefix = 'Disturb/'; List = 'SelfX.Code.json' },
		@{ Path = (Join-Path (Join-Path $PackageFolder 'Bin') 'Native'); Prefix = 'Native/'; List = 'SelfX.Code.json' },
		@{ Path = (Join-Path (Join-Path $PackageFolder 'Bin') 'Search'); Prefix = 'Search/'; List = 'SelfX.Code.json' }
	)
	ForEach($Folder in $Folders)
	{
		If(-not (Test-Path -LiteralPath $Folder.Path -PathType Container)) { continue }
		$Root = (Get-Item -LiteralPath $Folder.Path -Force).FullName.TrimEnd('\')
		ForEach($Item in @(Get-ChildItem -LiteralPath $Root -Recurse -File -Force))
		{
			$Relative = $Folder.Prefix + $Item.FullName.Substring($Root.Length + 1).Replace('\', '/')
			If(($Folder.Prefix -eq '') -and ($Relative -ceq $Folder.List)) { continue }
			If(($Folder.List -eq 'SelfX.Config.json') -and ($Relative -ieq 'SelfX.Config.cat'))
			{
				If($SignedPackage) { continue }
				throw 'The package is signed (Config\SelfX.Config.cat is present) but -TrustedSigner was not given. Install it with -TrustedSigner <thumbprint of the signer> (docs\Installation.md).'
			}
			If($Listed[$Relative.ToLowerInvariant()] -ne $Folder.List) { throw "$Relative is in the package but not listed in $($Folder.List)." }
		}
	}
	If($Listed['uninstall.ps1'] -ne 'SelfX.Code.json') { throw 'Uninstall.ps1 is not listed in SelfX.Code.json.' }
	ForEach($Program in $ProgramNames) { If($Listed[$Program.ToLowerInvariant()] -ne 'SelfX.Code.json') { throw "$Program is not listed in SelfX.Code.json." } }
	Return $Listed.Count
}

function Open-SelfXFileLimited {
	# Opens a file for reading with a time limit and returns the stream. A user who may read a file can hold it with an oplock and never let
	# it go: a plain open of SYSTEM would then wait without end while this run holds the install lock. The open runs in a runspace of its own;
	# one that does not end in time is left alone (stopping it would wait for the same open) and ends with this process. Throws a
	# TimeoutException then, otherwise the error of the open. While the stream is open, nobody else can open the file for writing or without
	# read sharing (Share Read).
	param([Parameter(Mandatory = $true)][string]$Path, [ValidateRange(1, 600)][int]$Seconds = 15)
	$Shell = [PowerShell]::Create()
	[void]$Shell.AddScript('param($File) $ErrorActionPreference = "Stop"; [IO.File]::Open($File, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)').AddArgument([IO.Path]::GetFullPath($Path))
	$Async = $Shell.BeginInvoke()
	If(-not $Async.AsyncWaitHandle.WaitOne($Seconds * 1000)) { throw (New-Object System.TimeoutException("'$Path' was not opened within $Seconds seconds: another program holds it.")) }
	Try { $Opened = @($Shell.EndInvoke($Async)) }
	Catch
	{
		$Failure = $_.Exception
		While($Failure.InnerException) { $Failure = $Failure.InnerException }
		throw $Failure
	}
	Finally { $Shell.Dispose() }
	If($Opened.Count -ne 1) { throw "'$Path' could not be opened." }
	Return $Opened[0]
}

function Get-SelfXPrivateRoot {
	# The folder from which SYSTEM reads the lists and settings of an installation: its private copy System (users cannot open it, so they
	# cannot hold a file there) when it has one, otherwise the install folder itself (versions before 3.1.2).
	param([Parameter(Mandatory = $true)][string]$InstallFolder)
	$System = Join-Path $InstallFolder 'System'
	If((Test-Path -LiteralPath (Join-Path $System 'Config\Tool_Config.xml') -PathType Leaf) -and (Test-Path -LiteralPath (Join-Path $System 'App\SelfX.Code.json') -PathType Leaf)) { return $System }
	return $InstallFolder
}

function Get-SelfXPackageToolVersion {
	# The version of the package: ToolVersion of App\SelfX.Code.json (the only source; Tool_Config.xml is not read for it). It is written
	# into the registry and the log, so it must be 1 to 30 letters, digits, '.' or '-'. A missing list, a missing or invalid version
	# throws (fail closed).
	param([Parameter(Mandatory = $true)][string]$PackageFolder)
	$ListPath = Join-Path (Join-Path $PackageFolder 'App') 'SelfX.Code.json'
	If(-not (Test-Path -LiteralPath $ListPath -PathType Leaf)) { throw 'App\SelfX.Code.json is missing in the package: the package has no version.' }
	$Reader = New-Object System.IO.StreamReader((Open-SelfXFileLimited -Path $ListPath), [Text.Encoding]::UTF8)
	Try { $List = $Reader.ReadToEnd() | ConvertFrom-Json }
	Catch { throw 'SelfX.Code.json is not valid JSON.' }
	Finally { $Reader.Dispose() }
	$Version = If($List) { "$($List.ToolVersion)".Trim() } Else { '' }
	If($Version -notmatch '^[0-9A-Za-z.\-]{1,30}\z') { throw 'SelfX.Code.json has no valid ToolVersion.' }
	Return $Version
}

function Test-SelfXInstalledFiles {
	# After copying: compares the installed folders with the lists copied into them. App\SelfX.Code.json lists the code folder App
	# (scripts, licence texts, Audio, Disturb, Native and Search libraries, SelfXService.exe, SelfX.exe, Uninstall.ps1; names relative to App), Config\SelfX.Config.json
	# the configuration folder Config (names relative to Config). This closes the gap between the check of the package and the copy:
	# every listed file must exist with the listed SHA256, in exactly one of the two lists; no file in App or Config may be unlisted;
	# no link may be in the way; and the install folder itself may hold nothing but App, Config and System (no mixed state with an older
	# layout; an empty folder that a running process still uses as working folder is allowed). Throws at the first difference.
	# F15/F16/F24: the private copy System (System\App, System\Config; Copy-SelfXSystemCopy) is checked the same way against its own copies
	# of the two lists, which must be byte for byte the lists of App and Config (and so must the catalogs); it must be private
	# (Test-SelfXPrivateTree: owner SYSTEM or Administrators, no right of another identity, no link) and hold nothing but App and Config.
	# Returns the number of checked files of App and Config.
	# With -SignedPackage (trust mode Signature) the signed catalog next to each list (App\SelfX.Code.cat, Config\SelfX.Config.cat)
	# must exist and is not counted as an unlisted file; without the switch a catalog is refused like every unlisted file.
	# PrivateSids is a parameter for the tests only (a test without administrator rights adds its own account).
	param([Parameter(Mandatory = $true)][string]$InstallFolder, [switch]$SignedPackage, [string[]]$PrivateSids = @('S-1-5-18', 'S-1-5-32-544'))
	$Root = [IO.Path]::GetFullPath($InstallFolder).TrimEnd('\')
	$System = Join-Path $Root 'System'
	$Count = 0
	ForEach($Place in @(@{ Root = $Root; Shown = '' }, @{ Root = $System; Shown = 'System\' }))
	{
		If($Place.Shown)
		{
			# The private copy: its rights first, so nothing in it is read while another identity could open it.
			$SystemItem = Get-Item -LiteralPath $System -Force -ErrorAction SilentlyContinue
			If(-not $SystemItem -or -not $SystemItem.PSIsContainer) { throw 'The private copy System is missing in the installation folder.' }
			If($SystemItem.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'The private copy System in the installation folder is a link.' }
			$Problem = Test-SelfXPrivateTree -Path $System -TrustedSids $PrivateSids
			If($Problem) { throw "The private copy System is not private: $Problem." }
			ForEach($Item in @(Get-ChildItem -LiteralPath $System -Force)) { If(($Item.Name -ine 'App') -and ($Item.Name -ine 'Config')) { throw "System\$($Item.Name) is not part of the private copy." } }
		}
		$Shown = $Place.Shown
		$ShownSlash = $Shown.Replace('\', '/')
		$PlaceCount = 0
		$Listed = @{}
		ForEach($List in @(@{ Name = 'SelfX.Code.json'; Folder = 'App'; Catalog = 'SelfX.Code.cat' }, @{ Name = 'SelfX.Config.json'; Folder = 'Config'; Catalog = 'SelfX.Config.cat' }))
		{
			$ListName = $List.Name
			$FolderRoot = Join-Path $Place.Root $List.Folder
			$FolderItem = Get-Item -LiteralPath $FolderRoot -Force -ErrorAction SilentlyContinue
			If(-not $FolderItem -or -not $FolderItem.PSIsContainer) { throw "The folder $Shown$($List.Folder) is missing in the installation folder." }
			If($FolderItem.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "The folder $Shown$($List.Folder) in the installation folder is a link." }
			$ManifestPath = Join-Path $FolderRoot $ListName
			If(-not (Test-Path -LiteralPath $ManifestPath -PathType Leaf)) { throw "$Shown$($List.Folder)\$ListName is missing in the installation folder." }
			If($SignedPackage -and -not (Test-Path -LiteralPath (Join-Path $FolderRoot $List.Catalog) -PathType Leaf)) { throw "$Shown$($List.Folder)\$($List.Catalog) is missing in the installation folder." }
			ForEach($Entry in @(Read-SelfXFileList -Path $ManifestPath -ListName $ListName -Where 'the installation folder'))
			{
				$Relative = $Entry.Name
				If($Listed.ContainsKey($Relative.ToLowerInvariant()))
				{
					If($Listed[$Relative.ToLowerInvariant()] -eq $ListName) { throw "$Relative is listed twice in $ListName." }
					throw "$Relative is listed in both SelfX.Code.json and SelfX.Config.json."
				}
				$File = [IO.Path]::GetFullPath((Join-Path $FolderRoot $Relative.Replace('/', '\')))
				If(-not $File.StartsWith($FolderRoot + '\', [StringComparison]::OrdinalIgnoreCase)) { throw "$Relative points outside the folder $Shown$($List.Folder)." }
				If(-not (Test-Path -LiteralPath $File -PathType Leaf)) { throw "$Relative is missing in the folder $Shown$($List.Folder)." }
				If((Get-SelfXFileSha256 -LiteralPath $File) -ne $Entry.Hash) { throw "$Relative in the folder $Shown$($List.Folder) does not match its SHA256 in $ListName." }
				$Listed[$Relative.ToLowerInvariant()] = $ListName
				$PlaceCount++
			}
			ForEach($Item in @(Get-ChildItem -LiteralPath $FolderRoot -Recurse -Force))
			{
				$Relative = $Item.FullName.Substring($FolderRoot.Length + 1).Replace('\', '/')
				If($Item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "$ShownSlash$($List.Folder)/$Relative is a link." }
				If($Item.PSIsContainer -or ($Relative -ceq $ListName)) { continue }
				If($SignedPackage -and ($Relative -ieq $List.Catalog)) { continue }
				If($Listed[$Relative.ToLowerInvariant()] -ne $ListName) { throw "$ShownSlash$($List.Folder)/$Relative is not listed in $ListName." }
			}
		}
		If(-not $Shown) { $Count = $PlaceCount }
	}
	# Both copies are bound to the same lists: the lists (and in the mode Signature the catalogs) of System are byte for byte those of App and Config.
	$Bound = @('App\SelfX.Code.json', 'Config\SelfX.Config.json')
	If($SignedPackage) { $Bound += @('App\SelfX.Code.cat', 'Config\SelfX.Config.cat') }
	ForEach($Name in $Bound)
	{
		If((Get-SelfXFileSha256 -LiteralPath (Join-Path $System $Name)) -ne (Get-SelfXFileSha256 -LiteralPath (Join-Path $Root $Name))) { throw "System\$($Name) differs from $($Name): the private copy is not the installed version." }
	}
	# The install folder itself: only App, Config and System. Anything else is left over from an older layout (mixed state).
	ForEach($Item in @(Get-ChildItem -LiteralPath $Root -Force))
	{
		If(($Item.Name -ieq 'App') -or ($Item.Name -ieq 'Config') -or ($Item.Name -ieq 'System')) { continue }
		If($Item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "$($Item.Name) in the installation folder is a link." }
		If(-not $Item.PSIsContainer) { throw "$($Item.Name) in the installation folder is left over from an older installation." }
		$Left = @(Get-ChildItem -LiteralPath $Item.FullName -Recurse -Force | Where-Object { (-not $_.PSIsContainer) -or ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) })
		If($Left.Count -gt 0) { throw "The folder $($Item.Name) in the installation folder is left over from an older installation and is not empty." }
	}
	Return $Count
}

function Resolve-SelfXInstalledImage {
	# Path of an image named in Tool_Config.xml (Brand_Icon): Branding\... in Config, another relative value in App (default images),
	# a rooted value as it is; $null for a relative value that leaves its folder. Same rule as Get-SelfXImagePath in SelfXPaths.ps1.
	param([string]$Value, [Parameter(Mandatory = $true)][string]$AppFolder, [Parameter(Mandatory = $true)][string]$ConfigFolder)
	$Text = "$Value".Trim()
	If($Text -eq '') { return $null }
	If([IO.Path]::IsPathRooted($Text)) { return $Text }
	$Relative = $Text.Replace('\', '/')
	If($Relative -notmatch '^[A-Za-z0-9_][A-Za-z0-9_ .()\-]*(/[A-Za-z0-9_][A-Za-z0-9_ .()\-]*)*\z' -or $Relative -match '(^|/)\.\.?(/|$)') { return $null }
	$Base = $(If($Relative -match '^Branding/.+') { $ConfigFolder } Else { $AppFolder })
	$Base = [IO.Path]::GetFullPath($Base).TrimEnd('\')
	$Full = [IO.Path]::GetFullPath((Join-Path $Base $Relative.Replace('/', '\')))
	If(-not $Full.StartsWith($Base + '\', [StringComparison]::OrdinalIgnoreCase)) { return $null }
	Return $Full
}

function Remove-SelfXOwnShortcut {
	# Removes the shortcut "<Name>.lnk" of a folder when, and only when, it is a plain shortcut file that points to a launcher program
	# of SelfX (the install folder). Returns 'Removed', 'Absent' or 'Kept: <reason>'; never throws. SYSTEM runs this in folders that only
	# administrators and SYSTEM can write (public desktop, machine Start Menu). The shortcut is read with WScript.Shell, which does not
	# follow it; a link in the place of the file or of the folder is neither followed nor removed, and so is a file that is no shortcut of SelfX.
	# Same text in Uninstall.ps1 (Test-ProductName.ps1 checks that both copies agree).
	param([Parameter(Mandatory = $true)][string]$Folder, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Name, [Parameter(Mandatory = $true)][string[]]$LauncherPath)
	$Clean = "$Name".Trim()
	If($Clean -eq '' -or $Clean.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0 -or $Clean -cne [IO.Path]::GetFileName($Clean) -or $Clean.EndsWith('.')) { return 'Kept: the name is not a plain file name' }
	$FolderItem = Get-Item -LiteralPath $Folder -Force -ErrorAction SilentlyContinue
	If($null -eq $FolderItem) { return 'Absent' }
	If(-not $FolderItem.PSIsContainer -or ($FolderItem.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return 'Kept: the folder is a link' }
	$Item = Get-Item -LiteralPath (Join-Path $FolderItem.FullName "$Clean.lnk") -Force -ErrorAction SilentlyContinue
	If($null -eq $Item) { return 'Absent' }
	If($Item.PSIsContainer -or ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return 'Kept: it is a folder or a link' }
	# Every user may read these folders and so hold the file with an oplock: reading and deleting it run in a runspace with a time limit. One that
	# does not end in time is left alone and ends with this process.
	$Runner = [PowerShell]::Create()
	[void]$Runner.AddScript({
		param([string]$File, [string[]]$Launchers)
		$ErrorActionPreference = 'Stop'
		$Shell = $null
		Try
		{
			$Shell = New-Object -ComObject WScript.Shell
			$Target = "$($Shell.CreateShortcut($File).TargetPath)"
			If($Target -eq '') { return 'Kept: it has no target' }
			$TargetFull = [IO.Path]::GetFullPath($Target)
			$Own = $false
			ForEach($Launcher in $Launchers) { If($TargetFull -eq [IO.Path]::GetFullPath($Launcher)) { $Own = $true } }
			If(-not $Own) { return 'Kept: it does not point to SelfX.exe of the install folder' }
			[IO.File]::Delete($File)
			return 'Removed'
		}
		Catch { return "Kept: it could not be checked or removed ($($_.Exception.GetType().Name))" }
		Finally { If($null -ne $Shell) { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($Shell) } }
	}.ToString()).AddArgument($Item.FullName).AddArgument($LauncherPath)
	Try { $Async = $Runner.BeginInvoke() } Catch { return "Kept: it could not be checked ($($_.Exception.GetType().Name))" }
	If(-not $Async.AsyncWaitHandle.WaitOne(15000)) { return 'Kept: another program holds it' }
	Try { return "$(@($Runner.EndInvoke($Async)) | Select-Object -Last 1)" }
	Catch { return "Kept: it could not be checked or removed ($($_.Exception.GetType().Name))" }
	Finally { $Runner.Dispose() }
}
function Remove-SelfXLegacyShortcut {
	# The shortcut of the old default name in the given folders (the places where Install.ps1 creates shortcuts). Nothing happens when the
	# company itself uses the old name as Shortcut_Name (that shortcut was just written again). Returns one line per folder that had an
	# entry of that name (removed or kept, with the reason).
	param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$ShortcutName, [Parameter(Mandatory = $true)][string]$LegacyName, [Parameter(Mandatory = $true)][string[]]$Folder, [Parameter(Mandatory = $true)][string[]]$LauncherPath)
	If($ShortcutName -eq $LegacyName) { return }
	ForEach($Item in $Folder)
	{
		$State = Remove-SelfXOwnShortcut -Folder $Item -Name $LegacyName -LauncherPath $LauncherPath
		If($State -ne 'Absent') { "Shortcut of the old default name in '$Item': $State." }
	}
}
function Select-SelfXProcess {
	# Pure: the processes of a Win32_Process list (Name, ProcessId, CommandLine, ExecutablePath) that belong to SelfX: PowerShell or
	# SelfX.exe whose command line or program file is below the install folder (followed by '\', so "SelfX2" does not match). OwnId is
	# never returned (the installer itself), nor an ID of ExcludeIds (P7-R: the waiting Windows PowerShell 5.1 that started this run in
	# PowerShell 7, Get-SelfXRestartParentId). A process without readable command line and path is not selected.
	param([Parameter(Mandatory = $true)][string]$InstallFolder, [int]$OwnId = -1, [int[]]$ExcludeIds = @(), [object[]]$Processes = @())
	$Folder = '(?i)(^|[\s"''])' + [regex]::Escape([IO.Path]::GetFullPath($InstallFolder).TrimEnd('\')) + '\\'
	ForEach($Process in @($Processes))
	{
		If($null -eq $Process -or $Process.ProcessId -eq $OwnId -or @($ExcludeIds) -contains [int]$Process.ProcessId) { continue }
		If(@('powershell.exe', 'pwsh.exe', 'SelfX.exe') -notcontains "$($Process.Name)") { continue }
		If(("$($Process.CommandLine)" -match $Folder) -or ("$($Process.ExecutablePath)" -match $Folder)) { $Process }
	}
}

function Get-SelfXRestartParentId {
	# Pure (P7-R): the process ID of the waiting Windows PowerShell 5.1 that started this run in PowerShell 7 (Start-SelfXPowerShell7), or -1.
	# Only a parent that is powershell.exe of System32 and whose command line names this script counts; any other parent is never excluded
	# (an ID can be used again by another process after its owner ended). Processes is a Win32_Process list (ProcessId, CommandLine,
	# ExecutablePath).
	param([int]$ParentId = -1, [string]$ScriptPath = '', [object[]]$Processes = @())
	If($ParentId -le 0 -or -not $ScriptPath) { return -1 }
	$Expected = Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
	ForEach($Process in @($Processes))
	{
		If($null -eq $Process -or $Process.ProcessId -ne $ParentId) { continue }
		If("$($Process.ExecutablePath)" -ine $Expected) { continue }
		If("$($Process.CommandLine)".IndexOf($ScriptPath, [StringComparison]::OrdinalIgnoreCase) -lt 0) { continue }
		return $ParentId
	}
	return -1
}

function Get-SelfXParentFolderProblem {
	# '' when only SYSTEM, administrators and TrustedInstaller can remove, replace or take over the folders above the install folder, otherwise
	# the reason. The same rule as the service before every start (AreParentsProtected): it would refuse every action in such a place. Folders
	# that do not exist yet are skipped (they get the rights of their parent). Reads only. TrustedSids and StopBefore are for the tests only.
	param(
		[Parameter(Mandatory = $true)][string]$InstallFolder,
		[string]$StopBefore = '',
		[string[]]$TrustedSids = @('S-1-5-18', 'S-1-5-32-544', 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464')
	)
	$Limit = $(If($StopBefore) { [IO.Path]::GetFullPath($StopBefore).TrimEnd('\') } Else { '' })
	For($Above = (New-Object System.IO.DirectoryInfo($InstallFolder.TrimEnd('\'))).Parent; $null -ne $Above; $Above = $Above.Parent)
	{
		If($Limit -and ($Above.FullName.TrimEnd('\') -ieq $Limit)) { break }
		If(-not $Above.Exists) { continue }
		# DeleteSubdirectoriesAndFiles, Delete, ChangePermissions, TakeOwnership and GENERIC_ALL. Nobody can rename the root of a drive: no Delete there.
		$Dangerous = $(If($null -eq $Above.Parent) { 0x100C0040 } Else { 0x100D0040 })
		Try { $Rules = (Get-Acl -LiteralPath $Above.FullName -ErrorAction Stop).GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]) }
		Catch { return "the rights of '$($Above.FullName)' could not be read ($($_.Exception.GetType().Name))" }
		ForEach($Rule in $Rules)
		{
			If(($Rule.AccessControlType -ne 'Allow') -or ($Rule.PropagationFlags -band [Security.AccessControl.PropagationFlags]::InheritOnly)) { continue }
			If((([int]$Rule.FileSystemRights -band $Dangerous) -ne 0) -and ($TrustedSids -notcontains $Rule.IdentityReference.Value)) { return "'$($Above.FullName)' can be changed by normal users ($($Rule.IdentityReference.Value))" }
		}
	}
	return ''
}

function Get-SelfXUpdateWorkFolder {
	# R3: the work folders of an update. They lie next to the install folder (same volume, so a move is a rename; not in it: the service
	# refuses to start a script while its private copy System holds more than App and Config, and Install.ps1 refuses an install folder with
	# more than App, Config and System; never below %TEMP% or %ProgramData%). Fixed names:
	#   Stage  : the new App, Config and System (the private copy), copied and checked here while the old installation still runs
	#   Old    : the former content of the install folder while it is exchanged, with the state to go back to (SelfX.Update.json; renamed
	#            to SelfX.Undo.json as soon as every new entry was taken out of the install folder on the way back)
	#   Done   : the mark of a complete update: an empty protected folder; while it exists the new version counts
	#   Failed : the refused new content while the old one is put back
	param([Parameter(Mandatory = $true)][string]$InstallFolder)
	$Root = [IO.Path]::GetFullPath($InstallFolder).TrimEnd('\')
	Return [pscustomobject]@{ Root = $Root; Stage = $Root + '.UpdateStage'; Old = $Root + '.UpdateOld'; Done = $Root + '.UpdateDone'; Failed = $Root + '.UpdateFailed' }
}

function New-SelfXProtectedFolder {
	# R3: creates a work folder with its rights from the first moment: SYSTEM (S-1-5-18) and Administrators (S-1-5-32-544) full control, not
	# inherited, no other identity (Get-SelfXPrivateSecurity). Users have no right there: a user who could read the staged or the former files
	# could hold one of them and so stop the exchange or the way back. A name that is already taken (folder, file, junction or link) is never
	# used: the call throws, the caller removes it first with the delete helper. Afterwards the folder is checked (Test-SelfXWorkFolderSafe).
	# FullControlSids is a parameter for the tests only (a test without administrator rights adds its own account).
	param([Parameter(Mandatory = $true)][string]$Path, [string[]]$FullControlSids = @('S-1-5-18', 'S-1-5-32-544'))
	If(Test-Path -LiteralPath $Path) { throw "The work folder '$Path' already exists." }
	$Security = Get-SelfXPrivateSecurity -Folder -FullControlSids $FullControlSids
	# Windows PowerShell 5.1 (.NET Framework): Directory.CreateDirectory(path, security); PowerShell 7 (.NET): FileSystemAclExtensions.Create.
	# Both create the folder with this security descriptor in one call (no moment with inherited rights).
	If('System.IO.FileSystemAclExtensions' -as [type]) { [System.IO.FileSystemAclExtensions]::Create((New-Object System.IO.DirectoryInfo($Path)), $Security) }
	Else { [void][IO.Directory]::CreateDirectory($Path, $Security) }
	$Problem = Test-SelfXWorkFolderSafe -Path $Path -OwnerSids $FullControlSids -WriterSids @($FullControlSids + 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464')
	If($Problem) { throw "The work folder '$Path' is not safe after it was created: $Problem." }
}

function Test-SelfXWorkFolderSafe {
	# R3: may a work folder be used? Returns '' when it is a plain folder (no junction or link at its place or anywhere below it), its owner
	# is SYSTEM or Administrators, its rights are not inherited and only SYSTEM, Administrators and TrustedInstaller may write to it;
	# otherwise the reason. A folder that is not safe is never used and never followed: the caller removes it with the delete helper.
	# The walk below the folder is done by hand and never enters a junction or a link: the entry is reported, nothing behind it is read.
	param(
		[Parameter(Mandatory = $true)][string]$Path,
		[string[]]$OwnerSids = @('S-1-5-18', 'S-1-5-32-544'),
		[string[]]$WriterSids = @('S-1-5-18', 'S-1-5-32-544', 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464')
	)
	$Item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
	If($null -eq $Item) { return 'it does not exist' }
	If($Item.Attributes -band [IO.FileAttributes]::ReparsePoint) { return 'it is a junction or a link' }
	If(-not $Item.PSIsContainer) { return 'it is a file' }
	$Acl = Get-Acl -LiteralPath $Item.FullName
	$Owner = $Acl.GetOwner([System.Security.Principal.SecurityIdentifier]).Value
	If($OwnerSids -notcontains $Owner) { return "its owner is $Owner" }
	If(-not $Acl.AreAccessRulesProtected) { return 'its rights are inherited' }
	$Write = [System.Security.AccessControl.FileSystemRights]'WriteData, AppendData, WriteExtendedAttributes, WriteAttributes, Delete, DeleteSubdirectoriesAndFiles, ChangePermissions, TakeOwnership'
	ForEach($Rule in @($Acl.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier])))
	{
		If($Rule.AccessControlType -ne 'Allow') { continue }
		If(($Rule.FileSystemRights -band $Write) -and ($WriterSids -notcontains $Rule.IdentityReference.Value)) { return "$($Rule.IdentityReference.Value) may write to it" }
	}
	$Pending = New-Object System.Collections.Generic.Stack[string]
	$Pending.Push($Item.FullName)
	While($Pending.Count -gt 0)
	{
		$Folder = $Pending.Pop()
		ForEach($Child in @(Get-ChildItem -LiteralPath $Folder -Force -ErrorAction Stop))
		{
			If($Child.Attributes -band [IO.FileAttributes]::ReparsePoint) { return "$($Child.FullName.Substring($Item.FullName.Length + 1)) in it is a junction or a link" }
			If($Child.PSIsContainer) { $Pending.Push($Child.FullName) }
		}
	}
	return ''
}

function Remove-SelfXWorkFolder {
	# R3: removes a work folder (or a file, junction or link at its place) with the delete helper (no link is followed). Throws when it
	# is still there afterwards.
	param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)][string]$SafeDeleteExe)
	If(-not (Test-Path -LiteralPath $Path)) { return }
	Invoke-SelfXSafeDelete -Exe $SafeDeleteExe -Arguments @("/removetree:$Path")
	If(Test-Path -LiteralPath $Path) { throw "The work folder '$Path' could not be removed." }
}

# SELFX-LOCK-BEGIN (the same block in Install.ps1 and Uninstall.ps1; Test-Uninstall.ps1 compares them)
function Get-SelfXPrivateSecurity {
	# F15/F16/F24: the rights of the private copy InstallFolder\System (System\App and System\Config, what the service reads and starts as
	# SYSTEM): SYSTEM (S-1-5-18) and Administrators (S-1-5-32-544) full control, not inherited, no other identity (by SID). Users cannot
	# open anything there, so they cannot lock a file that SYSTEM reads. Folder: the rules also apply to new child items; file: no
	# inheritance flags. FullControlSids is a parameter for the tests only (a test without administrator rights adds its own account).
	param([switch]$Folder, [string[]]$FullControlSids = @('S-1-5-18', 'S-1-5-32-544'))
	$Security = $(If($Folder) { New-Object System.Security.AccessControl.DirectorySecurity } Else { New-Object System.Security.AccessControl.FileSecurity })
	$Security.SetAccessRuleProtection($true, $false)
	$Inherit = $(If($Folder) { [System.Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit' } Else { [System.Security.AccessControl.InheritanceFlags]::None })
	ForEach($Sid in $FullControlSids)
	{
		$Identity = New-Object System.Security.Principal.SecurityIdentifier($Sid)
		$Security.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule($Identity, [System.Security.AccessControl.FileSystemRights]::FullControl, $Inherit, [System.Security.AccessControl.PropagationFlags]::None, 'Allow')))
	}
	Return ,$Security
}

function Enter-SelfXInstallLock {
	# One run of Install.ps1 or Uninstall.ps1 at a time, and no restart of the service for a new .NET runtime (SelfXService.exe
	# /restartservice) during either. Intune, a second assignment or an administrator by hand could start a second run while the first
	# one exchanges or removes the same folders, the service and the trust anchor. The lock is the file InstallFolder.InstallLock next to the install
	# folder (fixed name, like the work folders of an update). It is created with CreateNew (an existing name, also a link, is never opened
	# or followed), no sharing (nobody else can open it while it is held), DeleteOnClose (it goes when the run ends, also when the process
	# is ended) and the rights of the private copy (SYSTEM and Administrators only) in the same call. Returns the open stream, which the
	# caller keeps until the end of the run, or $null when another run holds the lock. A file left at the name (the device lost power during
	# a run) is deleted and the lock is taken again: DeleteFile removes a link itself, never its target, and fails with a sharing violation
	# while another run holds the file. A folder or a junction at the name throws (exit code 1): it is not ours and is never followed.
	# FullControlSids is a parameter for the tests only.
	param([Parameter(Mandatory = $true)][string]$InstallFolder, [string[]]$FullControlSids = @('S-1-5-18', 'S-1-5-32-544'))
	$Path = [IO.Path]::GetFullPath($InstallFolder).TrimEnd('\') + '.InstallLock'
	$Security = Get-SelfXPrivateSecurity -FullControlSids $FullControlSids
	$Rights = [System.Security.AccessControl.FileSystemRights]::FullControl
	For($Attempt = 0; $Attempt -lt 2; $Attempt++)
	{
		Try
		{
			# Windows PowerShell 5.1 (.NET Framework): the FileStream constructor with a FileSecurity; PowerShell 7 (.NET):
			# FileSystemAclExtensions.Create. Both create the file with this security descriptor in one call.
			If('System.IO.FileSystemAclExtensions' -as [type]) { return [System.IO.FileSystemAclExtensions]::Create((New-Object System.IO.FileInfo($Path)), [IO.FileMode]::CreateNew, $Rights, [IO.FileShare]::None, 4096, [IO.FileOptions]::DeleteOnClose, $Security) }
			return New-Object System.IO.FileStream($Path, [IO.FileMode]::CreateNew, $Rights, [IO.FileShare]::None, 4096, [IO.FileOptions]::DeleteOnClose, $Security)
		}
		Catch
		{
			$CreateError = $_
			$Item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
			If($null -eq $Item) { throw "The lock '$Path' could not be created: $($CreateError.Exception.Message)" }
			If($Item.PSIsContainer) { throw "The lock '$Path' cannot be created: a folder or a junction has that name. Remove it as an administrator; it is not followed." }
		}
		Try { [IO.File]::Delete($Path) }
		Catch
		{
			$Inner = $_.Exception
			While($Inner.InnerException -and -not ($Inner -is [IO.IOException])) { $Inner = $Inner.InnerException }
			# A sharing violation: another run holds the lock.
			If($Inner -is [IO.IOException]) { return $null }
			throw "The lock '$Path' is left from an earlier run and cannot be deleted: $($Inner.Message)"
		}
	}
	throw "The lock '$Path' could not be created."
}
# SELFX-LOCK-END

function Get-SelfXPrivateProblem {
	# F15/F16/F24: is this security descriptor one of the private copy? Returns '' when the owner is one of TrustedSids, the rules are not
	# inherited and every allow rule names one of TrustedSids (whatever the right, also a rule only for child items); otherwise the reason.
	param([Parameter(Mandatory = $true)]$Security, [Parameter(Mandatory = $true)][string[]]$TrustedSids)
	$Owner = $Security.GetOwner([System.Security.Principal.SecurityIdentifier])
	If(($null -eq $Owner) -or ($TrustedSids -notcontains $Owner.Value)) { return "its owner is $(If($Owner) { $Owner.Value } Else { 'missing' })" }
	If(-not $Security.AreAccessRulesProtected) { return 'its rights are inherited' }
	ForEach($Rule in @($Security.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier])))
	{
		If($Rule.AccessControlType -ne 'Allow') { continue }
		If($TrustedSids -notcontains $Rule.IdentityReference.Value) { return "$($Rule.IdentityReference.Value) may open it" }
	}
	return ''
}

function New-SelfXPrivateFolder {
	# F15/F16/F24: creates one folder of the private copy with its rights in the same call (Get-SelfXPrivateSecurity; no moment with
	# inherited rights or a right of users). A name that is already taken is never used: the call throws. The caller checks the whole copy
	# afterwards (Test-SelfXPrivateTree).
	param([Parameter(Mandatory = $true)][string]$Path, [string[]]$FullControlSids = @('S-1-5-18', 'S-1-5-32-544'))
	If(Test-Path -LiteralPath $Path) { throw "The folder '$Path' of the private copy already exists." }
	$Security = Get-SelfXPrivateSecurity -Folder -FullControlSids $FullControlSids
	# Windows PowerShell 5.1 (.NET Framework): Directory.CreateDirectory(path, security); PowerShell 7 (.NET): FileSystemAclExtensions.Create.
	If('System.IO.FileSystemAclExtensions' -as [type]) { [System.IO.FileSystemAclExtensions]::Create((New-Object System.IO.DirectoryInfo($Path)), $Security) }
	Else { [void][IO.Directory]::CreateDirectory($Path, $Security) }
}

function Copy-SelfXPrivateFile {
	# F15/F16/F24: writes one file of the private copy on one handle: the file is created new (an existing file or link at the place
	# throws) with its rights in the same call, its owner and rules are read back from that handle before the first byte is written
	# (Get-SelfXPrivateProblem), then the content of Source is written through it. Returns the SHA256 of the bytes written (upper-case
	# hexadecimal text, as Get-SelfXFileSha256). Source is read through one stream that others may read but not change.
	param(
		[Parameter(Mandatory = $true)][string]$Source,
		[Parameter(Mandatory = $true)][string]$Destination,
		[string[]]$FullControlSids = @('S-1-5-18', 'S-1-5-32-544')
	)
	$Security = Get-SelfXPrivateSecurity -FullControlSids $FullControlSids
	$Rights = [System.Security.AccessControl.FileSystemRights]'Write, ReadPermissions, Synchronize'
	If('System.IO.FileSystemAclExtensions' -as [type])
	{
		$Target = [System.IO.FileSystemAclExtensions]::Create((New-Object System.IO.FileInfo($Destination)), [IO.FileMode]::CreateNew, $Rights, [IO.FileShare]::None, 81920, [IO.FileOptions]::None, $Security)
	}
	Else { $Target = New-Object System.IO.FileStream($Destination, [IO.FileMode]::CreateNew, $Rights, [IO.FileShare]::None, 81920, [IO.FileOptions]::None, $Security) }
	Try
	{
		$Written = $(If('System.IO.FileSystemAclExtensions' -as [type]) { [System.IO.FileSystemAclExtensions]::GetAccessControl($Target) } Else { $Target.GetAccessControl() })
		$Problem = Get-SelfXPrivateProblem -Security $Written -TrustedSids $FullControlSids
		If($Problem) { throw "The file '$Destination' of the private copy is not private after it was created: $Problem." }
		$Reader = [System.IO.File]::Open($Source, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
		$Sha = [System.Security.Cryptography.SHA256]::Create()
		Try
		{
			$Buffer = New-Object byte[] 81920
			While(($Read = $Reader.Read($Buffer, 0, $Buffer.Length)) -gt 0)
			{
				[void]$Sha.TransformBlock($Buffer, 0, $Read, $null, 0)
				$Target.Write($Buffer, 0, $Read)
			}
			[void]$Sha.TransformFinalBlock((New-Object byte[] 0), 0, 0)
			$Target.Flush($true)
			Return ([System.BitConverter]::ToString($Sha.Hash) -replace '-', '')
		}
		Finally { $Sha.Dispose(); $Reader.Dispose() }
	}
	Finally { $Target.Dispose() }
}

function Copy-SelfXPrivateTree {
	# F15/F16/F24: copies the folder From into the new folder To of the private copy: every folder is created with its rights
	# (New-SelfXPrivateFolder), every file on one handle (Copy-SelfXPrivateFile). The walk is done by hand and never enters a junction or
	# a link: one in From stops the copy. To must not exist. Returns the number of files.
	param(
		[Parameter(Mandatory = $true)][string]$From,
		[Parameter(Mandatory = $true)][string]$To,
		[string[]]$FullControlSids = @('S-1-5-18', 'S-1-5-32-544')
	)
	$FromItem = Get-Item -LiteralPath $From -Force -ErrorAction Stop
	If(-not $FromItem.PSIsContainer -or ($FromItem.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "'$From' is not a folder that can be copied into the private copy." }
	$FromRoot = $FromItem.FullName.TrimEnd('\')
	$ToRoot = [IO.Path]::GetFullPath($To).TrimEnd('\')
	New-SelfXPrivateFolder -Path $ToRoot -FullControlSids $FullControlSids
	$Count = 0
	$Pending = New-Object System.Collections.Generic.Stack[string]
	$Pending.Push($FromRoot)
	While($Pending.Count -gt 0)
	{
		$Folder = $Pending.Pop()
		ForEach($Child in @(Get-ChildItem -LiteralPath $Folder -Force -ErrorAction Stop))
		{
			$Relative = $Child.FullName.Substring($FromRoot.Length + 1)
			If($Child.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "$($Relative.Replace('\', '/')) is a link; it is not copied into the private copy." }
			$Target = Join-Path $ToRoot $Relative
			If($Child.PSIsContainer)
			{
				New-SelfXPrivateFolder -Path $Target -FullControlSids $FullControlSids
				$Pending.Push($Child.FullName)
			}
			Else
			{
				$null = Copy-SelfXPrivateFile -Source $Child.FullName -Destination $Target -FullControlSids $FullControlSids
				$Count++
			}
		}
	}
	Return $Count
}

function Test-SelfXPrivateTree {
	# F15/F16/F24: may the private copy be used? Returns '' when Path and every file and folder below it are no junction or link, are owned
	# by SYSTEM or Administrators, have rules that are not inherited and give no other identity any right (Get-SelfXPrivateProblem);
	# otherwise the reason with the relative name. The walk is done by hand and never enters a junction or a link. The service checks the
	# same before every start (IsSystemCopyPrivate). TrustedSids is a parameter for the tests only.
	param([Parameter(Mandatory = $true)][string]$Path, [string[]]$TrustedSids = @('S-1-5-18', 'S-1-5-32-544'))
	$Item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
	If($null -eq $Item) { return 'it does not exist' }
	If($Item.Attributes -band [IO.FileAttributes]::ReparsePoint) { return 'it is a junction or a link' }
	If(-not $Item.PSIsContainer) { return 'it is a file' }
	$Root = $Item.FullName.TrimEnd('\')
	$Problem = Get-SelfXPrivateProblem -Security (Get-Acl -LiteralPath $Root) -TrustedSids $TrustedSids
	If($Problem) { return "the folder itself: $Problem" }
	$Pending = New-Object System.Collections.Generic.Stack[string]
	$Pending.Push($Root)
	While($Pending.Count -gt 0)
	{
		$Folder = $Pending.Pop()
		ForEach($Child in @(Get-ChildItem -LiteralPath $Folder -Force -ErrorAction Stop))
		{
			$Relative = $Child.FullName.Substring($Root.Length + 1).Replace('\', '/')
			If($Child.Attributes -band [IO.FileAttributes]::ReparsePoint) { return "$Relative is a junction or a link" }
			$Problem = Get-SelfXPrivateProblem -Security (Get-Acl -LiteralPath $Child.FullName) -TrustedSids $TrustedSids
			If($Problem) { return "$($Relative): $Problem" }
			If($Child.PSIsContainer) { $Pending.Push($Child.FullName) }
		}
	}
	return ''
}

function Copy-SelfXSystemCopy {
	# F15/F16/F24: writes the private copy of an install folder (a stage or the install folder itself): InstallFolder\System with App and
	# Config, byte for byte the files of InstallFolder\App and InstallFolder\Config (with their lists and, in the mode Signature, their
	# catalogs), readable only by SYSTEM and Administrators. Users read App and Config (window, catalog, language files); the service reads,
	# checks and starts only the private copy, because anyone who can read a file can lock it. System must not exist. The copy is checked
	# afterwards (Test-SelfXPrivateTree; Test-SelfXInstalledFiles compares it with the lists). Returns the number of files.
	param([Parameter(Mandatory = $true)][string]$InstallFolder, [string[]]$FullControlSids = @('S-1-5-18', 'S-1-5-32-544'))
	$Root = [IO.Path]::GetFullPath($InstallFolder).TrimEnd('\')
	$System = Join-Path $Root 'System'
	New-SelfXPrivateFolder -Path $System -FullControlSids $FullControlSids
	$Count = 0
	ForEach($Name in @('App', 'Config')) { $Count += Copy-SelfXPrivateTree -From (Join-Path $Root $Name) -To (Join-Path $System $Name) -FullControlSids $FullControlSids }
	$Problem = Test-SelfXPrivateTree -Path $System -TrustedSids $FullControlSids
	If($Problem) { throw "The private copy '$System' is not private after it was written: $Problem." }
	Return $Count
}

function Move-SelfXFolderContent {
	# R3: moves every entry of one folder into another (rename on the same volume; files and folders), each with the retry of
	# Move-SelfXFolderWithRetry. Names in Exclude stay where they are. Returns the names that were moved. A failure throws; the entries
	# moved before it are already at the new place (the caller goes back).
	param(
		[Parameter(Mandatory = $true)][string]$From,
		[Parameter(Mandatory = $true)][string]$To,
		[string[]]$Exclude = @(),
		[Parameter(Mandatory = $true)][int]$Attempts,
		[Parameter(Mandatory = $true)][int]$DelaySeconds
	)
	ForEach($Item in @(Get-ChildItem -LiteralPath $From -Force | Sort-Object Name))
	{
		If($Exclude -contains $Item.Name) { continue }
		Move-SelfXFolderWithRetry -From $Item.FullName -To (Join-Path $To $Item.Name) -Attempts $Attempts -DelaySeconds $DelaySeconds
		$Item.Name
	}
}

function Get-SelfXInstallLayout {
	# R3: the layout of the installation in the install folder: 'Current' (App\SelfXService.exe), 'Old' (SelfXService.exe directly in the
	# install folder, versions before 3.1.0) or 'None'.
	param([Parameter(Mandatory = $true)][string]$InstallFolder)
	If(Test-Path -LiteralPath (Join-Path $InstallFolder 'App\SelfXService.exe') -PathType Leaf) { return 'Current' }
	If(Test-Path -LiteralPath (Join-Path $InstallFolder 'SelfXService.exe') -PathType Leaf) { return 'Old' }
	return 'None'
}

function Test-SelfXUninstallRest {
	# Pure: $true for the rest of an uninstallation that ended with 1618. Uninstall.ps1 deletes App\SelfXService.exe last, so the layout is
	# 'Current', but neither the service (ServicePath, as registered) nor the entry in Apps & Features (RegisteredFolder) points to this folder.
	# Both can point to the former folder, where an older version runs. The trust anchor says nothing: it belongs to no folder, and a failed
	# installation leaves it behind. A rest is no version to go back to: after a failure its files come back, but no service of SYSTEM is
	# registered from them (layout None, or Former for the version in the former folder).
	param([Parameter(Mandatory = $true)][string]$Layout, [Parameter(Mandatory = $true)][string]$InstallFolder, [string]$ServicePath = '', [string]$RegisteredFolder = '')
	$Folder = $InstallFolder.TrimEnd('\')
	return (($Layout -ceq 'Current') -and ($ServicePath.Trim('"') -ine (Join-Path $Folder 'App\SelfXService.exe')) -and ($RegisteredFolder.TrimEnd('\') -ine $Folder))
}

function Get-SelfXFormerLayout {
	# The layout to go back to when the install folder is new: 'Former' when the service is registered with exactly the program of the former
	# folder (3.1.0 to 3.1.2) and that folder holds SelfX; otherwise 'None'. Only the word is stored in the state of the update, never a path:
	# the way back always uses the fixed former folder.
	param([Parameter(Mandatory = $true)][string]$FormerFolder, [Parameter(Mandatory = $true)][string]$ServiceName)
	If(-not (Test-SelfXFormerProgram -Folder $FormerFolder)) { return 'None' }
	$Config = Get-SelfXServiceConfig -Name $ServiceName
	If(($null -eq $Config) -or ($Config.Path -ine ('"' + (Join-Path $FormerFolder 'App\SelfXService.exe') + '"'))) { return 'None' }
	return 'Former'
}

function Write-SelfXUpdateState {
	# R3: writes the state to go back to (Layout, Mode, Signers, DisplayVersion) as a new file and flushes it to the disk before the call
	# returns, so the file is complete before the first entry of the install folder is moved. An existing file is never overwritten.
	param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)]$State)
	$Text = [ordered]@{ Layout = "$($State.Layout)"; Mode = "$($State.Mode)"; Signers = @($State.Signers | ForEach-Object { "$_" }); DisplayVersion = "$($State.DisplayVersion)" } | ConvertTo-Json -Depth 3
	$Bytes = (New-Object System.Text.UTF8Encoding($false)).GetBytes($Text)
	$Stream = New-Object System.IO.FileStream($Path, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
	Try { $Stream.Write($Bytes, 0, $Bytes.Length); $Stream.Flush($true) } Finally { $Stream.Dispose() }
}

function Read-SelfXUpdateState {
	# R3: reads the state of before from the folder Old: SelfX.Undo.json when it exists (the way back already took every new entry out),
	# otherwise SelfX.Update.json. Both with the same rules as at installation. Returns Readable = $false when the file is missing, empty,
	# larger than MaxBytes, no JSON, or a field breaks its rule; then the caller does not decide anything from it (fail closed: the anchor
	# that is there stays, Apps & Features and the autostart are kept).
	param([Parameter(Mandatory = $true)][string]$Folder, [Parameter(Mandatory = $true)][long]$MaxBytes)
	$Unreadable = [pscustomobject]@{ Readable = $false; Layout = ''; Mode = ''; Signers = @(); DisplayVersion = '' }
	$Path = Join-Path $Folder 'SelfX.Undo.json'
	If(-not (Test-Path -LiteralPath $Path)) { $Path = Join-Path $Folder 'SelfX.Update.json' }
	$Item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
	If($null -eq $Item -or $Item.PSIsContainer -or ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $Item.Length -eq 0 -or $Item.Length -gt $MaxBytes) { return $Unreadable }
	Try { $Data = [IO.File]::ReadAllText($Item.FullName) | ConvertFrom-Json } Catch { return $Unreadable }
	If($null -eq $Data) { return $Unreadable }
	$Layout = "$($Data.Layout)"
	If(@('Current', 'Old', 'None', 'Former') -cnotcontains $Layout) { return $Unreadable }
	$Mode = "$($Data.Mode)"
	If(@('', 'Hash', 'Signature') -cnotcontains $Mode) { return $Unreadable }
	$Signers = @()
	If($Mode -ceq 'Signature') { Try { $Signers = @(ConvertTo-SelfXTrustedSignerList -TrustedSigner @($Data.Signers | ForEach-Object { "$_" })) } Catch { return $Unreadable } }
	$Version = "$($Data.DisplayVersion)"
	If(($Version -ne '') -and ($Version -notmatch '^[0-9A-Za-z.\-]{1,30}\z')) { return $Unreadable }
	Return [pscustomobject]@{ Readable = $true; Layout = $Layout; Mode = $Mode; Signers = $Signers; DisplayVersion = $Version }
}

function Test-SelfXNewRootEntry {
	# R3: is an entry of the install folder part of the new version (to be taken out when going back)? Yes when Old holds an entry of the
	# same name (the old one was moved out, so this one came in), or when it is App, Config or System and Stage exists without it (it was moved
	# in from there; also on a new installation, where Old is empty). An entry that was never moved out (the move stopped at a locked file)
	# stays where it is. Only used before SelfX.Undo.json exists: after that every new entry is already in Failed.
	param([Parameter(Mandatory = $true)]$Work, [Parameter(Mandatory = $true)][string]$Name)
	If(Test-Path -LiteralPath (Join-Path $Work.Old $Name)) { return $true }
	If((@('App', 'Config', 'System') -contains $Name) -and (Test-Path -LiteralPath $Work.Stage -PathType Container) -and -not (Test-Path -LiteralPath (Join-Path $Work.Stage $Name))) { return $true }
	return $false
}

function Open-SelfXServicePin {
	# Holds App\SelfXService.exe of the install folder open for reading (the caller disposes it). Every user may read this file, so a user could
	# open it without read sharing in the moment in which the service starts, and Windows could not start it. While this handle is open, such an
	# open fails; the start of the service reads the file and is not affected. Returns $null without the file, or with a warning when it cannot
	# be opened (Strict: that throws and counts as a transient failure).
	param([Parameter(Mandatory = $true)][string]$InstallFolder, [switch]$Strict)
	$File = Join-Path $InstallFolder 'App\SelfXService.exe'
	If(-not (Test-Path -LiteralPath $File -PathType Leaf)) { return $null }
	Try { return (Open-SelfXFileLimited -Path $File) }
	Catch
	{
		If($Strict) { Register-SelfXTransientFailure; throw "'$File' is held by another program: $($_.Exception.Message)" }
		Write-Warning "'$File' could not be held open for the start of the service: $($_.Exception.Message)"
		return $null
	}
}

function Undo-SelfXPayloadExchange {
	# R3: puts the former installation back, in two phases that a later run can continue:
	#  Phase 1 (only while SelfX.Undo.json does not exist): the service and every SelfX process are stopped, the new entries of the install
	#          folder go to Failed (Test-SelfXNewRootEntry), then SelfX.Update.json is renamed to SelfX.Undo.json in one step (an empty,
	#          flushed SelfX.Undo.json when the file is missing).
	#  Phase 2: Failed is deleted, what is still in Old comes back (the two state files stay), Stage is deleted, then the anchor and Apps &
	#          Features of before (Steps.Revert) and the service of before (Steps.RestoreService); both steps can run again without harm.
	#          A work folder that cannot be deleted is only a warning (the next run removes it), and a failed Revert does not keep the service from
	#          starting. App and Config get their rights again (their users' rights were taken in Old), while SelfXService.exe is held open so no
	#          user can lock it before the service starts. Old is removed at the end. When a step fails, Old with SelfX.Undo.json stays and the next run repeats only phase 2.
	# Returns the state of before (Read-SelfXUpdateState).
	param(
		[Parameter(Mandatory = $true)]$Work,
		[Parameter(Mandatory = $true)][string]$SafeDeleteExe,
		[Parameter(Mandatory = $true)][hashtable]$Steps,
		[Parameter(Mandatory = $true)][int]$Attempts,
		[Parameter(Mandatory = $true)][int]$DelaySeconds,
		[Parameter(Mandatory = $true)][long]$MaxBytes
	)
	$StateFiles = @('SelfX.Update.json', 'SelfX.Undo.json')
	$UpdateFile = Join-Path $Work.Old 'SelfX.Update.json'
	$UndoFile = Join-Path $Work.Old 'SelfX.Undo.json'
	# R3-N4: Done can exist here (created, then its check failed). It goes first, so a way back that stops is never taken for a complete update.
	Remove-SelfXWorkFolder -Path $Work.Done -SafeDeleteExe $SafeDeleteExe
	& $Steps.StopService | ForEach-Object { Write-Host "$_" }
	& $Steps.StopProcesses | ForEach-Object { Write-Host "$_" }
	If(-not (Test-Path -LiteralPath $Work.Root)) { New-Item -ItemType Directory -Path $Work.Root | Out-Null }
	If(-not (Test-Path -LiteralPath $UndoFile))
	{
		# Phase 1: take every new entry out of the install folder.
		Remove-SelfXWorkFolder -Path $Work.Failed -SafeDeleteExe $SafeDeleteExe
		New-SelfXProtectedFolder -Path $Work.Failed
		$Keep = @(Get-ChildItem -LiteralPath $Work.Root -Force | ForEach-Object { $_.Name } | Where-Object { -not (Test-SelfXNewRootEntry -Work $Work -Name $_) })
		$null = @(Move-SelfXFolderContent -From $Work.Root -To $Work.Failed -Exclude $Keep -Attempts $Attempts -DelaySeconds $DelaySeconds)
		If(Test-Path -LiteralPath $UpdateFile) { [IO.File]::Move($UpdateFile, $UndoFile) }
		Else
		{
			$Stream = New-Object System.IO.FileStream($UndoFile, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
			Try { $Stream.Flush($true) } Finally { $Stream.Dispose() }
		}
	}
	# Phase 2: bring back what is still in Old, then the registration of before.
	Try { Remove-SelfXWorkFolder -Path $Work.Failed -SafeDeleteExe $SafeDeleteExe } Catch { Write-Warning $_.Exception.Message }
	$null = @(Move-SelfXFolderContent -From $Work.Old -To $Work.Root -Exclude $StateFiles -Attempts $Attempts -DelaySeconds $DelaySeconds)
	Try { Remove-SelfXWorkFolder -Path $Work.Stage -SafeDeleteExe $SafeDeleteExe } Catch { Write-Warning $_.Exception.Message }
	$Saved = Read-SelfXUpdateState -Folder $Work.Old -MaxBytes $MaxBytes
	If(-not $Saved.Readable) { Write-Warning 'The state of before could not be read: the trust anchor is not written back, Apps & Features and the autostart of the status icon are kept, and SelfXService.exe of the install folder decides about the service.' }
	$Pin = Open-SelfXServicePin -InstallFolder $Work.Root
	Try
	{
		If((Test-Path -LiteralPath (Join-Path $Work.Root 'App') -PathType Container) -and (Test-Path -LiteralPath (Join-Path $Work.Root 'Config') -PathType Container))
		{
			Try { Set-SelfXInstallFolderRights -InstallFolder $Work.Root } Catch { Write-Warning "The rights of the version of before could not be set again; run the package again: $($_.Exception.Message)" }
		}
		$RevertFailure = $null
		Try { & $Steps.Revert $Saved | ForEach-Object { Write-Host "$_" } } Catch { $RevertFailure = $_ }
		& $Steps.RestoreService $Saved | ForEach-Object { Write-Host "$_" }
		If($null -ne $RevertFailure) { throw $RevertFailure }
	}
	Finally { If($null -ne $Pin) { $Pin.Dispose() } }
	Try { Remove-SelfXWorkFolder -Path $Work.Old -SafeDeleteExe $SafeDeleteExe } Catch { Write-Warning $_.Exception.Message }
	Return $Saved
}

function Restore-SelfXInterruptedUpdate {
	# R3: the work folders of a run that stopped (power loss, task ended) are found before anything else and give one clear state (the
	# table in docs\Installation.md, "Update with a way back"):
	#   Done exists and is safe        -> the update was complete: Old (without going back), Stage, Failed and then Done are deleted
	#   Done exists and is not safe    -> it is no mark: it is removed (link-safe), then the rules below apply
	#   Old exists and is not safe     -> it is never used: it is removed (link-safe); the install folder stays as it is
	#   Old exists and is safe         -> the version of before is put back (Undo-SelfXPayloadExchange, phase 1 or only phase 2)
	#   Stage, Failed                  -> deleted
	# Returns 'Clean', 'Completed', 'RolledBack' or 'Discarded'. A failure throws (nothing new is installed then).
	param(
		[Parameter(Mandatory = $true)][string]$InstallFolder,
		[Parameter(Mandatory = $true)][string]$SafeDeleteExe,
		[Parameter(Mandatory = $true)][hashtable]$Steps,
		[Parameter(Mandatory = $true)][int]$Attempts,
		[Parameter(Mandatory = $true)][int]$DelaySeconds,
		[Parameter(Mandatory = $true)][long]$MaxBytes
	)
	$Work = Get-SelfXUpdateWorkFolder -InstallFolder $InstallFolder
	If(Test-Path -LiteralPath $Work.Done)
	{
		$Problem = Test-SelfXWorkFolderSafe -Path $Work.Done
		If(-not $Problem)
		{
			ForEach($Left in @($Work.Old, $Work.Stage, $Work.Failed, $Work.Done)) { Remove-SelfXWorkFolder -Path $Left -SafeDeleteExe $SafeDeleteExe }
			Return 'Completed'
		}
		Write-Warning "The work folder '$($Work.Done)' is no mark of a complete update ($Problem); it is removed."
		Remove-SelfXWorkFolder -Path $Work.Done -SafeDeleteExe $SafeDeleteExe
	}
	$State = 'Clean'
	If(Test-Path -LiteralPath $Work.Old)
	{
		$Problem = Test-SelfXWorkFolderSafe -Path $Work.Old
		If($Problem)
		{
			Write-Warning "The work folder '$($Work.Old)' of an interrupted update is not used ($Problem); it is removed."
			Remove-SelfXWorkFolder -Path $Work.Old -SafeDeleteExe $SafeDeleteExe
			$State = 'Discarded'
		}
		Else
		{
			$null = Undo-SelfXPayloadExchange -Work $Work -SafeDeleteExe $SafeDeleteExe -Steps $Steps -Attempts $Attempts -DelaySeconds $DelaySeconds -MaxBytes $MaxBytes
			$State = 'RolledBack'
		}
	}
	ForEach($Left in @($Work.Stage, $Work.Failed)) { Remove-SelfXWorkFolder -Path $Left -SafeDeleteExe $SafeDeleteExe }
	Return $State
}

function Get-SelfXInterruptedTrustMode {
	# R3: read only, before any change. When a safe Old without Done holds a readable state, the next run goes back to that state, so its
	# trust mode is the one to compare the package with (Resolve-SelfXTrustMode). Returns $null in every other case (the anchor of the
	# device counts), else an object with Mode ('' when there was no installation before).
	param([Parameter(Mandatory = $true)][string]$InstallFolder, [Parameter(Mandatory = $true)][long]$MaxBytes)
	$Work = Get-SelfXUpdateWorkFolder -InstallFolder $InstallFolder
	If((Test-Path -LiteralPath $Work.Done) -or -not (Test-Path -LiteralPath $Work.Old)) { return $null }
	If(Test-SelfXWorkFolderSafe -Path $Work.Old) { return $null }
	$Saved = Read-SelfXUpdateState -Folder $Work.Old -MaxBytes $MaxBytes
	If(-not $Saved.Readable) { return $null }
	Return [pscustomobject]@{ Mode = $Saved.Mode }
}

function Get-SelfXUndoFailureText {
	# R3: what a failed way back left, in plain words: whether the files of before are already back in the install folder.
	param([Parameter(Mandatory = $true)]$Work)
	$Back = (Test-Path -LiteralPath (Join-Path $Work.Old 'SelfX.Undo.json')) -and (@(Get-ChildItem -LiteralPath $Work.Old -Force | Where-Object { @('SelfX.Update.json', 'SelfX.Undo.json') -notcontains $_.Name }).Count -eq 0)
	If($Back) { return 'the files of the version of before are back in the install folder, but its registration is not complete; run the package again to finish the way back' }
	return "the version of before is kept in '$($Work.Old)'; run the package again to put it back"
}

function Invoke-SelfXPayloadExchange {
	# R3: installs the checked package with a way back. Before the first step the package was checked completely (Bin, lists,
	# signatures, Windows, Tool_Config.xml). Steps (each before the next):
	#  1. Stage: a new protected folder next to the install folder; App and Config of the package and the private copy System of both are copied into it and checked
	#     (Test-SelfXInstalledFiles, in the mode Signature also the lists and catalogs). The old installation and its service keep running.
	#  2. SelfXService.exe of the old version is held open (Open-SelfXServicePin): when a user holds it, the run ends here and the old service
	#     was never stopped. Then the service is stopped (Steps.StopService) and every SelfX process is ended (Steps.StopProcesses): they keep files of App open.
	#  3. Old: a new protected folder with SelfX.Update.json (Saved: layout, anchor and Apps & Features of before, flushed to the disk), then
	#     the whole content of the install folder is moved into it (renames) and App, Config and System of Stage are moved in. The install folder
	#     itself stays (it may be the working folder of another process), so the paths of SelfXService.exe and SelfX.exe do not change.
	#     App and Config in Old lose the rights of the users (the work folders are private), so nobody can hold a file that the way back needs.
	#  4. The installed files are checked again while App and Config still have the private rights of the stage, so no user can hold a file
	#     that is read. Then the rights of the install folder, App and Config are set (Set-SelfXInstallFolderRights; System keeps its own
	#     rights) with SelfXService.exe held open until the service runs, then Steps.Apply (event log, trust anchor, debug key, service, shortcuts, Apps & Features, Run entry).
	#  5. Done: the empty protected folder Done is created; from this moment the new version counts. Then Old, Stage, Failed and Done are
	#     deleted (a failure there is a warning; the next run finishes it).
	# A failure in 2 to 5 (also when Done cannot be created) puts the former installation back (Undo-SelfXPayloadExchange) and throws; a
	# failure in 1 changes nothing (the service is started again only when it was stopped). Returns the number of installed files.
	param(
		[Parameter(Mandatory = $true)][string]$PackageFolder,
		[Parameter(Mandatory = $true)][string]$InstallFolder,
		[Parameter(Mandatory = $true)][string]$SafeDeleteExe,
		[Parameter(Mandatory = $true)][hashtable]$Steps,
		[Parameter(Mandatory = $true)]$Saved,
		[switch]$SignedPackage,
		$Verified,
		[Parameter(Mandatory = $true)][int]$Attempts,
		[Parameter(Mandatory = $true)][int]$DelaySeconds,
		[Parameter(Mandatory = $true)][long]$MaxBytes
	)
	$Work = Get-SelfXUpdateWorkFolder -InstallFolder $InstallFolder
	ForEach($Name in @('StopService', 'StopProcesses', 'StartService', 'Apply', 'Revert', 'RestoreService', 'ServiceStatus')) { If(-not ($Steps[$Name] -is [scriptblock])) { throw "The step $Name is missing." } }
	ForEach($Left in @($Work.Stage, $Work.Failed, $Work.Done, $Work.Old))
	{
		If(Test-Path -LiteralPath $Left) { throw "The work folder '$Left' is left over; it must be handled before (Restore-SelfXInterruptedUpdate)." }
	}
	# 1. stage
	New-SelfXProtectedFolder -Path $Work.Stage
	$Count = 0
	Try
	{
		Copy-SelfXPayload -PackageFolder $PackageFolder -InstallFolder $Work.Stage -SignedPackage:$SignedPackage
		$null = Test-SelfXInstalledFiles -InstallFolder $Work.Stage -SignedPackage:$SignedPackage
		If($SignedPackage) { Test-SelfXInstalledLists -InstallFolder $Work.Stage -Verified $Verified }
	}
	Catch
	{
		$Failure = $_
		Try { Remove-SelfXWorkFolder -Path $Work.Stage -SafeDeleteExe $SafeDeleteExe } Catch { Write-Warning $_.Exception.Message }
		$script:SelfXTransientFailure = $false
		throw "The new version was refused before the installed one was touched: $($Failure.Exception.Message)"
	}
	# 2. to 5. exchange; from the first move on a failure goes back
	$Exchanged = $false
	$Pin = $null
	Try
	{
		$Pin = Open-SelfXServicePin -InstallFolder $Work.Root -Strict
		& $Steps.StopService | ForEach-Object { Write-Host "$_" }
		& $Steps.StopProcesses | ForEach-Object { Write-Host "$_" }
		New-SelfXProtectedFolder -Path $Work.Old
		Write-SelfXUpdateState -Path (Join-Path $Work.Old 'SelfX.Update.json') -State $Saved
		If(-not (Test-Path -LiteralPath $Work.Root)) { New-Item -ItemType Directory -Path $Work.Root | Out-Null }
		$Exchanged = $true
		# A folder with an open file cannot be renamed.
		If($null -ne $Pin) { $Pin.Dispose(); $Pin = $null }
		$null = @(Move-SelfXFolderContent -From $Work.Root -To $Work.Old -Exclude @() -Attempts $Attempts -DelaySeconds $DelaySeconds)
		ForEach($Name in @('App', 'Config'))
		{
			$OldFolder = Join-Path $Work.Old $Name
			If(Test-Path -LiteralPath $OldFolder -PathType Container) { Try { Reset-SelfXConfigFolderRights -Path $OldFolder } Catch { Write-Warning "The rights of the users on '$OldFolder' were not removed: $($_.Exception.Message)" } }
		}
		ForEach($Name in @('App', 'Config', 'System')) { Move-SelfXFolderWithRetry -From (Join-Path $Work.Stage $Name) -To (Join-Path $Work.Root $Name) -Attempts $Attempts -DelaySeconds $DelaySeconds }
		$Count = Test-SelfXInstalledFiles -InstallFolder $Work.Root -SignedPackage:$SignedPackage
		If($SignedPackage) { Test-SelfXInstalledLists -InstallFolder $Work.Root -Verified $Verified }
		$Pin = Open-SelfXServicePin -InstallFolder $Work.Root
		Set-SelfXInstallFolderRights -InstallFolder $Work.Root
		& $Steps.Apply | ForEach-Object { Write-Host "$_" }
		If($null -ne $Pin) { $Pin.Dispose(); $Pin = $null }
		New-SelfXProtectedFolder -Path $Work.Done
	}
	Catch
	{
		$Failure = $_
		If(-not $Exchanged)
		{
			# Nothing of the installation was moved: the service of before is started again.
			Try { If(Test-Path -LiteralPath $Work.Old) { Remove-SelfXWorkFolder -Path $Work.Old -SafeDeleteExe $SafeDeleteExe } } Catch { Write-Warning $_.Exception.Message }
			Try { & $Steps.StartService | ForEach-Object { Write-Host "$_" } } Catch { Write-Warning "The service of before could not be started again: $($_.Exception.Message)" }
			If($null -ne $Pin) { $Pin.Dispose(); $Pin = $null }
			Try { Remove-SelfXWorkFolder -Path $Work.Stage -SafeDeleteExe $SafeDeleteExe } Catch { Write-Warning $_.Exception.Message }
			throw "The update stopped before the installed version was touched: $($Failure.Exception.Message)"
		}
		If($null -ne $Pin) { $Pin.Dispose(); $Pin = $null }
		Try { $Back = Undo-SelfXPayloadExchange -Work $Work -SafeDeleteExe $SafeDeleteExe -Steps $Steps -Attempts $Attempts -DelaySeconds $DelaySeconds -MaxBytes $MaxBytes }
		Catch
		{
			$UndoFailure = $_
			# Stage is needed by the next run only while the new entries are not all taken out (before SelfX.Undo.json exists).
			If(Test-Path -LiteralPath (Join-Path $Work.Old 'SelfX.Undo.json')) { Try { Remove-SelfXWorkFolder -Path $Work.Stage -SafeDeleteExe $SafeDeleteExe } Catch { Write-Warning $_.Exception.Message } }
			$script:SelfXTransientFailure = $false
			throw "The update failed ($($Failure.Exception.Message)) and the way back did not finish ($($UndoFailure.Exception.Message)): $(Get-SelfXUndoFailureText -Work $Work)."
		}
		$Service = "$(& $Steps.ServiceStatus)"
		$What = $(
			If(-not $Back.Readable) { "the files of the version of before were put back (the state of before could not be read, the trust anchor was not written back), its service is $Service" }
			ElseIf($Back.Layout -ceq 'None') { 'there was no installation before; nothing is installed' }
			ElseIf($Back.Layout -ceq 'Old') { "the files of the version before 3.1.0 were put back, its service is $Service" }
			ElseIf($Service -ceq 'Running') { 'the version of before was put back and runs again' }
			Else { "the version of before was put back, but its service is $Service" }
		)
		throw "The update failed, $($What): $($Failure.Exception.Message)"
	}
	# Done exists: the new version counts. The clean-up can fail without harm (the next run finishes it): it stops at the first work folder
	# it cannot remove, so Done is removed only after Old, Stage and Failed are gone (Old without Done would be taken for an update that did
	# not finish).
	Try { ForEach($Left in @($Work.Old, $Work.Stage, $Work.Failed, $Work.Done)) { Remove-SelfXWorkFolder -Path $Left -SafeDeleteExe $SafeDeleteExe } }
	Catch { Write-Warning "The update is installed; the work folders could not be removed yet (the next run of the package removes them): $($_.Exception.Message)" }
	Return $Count
}

function Copy-SelfXPayload {
	# Copies the checked package into the emptied install folder: App\* (code, SelfX.Code.json), Uninstall.ps1, SelfXService.exe,
	# SelfX.exe, Bin\Audio\SelfXAudio.dll, Bin\Disturb\SelfXDisturb.dll, Bin\Native\SelfXNative.dll and Bin\Search\SelfXSearch.dll into InstallFolder\App, and
	# Config\* (configuration, SelfX.Config.json) into InstallFolder\Config. Nothing is copied to the install folder itself. Then the
	# private copy InstallFolder\System of both folders for the service (Copy-SelfXSystemCopy; System must not exist yet).
	# With -SignedPackage (trust mode Signature) the two signed catalogs are installed next to their lists: SelfX.Code.cat from
	# the top of the package into App, Config\SelfX.Config.cat into Config. The service checks the lists against them.
	param(
		[Parameter(Mandatory = $true)][string]$PackageFolder,
		[Parameter(Mandatory = $true)][string]$InstallFolder,
		[switch]$SignedPackage
	)
	$Bin = Join-Path $PackageFolder 'Bin'
	$App = Join-Path $InstallFolder 'App'
	$Config = Join-Path $InstallFolder 'Config'
	# A folder of the old layout that is still in use (working directory) may remain empty; App and Config are created fresh.
	New-Item -ItemType Directory -Path $App, $Config -Force | Out-Null
	Copy-Item -Path (Join-Path (Join-Path $PackageFolder 'App') '*') -Destination $App -Recurse -Force
	Copy-Item -Path (Join-Path (Join-Path $PackageFolder 'Config') '*') -Destination $Config -Recurse -Force
	# Trust mode Signature: both catalogs are installed. Trust mode Hash: no catalog is installed (the file check of the service
	# then accepts only the files of the two lists).
	$ConfigCatalog = Join-Path $Config 'SelfX.Config.cat'
	If($SignedPackage) { Copy-Item -LiteralPath (Join-Path $PackageFolder 'SelfX.Code.cat') -Destination (Join-Path $App 'SelfX.Code.cat') -Force }
	ElseIf(Test-Path -LiteralPath $ConfigCatalog -PathType Leaf) { Remove-Item -LiteralPath $ConfigCatalog -Force }
	Copy-Item -LiteralPath (Join-Path $PackageFolder 'Uninstall.ps1') -Destination $App -Force
	ForEach($Program in @('SelfXService.exe', 'SelfX.exe')) { Copy-Item -LiteralPath (Join-Path $Bin $Program) -Destination (Join-Path $App $Program) -Force }

	# Library for PowerShell 7 (Core Audio, action "No sound").
	$Audio = Join-Path $App 'Audio'
	New-Item -ItemType Directory -Path $Audio -Force | Out-Null
	Copy-Item -LiteralPath (Join-Path (Join-Path $Bin 'Audio') 'SelfXAudio.dll') -Destination $Audio -Force
	# Library for PowerShell 7 (state of the notification area, hint before disruptive actions).
	$Disturb = Join-Path $App 'Disturb'
	New-Item -ItemType Directory -Path $Disturb -Force | Out-Null
	Copy-Item -LiteralPath (Join-Path (Join-Path $Bin 'Disturb') 'SelfXDisturb.dll') -Destination $Disturb -Force
	# Library for PowerShell 7 (native calls of the window and the status icon: taskbar identity, DestroyIcon, check of the pipe server).
	$Native = Join-Path $App 'Native'
	New-Item -ItemType Directory -Path $Native -Force | Out-Null
	Copy-Item -LiteralPath (Join-Path (Join-Path $Bin 'Native') 'SelfXNative.dll') -Destination $Native -Force
	# Library for PowerShell 7 as SYSTEM (state of the Windows Search catalog, read only; loaded by the health collection after its SHA256 was checked).
	$Search = Join-Path $App 'Search'
	New-Item -ItemType Directory -Path $Search -Force | Out-Null
	Copy-Item -LiteralPath (Join-Path (Join-Path $Bin 'Search') 'SelfXSearch.dll') -Destination $Search -Force
	# F15/F16/F24: the private copy for SYSTEM (System\App and System\Config), from the files just copied.
	$null = Copy-SelfXSystemCopy -InstallFolder $InstallFolder
}

function ConvertTo-SelfXTrustedSignerList {
	# The list of allowed signers of -TrustedSigner: SHA1 thumbprints of exactly 40 hexadecimal characters. With powershell.exe -File
	# the value "A,B" arrives as one string, so every entry is also split at commas. Returns the thumbprints in upper case without
	# duplicates. An empty list, an empty entry, any other character (also a space inside a thumbprint) or more than Maximum entries
	# throws: the list never means "everything is allowed". The text is not repeated in the message (it may be long or contain
	# control characters).
	param([string[]]$TrustedSigner, [int]$Maximum = 10)
	$List = New-Object System.Collections.Generic.List[string]
	ForEach($Item in @($TrustedSigner))
	{
		ForEach($Part in @("$Item" -split ','))
		{
			$Value = $Part.Trim()
			If($Value -notmatch '^[0-9A-Fa-f]{40}\z') { throw '-TrustedSigner: every entry must be a SHA1 thumbprint of exactly 40 hexadecimal characters (several entries are separated by commas). Nothing was changed.' }
			$Value = $Value.ToUpperInvariant()
			If(-not $List.Contains($Value)) { $List.Add($Value) }
		}
	}
	If($List.Count -eq 0) { throw '-TrustedSigner is empty: at least one SHA1 thumbprint (40 hexadecimal characters) is required. Nothing was changed.' }
	If($List.Count -gt $Maximum) { throw "-TrustedSigner: at most $Maximum thumbprints are allowed. Nothing was changed." }
	Return $List.ToArray()
}

function Get-SelfXTrustAnchor {
	# Reads the trust anchor (64-bit view of the registry). Returns $null when the key does not exist, otherwise an object with Mode
	# ('Hash', 'Signature' or 'Invalid' for any other content) and Signers. A key that cannot be read throws (the caller stops:
	# fail closed). Hive and SubKey are parameters for the tests only.
	param(
		[ValidateSet('LocalMachine', 'CurrentUser')][string]$Hive = 'LocalMachine',
		[string]$SubKey = 'SOFTWARE\SelfX\Trust'
	)
	$Base = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]$Hive, [Microsoft.Win32.RegistryView]::Registry64)
	Try
	{
		$Key = $Base.OpenSubKey($SubKey, $false)
		If($null -eq $Key) { return $null }
		Try
		{
			$Mode = 'Invalid'
			If($Key.GetValueKind('Mode') -eq [Microsoft.Win32.RegistryValueKind]::String)
			{
				$Text = "$($Key.GetValue('Mode'))"
				If(($Text -ceq 'Hash') -or ($Text -ceq 'Signature')) { $Mode = $Text }
			}
			$Signers = @()
			If(@($Key.GetValueNames()) -contains 'Signers')
			{
				If($Key.GetValueKind('Signers') -eq [Microsoft.Win32.RegistryValueKind]::MultiString) { $Signers = @($Key.GetValue('Signers') | ForEach-Object { "$_" }) }
				Else { $Mode = 'Invalid' }
			}
			Return [pscustomobject]@{ Mode = $Mode; Signers = $Signers }
		}
		Catch [System.IO.IOException] { Return [pscustomobject]@{ Mode = 'Invalid'; Signers = @() } }
		Finally { $Key.Dispose() }
	}
	Finally { $Base.Dispose() }
}

function Resolve-SelfXTrustMode {
	# Decides the trust mode of this installation and refuses a downgrade. InstalledMode is the mode of the anchor on the device
	# ($null = no anchor, 'Hash', 'Signature' or 'Invalid'). Returns 'Signature' or 'Hash'.
	#  - -TrustedSigner given: Signature (from every state). -AllowHashMode together with it is a contradiction: throws.
	#  - no -TrustedSigner: Hash, when the device has no anchor or the anchor says Hash. When the anchor says Signature (or cannot
	#    be understood: treated like Signature, fail closed) the installation stops, unless -AllowHashMode is given.
	param([string]$InstalledMode, [bool]$SignatureRequested, [bool]$AllowHashMode)
	If($SignatureRequested)
	{
		If($AllowHashMode) { throw '-TrustedSigner and -AllowHashMode cannot be used together. Nothing was changed.' }
		Return 'Signature'
	}
	If((-not $InstalledMode) -or ($InstalledMode -ceq 'Hash')) { return 'Hash' }
	If(-not $AllowHashMode)
	{
		throw 'This device is in the trust mode Signature (HKLM\SOFTWARE\SelfX\Trust), but -TrustedSigner was not given. Install with -TrustedSigner <thumbprint>, or allow the change to the mode Hash with the switch -AllowHashMode. Nothing was changed.'
	}
	Return 'Hash'
}

function Test-SelfXFileSignature {
	# Authenticode signature of one file: the status must be Valid AND the signer must be one of the allowed thumbprints ("any valid
	# signature" is not enough). Returns the reason: Ok, FileMissing, NotSigned, HashMismatch, NotSupported, NotTrusted (every other
	# status, for example a root that the device does not trust or a certificate that expired without a time stamp),
	# SignerNotAllowed, Error. Same rule and same reasons as Test-SelfXSignature in tools\SelfXSigning.ps1 (that file is not part of
	# the package; Test-InstallBinaries.ps1 checks that both answer alike). The revocation check is the one of Windows: a
	# revocation list that cannot be reached does not change the status.
	param(
		[Parameter(Mandatory = $true)][string]$Path,
		[Parameter(Mandatory = $true)][string[]]$AllowedThumbprint
	)
	If(-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return 'FileMissing' }
	Try { $Signature = Get-AuthenticodeSignature -LiteralPath $Path -ErrorAction Stop }
	Catch { return 'Error' }
	If($null -eq $Signature) { return 'Error' }
	$Status = [string]$Signature.Status
	If($Status -eq 'Valid')
	{
		$Thumbprint = ''
		If($null -ne $Signature.SignerCertificate) { $Thumbprint = "$($Signature.SignerCertificate.Thumbprint)".ToUpperInvariant() }
		If($Thumbprint -notmatch '^[0-9A-F]{40}\z') { return 'Error' }
		If($AllowedThumbprint -notcontains $Thumbprint) { return 'SignerNotAllowed' }
		Return 'Ok'
	}
	If($Status -eq 'NotSigned') { return 'NotSigned' }
	If($Status -eq 'HashMismatch') { return 'HashMismatch' }
	If($Status -eq 'NotSupportedFileFormat') { return 'NotSupported' }
	Return 'NotTrusted'
}

function Test-SelfXPackageCatalog {
	# A signed catalog of the package: the catalog is signed by an allowed signer (Test-SelfXFileSignature), uses SHA256, and the
	# folder matches it exactly. The catalog lies at the top of the folder it covers and is not counted itself. Files below the
	# folders of SkipFolder (relative to Folder) are not part of this catalog. The lists of Test-FileCatalog -Detailed are compared
	# here, so the reason names the files. Returns 'Ok' or the reason: FileMissing, CatalogSignature:<reason>, HashAlgorithm,
	# NoDetails, FilesDiffer (...), Error. Anything unexpected, also an exception, is a reason and never 'Ok' (fail closed).
	param(
		[Parameter(Mandatory = $true)][string]$CatalogPath,
		[Parameter(Mandatory = $true)][string]$Folder,
		[Parameter(Mandatory = $true)][string[]]$AllowedThumbprint,
		[string[]]$SkipFolder = @()
	)
	Try
	{
		$Root = [IO.Path]::GetFullPath($Folder).TrimEnd('\')
		$Catalog = [IO.Path]::GetFullPath($CatalogPath)
		If(-not (Test-Path -LiteralPath $Root -PathType Container) -or -not (Test-Path -LiteralPath $Catalog -PathType Leaf)) { return 'FileMissing' }
		If((Split-Path -Parent $Catalog).TrimEnd('\') -ine $Root) { return 'Error' }
		$Reason = Test-SelfXFileSignature -Path $Catalog -AllowedThumbprint $AllowedThumbprint
		If($Reason -ne 'Ok') { return "CatalogSignature:$Reason" }
		$CatalogKey = (Split-Path -Leaf $Catalog).ToLowerInvariant()
		$Information = Test-FileCatalog -Path $Root -CatalogFilePath $Catalog -Detailed -FilesToSkip @(Split-Path -Leaf $Catalog) -ErrorAction Stop
		If($null -eq $Information -or $null -eq $Information.CatalogItems -or $null -eq $Information.PathItems) { return 'NoDetails' }
		If("$($Information.HashAlgorithm)" -notmatch 'SHA256') { return 'HashAlgorithm' }
		$InCatalog = @{}
		ForEach($Key in @($Information.CatalogItems.Keys)) { $InCatalog[([string]$Key).Replace('/', '\').ToLowerInvariant()] = [string]$Information.CatalogItems[$Key] }
		$InFolder = @{}
		ForEach($Key in @($Information.PathItems.Keys)) { $InFolder[([string]$Key).Replace('/', '\').ToLowerInvariant()] = [string]$Information.PathItems[$Key] }
		$InCatalog.Remove($CatalogKey)
		$InFolder.Remove($CatalogKey)
		ForEach($Skip in @($SkipFolder))
		{
			$Prefix = "$Skip".Trim('\').ToLowerInvariant() + '\'
			ForEach($Key in @($InFolder.Keys)) { If($Key.StartsWith($Prefix, [StringComparison]::Ordinal)) { $InFolder.Remove($Key) } }
		}
		If($InCatalog.Count -eq 0) { return 'NoDetails' }
		$Changed = New-Object System.Collections.Generic.List[string]
		$Missing = New-Object System.Collections.Generic.List[string]
		$Extra = New-Object System.Collections.Generic.List[string]
		ForEach($Key in $InCatalog.Keys)
		{
			If(-not $InFolder.ContainsKey($Key)) { $Missing.Add($Key) }
			ElseIf($InFolder[$Key] -ne $InCatalog[$Key]) { $Changed.Add($Key) }
		}
		ForEach($Key in $InFolder.Keys) { If(-not $InCatalog.ContainsKey($Key)) { $Extra.Add($Key) } }
		If(($Changed.Count + $Missing.Count + $Extra.Count) -eq 0) { return 'Ok' }
		$Parts = @()
		ForEach($Group in @(@{ Name = 'changed'; Items = $Changed }, @{ Name = 'missing'; Items = $Missing }, @{ Name = 'not in the catalog'; Items = $Extra }))
		{
			If($Group.Items.Count -eq 0) { continue }
			$Names = @($Group.Items | Sort-Object | Select-Object -First 5)
			$More = $(If($Group.Items.Count -gt 5) { " and $($Group.Items.Count - 5) more" } Else { '' })
			$Parts += "$($Group.Name): $($Names -join ', ')$More"
		}
		Return "FilesDiffer ($($Parts -join '; '))"
	}
	Catch { return 'Error' }
}

function Test-SelfXUnsignedPackageFile {
	# Trust mode Signature: true for the only file of the package that needs no embedded signature, given as the path relative to the
	# package folder: Detection.ps1 at the top of the package. Intune gets the detection script as a separate upload (the package wizard
	# signs that copy with the certificate of the company), Install.ps1 never runs the copy in the package and does not install it, and
	# the service does not know it. In a full package it stays covered by the signed catalog SelfX.Code.cat. Exactly this one fixed path:
	# no extension rule, no name pattern; a Detection.ps1 in another folder or a file with a similar name must be signed like every other
	# script. Windows compares file names without regard to case; so does this check (the same file has no second spelling).
	param([Parameter(Mandatory = $true)][string]$RelativePath)
	$Unsigned = @('Detection.ps1')
	ForEach($Name in $Unsigned) { If([string]::Equals($RelativePath, $Name, [StringComparison]::OrdinalIgnoreCase)) { return $true } }
	return $false
}

function Test-SelfXPackageSignatures {
	# Trust mode Signature: checks the whole package before anything on the device is changed. Throws at the first failed part.
	#  1. No link (junction, symbolic link) in the package.
	#  2. Every .exe, .dll, .ps1, .psm1 and .psd1 of the package (Install.ps1 and the libraries of other publishers in Bin included)
	#     has a signature with the status Valid of an allowed signer. Only exception: Detection.ps1 at the top of the package
	#     (Test-SelfXUnsignedPackageFile); it is covered by SelfX.Code.cat in step 4.
	#  3. Config\SelfX.Config.cat is signed by an allowed signer and matches the folder Config.
	#  4. SelfX.Code.cat at the top of the package is signed by an allowed signer and matches everything else in the package (all
	#     files outside Config: App with SelfX.Code.json, the language files and the images, Bin with SelfX.Binaries.json, the
	#     sources in Service, the scripts at the top). So no file of the package is without a signature of an allowed signer.
	# Returns an object with Files (number of files of step 2) and the SHA256 of the two lists and of the two catalogs as they were
	# checked (CodeListHash, ConfigListHash, CodeCatalogHash, ConfigCatalogHash); Install.ps1 compares the installed lists and
	# catalogs with them after the copy.
	param(
		[Parameter(Mandatory = $true)][string]$PackageFolder,
		[Parameter(Mandatory = $true)][string[]]$AllowedThumbprint
	)
	$Allowed = @(ConvertTo-SelfXTrustedSignerList -TrustedSigner $AllowedThumbprint)
	$Root = (Get-Item -LiteralPath $PackageFolder -Force).FullName.TrimEnd('\')
	$Items = @(Get-ChildItem -LiteralPath $Root -Recurse -Force)
	ForEach($Item in $Items)
	{
		If($Item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Trust mode Signature: the package contains a link ($($Item.FullName.Substring($Root.Length + 1))). Nothing was changed." }
	}
	$SignedTypes = @('.exe', '.dll', '.ps1', '.psm1', '.psd1')
	$Count = 0
	$Problems = New-Object System.Collections.Generic.List[string]
	ForEach($Item in $Items)
	{
		If($Item.PSIsContainer -or ($SignedTypes -notcontains $Item.Extension.ToLowerInvariant())) { continue }
		If(Test-SelfXUnsignedPackageFile -RelativePath $Item.FullName.Substring($Root.Length + 1)) { continue }
		$Count++
		$Reason = Test-SelfXFileSignature -Path $Item.FullName -AllowedThumbprint $Allowed
		If($Reason -ne 'Ok') { $Problems.Add("$($Item.FullName.Substring($Root.Length + 1)) ($Reason)") }
	}
	If($Count -eq 0) { throw 'Trust mode Signature: the package contains no program or script. Nothing was changed.' }
	If($Problems.Count -gt 0)
	{
		$Shown = @($Problems | Select-Object -First 10) -join ', '
		$More = $(If($Problems.Count -gt 10) { " and $($Problems.Count - 10) more" } Else { '' })
		throw "Trust mode Signature: $($Problems.Count) of $Count programs and scripts of the package have no valid signature of an allowed signer: $Shown$More. Nothing was changed."
	}
	$ConfigSource = Join-Path $Root 'Config'
	$Result = Test-SelfXPackageCatalog -CatalogPath (Join-Path $ConfigSource 'SelfX.Config.cat') -Folder $ConfigSource -AllowedThumbprint $Allowed
	If($Result -ne 'Ok') { throw "Trust mode Signature: Config\SelfX.Config.cat is not a valid signed catalog of the folder Config: $Result. Nothing was changed." }
	$Result = Test-SelfXPackageCatalog -CatalogPath (Join-Path $Root 'SelfX.Code.cat') -Folder $Root -AllowedThumbprint $Allowed -SkipFolder @('Config')
	If($Result -ne 'Ok') { throw "Trust mode Signature: SelfX.Code.cat is not a valid signed catalog of the package (all files outside Config): $Result. Nothing was changed." }
	$CodeList = Join-Path (Join-Path $Root 'App') 'SelfX.Code.json'
	$ConfigList = Join-Path $ConfigSource 'SelfX.Config.json'
	ForEach($List in @($CodeList, $ConfigList))
	{
		If(-not (Test-Path -LiteralPath $List -PathType Leaf)) { throw "Trust mode Signature: $(Split-Path -Leaf $List) is missing in the package. Nothing was changed." }
	}
	Return [pscustomobject]@{
		Files          = $Count
		CodeListHash      = (Get-SelfXFileSha256 -LiteralPath $CodeList)
		ConfigListHash    = (Get-SelfXFileSha256 -LiteralPath $ConfigList)
		CodeCatalogHash   = (Get-SelfXFileSha256 -LiteralPath (Join-Path $Root 'SelfX.Code.cat'))
		ConfigCatalogHash = (Get-SelfXFileSha256 -LiteralPath (Join-Path $ConfigSource 'SelfX.Config.cat'))
	}
}

function Test-SelfXInstalledLists {
	# Trust mode Signature, after the copy: the installed lists are byte for byte the lists that the signed catalogs covered when
	# the package was checked, and the installed catalogs are byte for byte the checked catalogs (no second look at the package; a
	# list or catalog changed between check and copy is found here). Together with Test-SelfXInstalledFiles this binds every
	# installed file to the signed package, the private copy System included. Throws on a difference.
	param(
		[Parameter(Mandatory = $true)][string]$InstallFolder,
		[Parameter(Mandatory = $true)]$Verified
	)
	$Lists = @(
		@{ Path = (Join-Path (Join-Path $InstallFolder 'App') 'SelfX.Code.json'); Hash = "$($Verified.CodeListHash)"; Name = 'App\SelfX.Code.json' },
		@{ Path = (Join-Path (Join-Path $InstallFolder 'Config') 'SelfX.Config.json'); Hash = "$($Verified.ConfigListHash)"; Name = 'Config\SelfX.Config.json' },
		@{ Path = (Join-Path (Join-Path $InstallFolder 'App') 'SelfX.Code.cat'); Hash = "$($Verified.CodeCatalogHash)"; Name = 'App\SelfX.Code.cat' },
		@{ Path = (Join-Path (Join-Path $InstallFolder 'Config') 'SelfX.Config.cat'); Hash = "$($Verified.ConfigCatalogHash)"; Name = 'Config\SelfX.Config.cat' },
		@{ Path = (Join-Path $InstallFolder 'System\App\SelfX.Code.json'); Hash = "$($Verified.CodeListHash)"; Name = 'System\App\SelfX.Code.json' },
		@{ Path = (Join-Path $InstallFolder 'System\Config\SelfX.Config.json'); Hash = "$($Verified.ConfigListHash)"; Name = 'System\Config\SelfX.Config.json' },
		@{ Path = (Join-Path $InstallFolder 'System\App\SelfX.Code.cat'); Hash = "$($Verified.CodeCatalogHash)"; Name = 'System\App\SelfX.Code.cat' },
		@{ Path = (Join-Path $InstallFolder 'System\Config\SelfX.Config.cat'); Hash = "$($Verified.ConfigCatalogHash)"; Name = 'System\Config\SelfX.Config.cat' }
	)
	ForEach($List in $Lists)
	{
		If($List.Hash -notmatch '^[0-9A-Fa-f]{64}\z') { throw "The checked SHA256 of $($List.Name) is missing." }
		If(-not (Test-Path -LiteralPath $List.Path -PathType Leaf)) { throw "$($List.Name) is missing in the installation folder." }
		If((Get-SelfXFileSha256 -LiteralPath $List.Path) -ne $List.Hash) { throw "$($List.Name) in the installation folder is not the file that was checked in the signed package (changed between check and copy)." }
	}
}

function Set-SelfXTrustAnchor {
	# Writes the trust anchor: Mode (REG_SZ, 'Hash' or 'Signature') and, in the mode Signature, Signers (REG_MULTI_SZ, the allowed
	# thumbprints); in the mode Hash the value Signers is removed. Every other value and sub key is removed. Owner Administrators
	# (S-1-5-32-544); rights not inherited: SYSTEM (S-1-5-18) and Administrators full control, users (S-1-5-32-545) read. All
	# accounts by SID. Afterwards the anchor is read back and its rights are checked (Test-SelfXTrustAnchorState); a difference
	# throws. Hive, SubKey, OwnerSid and FullControlSids are parameters for the tests only.
	param(
		[Parameter(Mandatory = $true)][ValidateSet('Hash', 'Signature')][string]$Mode,
		[string[]]$Signers = @(),
		[ValidateSet('LocalMachine', 'CurrentUser')][string]$Hive = 'LocalMachine',
		[string]$SubKey = 'SOFTWARE\SelfX\Trust',
		[string]$OwnerSid = 'S-1-5-32-544',
		[string[]]$FullControlSids = @('S-1-5-18', 'S-1-5-32-544')
	)
	If($Mode -eq 'Signature') { $Signers = @(ConvertTo-SelfXTrustedSignerList -TrustedSigner $Signers) } Else { $Signers = @() }
	$Security = New-Object System.Security.AccessControl.RegistrySecurity
	$Security.SetAccessRuleProtection($true, $false)
	$Security.SetOwner((New-Object System.Security.Principal.SecurityIdentifier($OwnerSid)))
	$Inherit = [System.Security.AccessControl.InheritanceFlags]::ContainerInherit
	$Propagate = [System.Security.AccessControl.PropagationFlags]::None
	$Allow = [System.Security.AccessControl.AccessControlType]::Allow
	ForEach($Sid in $FullControlSids)
	{
		$Security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($Sid)), [System.Security.AccessControl.RegistryRights]::FullControl, $Inherit, $Propagate, $Allow)))
	}
	$Security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-545')), [System.Security.AccessControl.RegistryRights]::ReadKey, $Inherit, $Propagate, $Allow)))
	$Base = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]$Hive, [Microsoft.Win32.RegistryView]::Registry64)
	Try
	{
		$Key = $Base.CreateSubKey($SubKey, [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree)
		If($null -eq $Key) { throw 'The trust anchor could not be created.' }
		Try
		{
			$Key.SetAccessControl($Security)
			ForEach($Child in @($Key.GetSubKeyNames())) { $Key.DeleteSubKeyTree($Child, $false) }
			ForEach($Name in @($Key.GetValueNames())) { If(($Name -ne 'Mode') -and ($Name -ne 'Signers')) { $Key.DeleteValue($Name, $false) } }
			$Key.SetValue('Mode', $Mode, [Microsoft.Win32.RegistryValueKind]::String)
			If($Mode -eq 'Signature') { $Key.SetValue('Signers', [string[]]$Signers, [Microsoft.Win32.RegistryValueKind]::MultiString) }
			Else { $Key.DeleteValue('Signers', $false) }
			$Key.Flush()
		}
		Finally { $Key.Dispose() }
	}
	Finally { $Base.Dispose() }
	$Problem = Test-SelfXTrustAnchorState -Mode $Mode -Signers $Signers -Hive $Hive -SubKey $SubKey -TrustedSids $FullControlSids
	If($Problem) { throw "The trust anchor was written but is not as expected: $Problem." }
}

function Test-SelfXTrustAnchorState {
	# Reads the trust anchor back: the mode and the signers are the expected ones, the rights are not inherited and no identity
	# other than TrustedSids (SYSTEM, Administrators) may change the key (set a value, create a sub key or a link, delete, change
	# rights, take ownership). Rules are read as SIDs. Returns $null or the problem.
	param(
		[Parameter(Mandatory = $true)][string]$Mode,
		[string[]]$Signers = @(),
		[ValidateSet('LocalMachine', 'CurrentUser')][string]$Hive = 'LocalMachine',
		[string]$SubKey = 'SOFTWARE\SelfX\Trust',
		[string[]]$TrustedSids = @('S-1-5-18', 'S-1-5-32-544')
	)
	$Anchor = Get-SelfXTrustAnchor -Hive $Hive -SubKey $SubKey
	If($null -eq $Anchor) { return 'the key is missing' }
	If($Anchor.Mode -cne $Mode) { return "the mode is $($Anchor.Mode)" }
	If((@($Anchor.Signers) -join ',') -cne (@($Signers) -join ',')) { return 'the signers differ' }
	$Write = [System.Security.AccessControl.RegistryRights]'SetValue, CreateSubKey, CreateLink, Delete, ChangePermissions, TakeOwnership'
	$Base = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]$Hive, [Microsoft.Win32.RegistryView]::Registry64)
	Try
	{
		$Key = $Base.OpenSubKey($SubKey, $false)
		If($null -eq $Key) { return 'the key is missing' }
		Try
		{
			$Acl = $Key.GetAccessControl([System.Security.AccessControl.AccessControlSections]::Access)
			If(-not $Acl.AreAccessRulesProtected) { return 'the rights are inherited' }
			ForEach($Rule in $Acl.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]))
			{
				If($Rule.AccessControlType -ne 'Allow') { continue }
				If(-not ($Rule.RegistryRights -band $Write)) { continue }
				If($TrustedSids -contains $Rule.IdentityReference.Value) { continue }
				Return "the key can be changed by $($Rule.IdentityReference.Value)"
			}
		}
		Finally { $Key.Dispose() }
	}
	Finally { $Base.Dispose() }
	Return $null
}

function Test-SelfXDiagnosticsKeyState {
	# Reads the diagnostics key back with the rule of the service (IsKeyProtected in SelfXService.cs): the owner is one of TrustedSids, the
	# rights are not inherited, no identity other than TrustedSids has an Allow rule that may change the key (set a value, create a sub key
	# or a link, delete, change rights, take ownership, generic write or generic all; a rule that is only inherited further, such as the one
	# of CREATOR OWNER below HKLM\SOFTWARE, counts too), and the key holds no sub key and no value other than DebugUntilUtc. Rules and the
	# owner are read as SIDs. Returns $null or the problem.
	param(
		[ValidateSet('LocalMachine', 'CurrentUser')][string]$Hive = 'LocalMachine',
		[string]$SubKey = 'SOFTWARE\SelfX\Diagnostics',
		[string[]]$TrustedSids = @('S-1-5-18', 'S-1-5-32-544')
	)
	# SetValue, CreateSubKey, CreateLink, Delete, ChangePermissions, TakeOwnership, GENERIC_ALL (0x10000000), GENERIC_WRITE (0x40000000).
	$Write = [int][System.Security.AccessControl.RegistryRights]'SetValue, CreateSubKey, CreateLink, Delete, ChangePermissions, TakeOwnership'
	$Write = $Write -bor 0x10000000 -bor 0x40000000
	$Base = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]$Hive, [Microsoft.Win32.RegistryView]::Registry64)
	Try
	{
		$Key = $Base.OpenSubKey($SubKey, $false)
		If($null -eq $Key) { return 'the key is missing' }
		Try
		{
			$Acl = $Key.GetAccessControl([System.Security.AccessControl.AccessControlSections]'Access, Owner')
			$Owner = $Acl.GetOwner([System.Security.Principal.SecurityIdentifier])
			If(($null -eq $Owner) -or ($TrustedSids -notcontains $Owner.Value)) { return "the key is owned by $(If($Owner) { $Owner.Value } Else { 'an unknown identity' })" }
			If(-not $Acl.AreAccessRulesProtected) { return 'the rights are inherited' }
			ForEach($Rule in $Acl.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]))
			{
				If($Rule.AccessControlType -ne 'Allow') { continue }
				If(-not ([int]$Rule.RegistryRights -band $Write)) { continue }
				If($TrustedSids -contains $Rule.IdentityReference.Value) { continue }
				Return "the key can be changed by $($Rule.IdentityReference.Value)"
			}
			If(@($Key.GetSubKeyNames()).Count -gt 0) { return 'the key has a sub key' }
			ForEach($Name in @($Key.GetValueNames())) { If($Name -cne 'DebugUntilUtc') { return "the key holds the value '$Name'" } }
		}
		Finally { $Key.Dispose() }
	}
	Finally { $Base.Dispose() }
	Return $null
}

function Set-SelfXDiagnosticsKey {
	# R1: creates HKLM\SOFTWARE\SelfX\Diagnostics, the key of the debug mode that the service reads (64-bit view). Owner Administrators
	# (S-1-5-32-544); rights not inherited: SYSTEM (S-1-5-18) and Administrators full control, users (S-1-5-32-545) read. Every sub key and
	# every value except DebugUntilUtc is removed; a value DebugUntilUtc stays (an update during a search for an error), except when the
	# owner or the rights were unsafe or inherited: then another account could have written it, and the repair would give it a new last
	# write time, so it is deleted too (debug mode off). All accounts by SID. A key that already passes Test-SelfXDiagnosticsKeyState is not touched: setting the rights or deleting a value changes the last
	# write time of the key, from which the service counts the 72 hours, so a clean update leaves a running debug mode as it was. Afterwards
	# the key is read back (Test-SelfXDiagnosticsKeyState); a difference throws. Returns 'created', 'repaired' or 'unchanged'. Hive,
	# SubKey, OwnerSid and FullControlSids are parameters for the tests only.
	param(
		[ValidateSet('LocalMachine', 'CurrentUser')][string]$Hive = 'LocalMachine',
		[string]$SubKey = 'SOFTWARE\SelfX\Diagnostics',
		[string]$OwnerSid = 'S-1-5-32-544',
		[string[]]$FullControlSids = @('S-1-5-18', 'S-1-5-32-544')
	)
	$Before = Test-SelfXDiagnosticsKeyState -Hive $Hive -SubKey $SubKey -TrustedSids $FullControlSids
	If($null -eq $Before) { return 'unchanged' }
	$Security = New-Object System.Security.AccessControl.RegistrySecurity
	$Security.SetAccessRuleProtection($true, $false)
	$Security.SetOwner((New-Object System.Security.Principal.SecurityIdentifier($OwnerSid)))
	$Inherit = [System.Security.AccessControl.InheritanceFlags]::ContainerInherit
	$Propagate = [System.Security.AccessControl.PropagationFlags]::None
	$Allow = [System.Security.AccessControl.AccessControlType]::Allow
	ForEach($Sid in $FullControlSids)
	{
		$Security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($Sid)), [System.Security.AccessControl.RegistryRights]::FullControl, $Inherit, $Propagate, $Allow)))
	}
	$Security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-545')), [System.Security.AccessControl.RegistryRights]::ReadKey, $Inherit, $Propagate, $Allow)))
	$Base = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]$Hive, [Microsoft.Win32.RegistryView]::Registry64)
	Try
	{
		$Key = $Base.CreateSubKey($SubKey, [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree)
		If($null -eq $Key) { throw 'The diagnostics key could not be created.' }
		Try
		{
			$Key.SetAccessControl($Security)
			ForEach($Child in @($Key.GetSubKeyNames())) { $Key.DeleteSubKeyTree($Child, $false) }
			$KeepValue = ($Before -eq 'the key has a sub key') -or ($Before -like 'the key holds the value *')
			ForEach($Name in @($Key.GetValueNames())) { If(($Name -cne 'DebugUntilUtc') -or (-not $KeepValue)) { $Key.DeleteValue($Name, $false) } }
			$Key.Flush()
		}
		Finally { $Key.Dispose() }
	}
	Finally { $Base.Dispose() }
	$Problem = Test-SelfXDiagnosticsKeyState -Hive $Hive -SubKey $SubKey -TrustedSids $FullControlSids
	If($Problem) { throw "The diagnostics key was written but is not as expected: $Problem." }
	If($Before -eq 'the key is missing') { return 'created' }
	Return 'repaired'
}

function Test-SelfXServiceKeyState {
	# F9: reads the service key back with the rule of the service (IsKeyProtected in SelfXService.cs), as Test-SelfXDiagnosticsKeyState: the
	# owner is one of TrustedSids, the rights are not inherited, no identity other than TrustedSids has an Allow rule that may change the key,
	# and the key holds no sub key and no value other than PipeName and DataFolder (F34). Rules and the owner are read as SIDs. Returns $null or the problem.
	param(
		[ValidateSet('LocalMachine', 'CurrentUser')][string]$Hive = 'LocalMachine',
		[string]$SubKey = 'SOFTWARE\SelfX\Service',
		[string[]]$TrustedSids = @('S-1-5-18', 'S-1-5-32-544')
	)
	# SetValue, CreateSubKey, CreateLink, Delete, ChangePermissions, TakeOwnership, GENERIC_ALL (0x10000000), GENERIC_WRITE (0x40000000).
	$Write = [int][System.Security.AccessControl.RegistryRights]'SetValue, CreateSubKey, CreateLink, Delete, ChangePermissions, TakeOwnership'
	$Write = $Write -bor 0x10000000 -bor 0x40000000
	$Base = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]$Hive, [Microsoft.Win32.RegistryView]::Registry64)
	Try
	{
		$Key = $Base.OpenSubKey($SubKey, $false)
		If($null -eq $Key) { return 'the key is missing' }
		Try
		{
			$Acl = $Key.GetAccessControl([System.Security.AccessControl.AccessControlSections]'Access, Owner')
			$Owner = $Acl.GetOwner([System.Security.Principal.SecurityIdentifier])
			If(($null -eq $Owner) -or ($TrustedSids -notcontains $Owner.Value)) { return "the key is owned by $(If($Owner) { $Owner.Value } Else { 'an unknown identity' })" }
			If(-not $Acl.AreAccessRulesProtected) { return 'the rights are inherited' }
			ForEach($Rule in $Acl.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]))
			{
				If($Rule.AccessControlType -ne 'Allow') { continue }
				If(-not ([int]$Rule.RegistryRights -band $Write)) { continue }
				If($TrustedSids -contains $Rule.IdentityReference.Value) { continue }
				Return "the key can be changed by $($Rule.IdentityReference.Value)"
			}
			If(@($Key.GetSubKeyNames()).Count -gt 0) { return 'the key has a sub key' }
			ForEach($Name in @($Key.GetValueNames())) { If(($Name -cne 'PipeName') -and ($Name -cne 'DataFolder')) { return "the key holds the value '$Name'" } }
		}
		Finally { $Key.Dispose() }
	}
	Finally { $Base.Dispose() }
	Return $null
}

function New-SelfXFallbackDataName {
	# F34: SelfXService.<32 lower-case hexadecimal characters>, 128 bits of the cryptographic random number generator: a user cannot
	# create the folder in advance, because nobody knows the name before this run chooses it.
	$Bytes = New-Object byte[] 16
	$Generator = [System.Security.Cryptography.RandomNumberGenerator]::Create()
	Try { $Generator.GetBytes($Bytes) } Finally { $Generator.Dispose() }
	Return ('SelfXService.' + (($Bytes | ForEach-Object { $_.ToString('x2') }) -join ''))
}

function Publish-SelfXDataFolder {
	# F34: writes the name of a fallback data folder into the value DataFolder of HKLM\SOFTWARE\SelfX\Service after Set-SelfXServiceKey created or repaired
	# the key with its rights, or removes the value for the fixed name. Only these two forms are accepted. The value is read
	# back; a difference throws. Returns 'fixed name' or 'fallback, published'. Hive, SubKey, OwnerSid and FullControlSids are parameters for
	# the tests only.
	param(
		[Parameter(Mandatory = $true)][string]$DataFolder,
		[ValidateSet('LocalMachine', 'CurrentUser')][string]$Hive = 'LocalMachine',
		[string]$SubKey = 'SOFTWARE\SelfX\Service',
		[string]$OwnerSid = 'S-1-5-32-544',
		[string[]]$FullControlSids = @('S-1-5-18', 'S-1-5-32-544')
	)
	$Name = Split-Path -Leaf $DataFolder
	$Fallback = $Name -cmatch '\ASelfXService\.[0-9a-f]{32}\z'
	If(-not $Fallback -and ($Name -cne 'SelfXService')) { throw "'$Name' is not a name of the data folder." }
	$null = Set-SelfXServiceKey -Hive $Hive -SubKey $SubKey -OwnerSid $OwnerSid -FullControlSids $FullControlSids
	$Base = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]$Hive, [Microsoft.Win32.RegistryView]::Registry64)
	Try
	{
		$Key = $Base.OpenSubKey($SubKey, $true)
		If($null -eq $Key) { throw 'The service key could not be opened.' }
		Try
		{
			If($Fallback) { $Key.SetValue('DataFolder', $Name, [Microsoft.Win32.RegistryValueKind]::String) }
			Else { $Key.DeleteValue('DataFolder', $false) }
			$Key.Flush()
			$Written = $Key.GetValue('DataFolder', $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
		}
		Finally { $Key.Dispose() }
	}
	Finally { $Base.Dispose() }
	If($Fallback -and ("$Written" -cne $Name)) { throw 'The name of the data folder was not written.' }
	If(-not $Fallback -and ($null -ne $Written)) { throw 'The name of the data folder was not removed.' }
	$Problem = Test-SelfXServiceKeyState -Hive $Hive -SubKey $SubKey -TrustedSids $FullControlSids
	If($Problem) { throw "The service key is not as expected after the data folder was published: $Problem." }
	If($Fallback) { Return 'fallback, published' }
	Return 'fixed name'
}

function Set-SelfXServiceKey {
	# F9: creates HKLM\SOFTWARE\SelfX\Service (64-bit view), the key in which the service publishes the name of its pipe (value PipeName)
	# when another process holds the fixed name SelfX.Service; the window and the status icon read it only while it is protected. The
	# service never creates the key and writes into it only while it is protected. Owner Administrators (S-1-5-32-544); rights not
	# inherited: SYSTEM (S-1-5-18) and Administrators full control, users (S-1-5-32-545) read; all accounts by SID (the rights of the
	# trust anchor). A key that already passes Test-SelfXServiceKeyState is not touched. Any other key is deleted with everything in it
	# (another account could have written a value or still hold a handle that may write) and created again with its owner and rights in
	# one step; the service publishes its name again at its start. Afterwards the key is read back; a difference throws. Returns
	# 'created', 'repaired' or 'unchanged'. Hive, SubKey, OwnerSid and FullControlSids are parameters for the tests only.
	param(
		[ValidateSet('LocalMachine', 'CurrentUser')][string]$Hive = 'LocalMachine',
		[string]$SubKey = 'SOFTWARE\SelfX\Service',
		[string]$OwnerSid = 'S-1-5-32-544',
		[string[]]$FullControlSids = @('S-1-5-18', 'S-1-5-32-544')
	)
	$Before = Test-SelfXServiceKeyState -Hive $Hive -SubKey $SubKey -TrustedSids $FullControlSids
	If($null -eq $Before) { return 'unchanged' }
	$Security = New-Object System.Security.AccessControl.RegistrySecurity
	$Security.SetAccessRuleProtection($true, $false)
	$Security.SetOwner((New-Object System.Security.Principal.SecurityIdentifier($OwnerSid)))
	$Inherit = [System.Security.AccessControl.InheritanceFlags]::ContainerInherit
	$Propagate = [System.Security.AccessControl.PropagationFlags]::None
	$Allow = [System.Security.AccessControl.AccessControlType]::Allow
	ForEach($Sid in $FullControlSids)
	{
		$Security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier($Sid)), [System.Security.AccessControl.RegistryRights]::FullControl, $Inherit, $Propagate, $Allow)))
	}
	$Security.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule((New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-545')), [System.Security.AccessControl.RegistryRights]::ReadKey, $Inherit, $Propagate, $Allow)))
	$Base = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]$Hive, [Microsoft.Win32.RegistryView]::Registry64)
	Try
	{
		If($Before -ne 'the key is missing') { $Base.DeleteSubKeyTree($SubKey, $false) }
		$Key = $Base.CreateSubKey($SubKey, [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree, $Security)
		If($null -eq $Key) { throw 'The service key could not be created.' }
		Try { $Key.Flush() } Finally { $Key.Dispose() }
	}
	Finally { $Base.Dispose() }
	$Problem = Test-SelfXServiceKeyState -Hive $Hive -SubKey $SubKey -TrustedSids $FullControlSids
	If($Problem) { throw "The service key was written but is not as expected: $Problem." }
	If($Before -eq 'the key is missing') { return 'created' }
	Return 'repaired'
}

# ------------------------------------------------------------------------------------------------ mode -ConfigOnly
# A package of the assistant with only Install.ps1, Config and Detection.ps1 (not run, not installed) replaces the folder Config of an existing installation. The functions
# below are called by Invoke-SelfXConfigOnly (Test-InstallConfigOnly.ps1 takes them out of this file and runs them in a temporary folder).

function ConvertTo-SelfXCodeVersion {
	# A version for the comparison of -ConfigOnly: two to four numbers separated by dots (3.1.0). Anything else (letters, a suffix, a
	# sign, a number with more than five digits) gives $null, so an unclear version is never "new enough" (fail closed).
	param([string]$Text)
	If("$Text" -notmatch '^[0-9]{1,5}(\.[0-9]{1,5}){1,3}\z') { return $null }
	Try { Return [version]"$Text" } Catch { Return $null }
}

function Get-SelfXConfigMinCodeVersion {
	# MinCodeVersion of Config\SelfX.Config.json: the oldest code version that the configuration of the package is made for. A missing
	# or invalid value throws: the package is then no configuration package.
	param([Parameter(Mandatory = $true)][string]$Path)
	Try { $List = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json }
	Catch { throw 'Config\SelfX.Config.json is not valid JSON.' }
	$Text = If($List) { "$($List.MinCodeVersion)".Trim() } Else { '' }
	If($null -eq (ConvertTo-SelfXCodeVersion -Text $Text)) { throw 'Config\SelfX.Config.json has no valid MinCodeVersion: this is not a configuration package (build it with the assistant, option configuration package).' }
	Return $Text
}

function Test-SelfXConfigPackageLayout {
	# The package of -ConfigOnly holds Install.ps1, the folder Config and, optionally, the file Detection.ps1 (the package wizard keeps it
	# in the configuration package; it is neither run nor installed: only Config is copied) and the folder Licenses (the licence texts of
	# SelfX and of the third-party code that the package wizard puts into the configuration package; only files with the fixed names
	# below, no sub folder; they are neither run nor installed), and nothing else, and no link anywhere. A full package (App, Bin,
	# Service, Uninstall.ps1) is refused: it would silently leave the code of the device unchanged. Throws; nothing is changed.
	param([Parameter(Mandatory = $true)][string]$PackageFolder)
	# The names of the licence texts ($script:SelfXLicenseFileNames in tools\SelfXPackage.Common.ps1; Test-SelfXPackageWizard.ps1 compares both lists).
	$LicenceNames = @(
		'LICENSE.md', 'NOTICE.en.md', 'NOTICE.md', 'THIRD-PARTY-NOTICES.txt', 'System.Diagnostics.EventLog.LICENSE.txt',
		'System.ServiceProcess.ServiceController.LICENSE.txt', 'dotnet-runtime.LICENSE.TXT', 'dotnet-runtime.THIRD-PARTY-NOTICES.TXT', 'dotnet-library.LICENSE.txt'
	)
	$Root = (Get-Item -LiteralPath $PackageFolder -Force).FullName.TrimEnd('\')
	ForEach($Item in @(Get-ChildItem -LiteralPath $Root -Recurse -Force))
	{
		If($Item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "-ConfigOnly: the package contains a link ($($Item.FullName.Substring($Root.Length + 1))). Nothing was changed." }
	}
	ForEach($Item in @(Get-ChildItem -LiteralPath $Root -Force))
	{
		If(($Item.Name -ieq 'Install.ps1') -and -not $Item.PSIsContainer) { continue }
		If(($Item.Name -ieq 'Config') -and $Item.PSIsContainer) { continue }
		If(($Item.Name -ieq 'Detection.ps1') -and -not $Item.PSIsContainer) { continue }
		If(($Item.Name -ieq 'Licenses') -and $Item.PSIsContainer)
		{
			ForEach($Licence in @(Get-ChildItem -LiteralPath $Item.FullName -Force))
			{
				If($Licence.PSIsContainer -or ($LicenceNames -notcontains $Licence.Name)) { throw "-ConfigOnly: the folder Licenses of the package holds the unexpected entry '$($Licence.Name)' (only the licence texts of SelfX are allowed). Nothing was changed." }
			}
			continue
		}
		If(@('App', 'Bin', 'Service', 'Uninstall.ps1') -contains $Item.Name) { throw "-ConfigOnly: the package holds '$($Item.Name)': it is a full package. Install it without -ConfigOnly. Nothing was changed." }
		throw "-ConfigOnly: the package holds the unexpected entry '$($Item.Name)' (only Install.ps1, Detection.ps1, Config and Licenses are allowed). Nothing was changed."
	}
	If(-not (Test-Path -LiteralPath (Join-Path $Root 'Config') -PathType Container)) { throw '-ConfigOnly: the folder Config is missing in the package. Nothing was changed.' }
}

function Test-SelfXConfigFolder {
	# One folder of configuration against its list Config\SelfX.Config.json (the list is inside the folder): every listed name is allowed
	# in this list (placement rule), exists with the listed SHA256, is listed once; nothing in the folder is unlisted; no link; Tool_Config.xml
	# is listed. With -SignedPackage the catalog SelfX.Config.cat may be in the folder and is not counted (its signature is checked by
	# Test-SelfXConfigPackageSignatures); without the switch it is an unlisted file. Where names the place in the messages. Throws at
	# the first difference. Returns the number of listed files.
	param(
		[Parameter(Mandatory = $true)][string]$Folder,
		[Parameter(Mandatory = $true)][string]$Where,
		[switch]$SignedPackage
	)
	$Root = [IO.Path]::GetFullPath($Folder).TrimEnd('\')
	$FolderItem = Get-Item -LiteralPath $Root -Force -ErrorAction SilentlyContinue
	If(-not $FolderItem -or -not $FolderItem.PSIsContainer) { throw "The folder Config is missing in $Where." }
	If($FolderItem.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "The folder Config in $Where is a link." }
	$ListPath = Join-Path $Root 'SelfX.Config.json'
	If(-not (Test-Path -LiteralPath $ListPath -PathType Leaf)) { throw "Config\SelfX.Config.json is missing in $Where." }
	If($SignedPackage -and -not (Test-Path -LiteralPath (Join-Path $Root 'SelfX.Config.cat') -PathType Leaf)) { throw "Config\SelfX.Config.cat is missing in $Where." }
	$Listed = @{}
	$Count = 0
	ForEach($Entry in @(Read-SelfXFileList -Path $ListPath -ListName 'SelfX.Config.json' -Where $Where))
	{
		$Key = $Entry.Name.ToLowerInvariant()
		If($Listed.ContainsKey($Key)) { throw "$($Entry.Name) is listed twice in SelfX.Config.json." }
		$File = [IO.Path]::GetFullPath((Join-Path $Root $Entry.Name.Replace('/', '\')))
		If(-not $File.StartsWith($Root + '\', [StringComparison]::OrdinalIgnoreCase)) { throw "$($Entry.Name) points outside the folder Config." }
		If(-not (Test-Path -LiteralPath $File -PathType Leaf)) { throw "$($Entry.Name) is listed in SelfX.Config.json but missing in $Where." }
		If((Get-SelfXFileSha256 -LiteralPath $File) -ne $Entry.Hash) { throw "$($Entry.Name) does not match its SHA256 in SelfX.Config.json ($Where)." }
		$Listed[$Key] = $true
		$Count++
	}
	ForEach($Child in @(Get-ChildItem -LiteralPath $Root -Recurse -Force))
	{
		$Relative = $Child.FullName.Substring($Root.Length + 1).Replace('\', '/')
		If($Child.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Config/$Relative in $Where is a link." }
		If($Child.PSIsContainer -or ($Relative -ceq 'SelfX.Config.json')) { continue }
		If($Relative -ieq 'SelfX.Config.cat')
		{
			If($SignedPackage) { continue }
			throw "Config\SelfX.Config.cat is present in $Where but the trust mode of the device is Hash: a signed package needs a device in the mode Signature."
		}
		If(-not $Listed.ContainsKey($Relative.ToLowerInvariant())) { throw "Config/$Relative in $Where is not listed in SelfX.Config.json." }
	}
	If(-not $Listed.ContainsKey('tool_config.xml')) { throw "Tool_Config.xml is not listed in SelfX.Config.json ($Where)." }
	Return $Count
}

function Test-SelfXConfigPackageSignatures {
	# Trust mode Signature of -ConfigOnly: Install.ps1 and every script of the package carry a signature with the status Valid of an
	# allowed signer (the signers of the anchor on the device, never a list from the package or the command line; Detection.ps1 at the
	# top is the exception of Test-SelfXUnsignedPackageFile: it is neither run nor installed), and
	# Config\SelfX.Config.cat is signed by one of them and matches the folder Config. Throws at the first failed part. Returns the number
	# of checked files and the SHA256 of the list and of the catalog as they were checked (the copy is compared with them).
	param(
		[Parameter(Mandatory = $true)][string]$PackageFolder,
		[Parameter(Mandatory = $true)][string[]]$AllowedThumbprint
	)
	$Allowed = @(ConvertTo-SelfXTrustedSignerList -TrustedSigner $AllowedThumbprint)
	$Root = (Get-Item -LiteralPath $PackageFolder -Force).FullName.TrimEnd('\')
	$Items = @(Get-ChildItem -LiteralPath $Root -Recurse -Force)
	ForEach($Item in $Items)
	{
		If($Item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Trust mode Signature: the package contains a link ($($Item.FullName.Substring($Root.Length + 1))). Nothing was changed." }
	}
	$SignedTypes = @('.exe', '.dll', '.ps1', '.psm1', '.psd1')
	$Count = 0
	$Problems = New-Object System.Collections.Generic.List[string]
	ForEach($Item in $Items)
	{
		If($Item.PSIsContainer -or ($SignedTypes -notcontains $Item.Extension.ToLowerInvariant())) { continue }
		If(Test-SelfXUnsignedPackageFile -RelativePath $Item.FullName.Substring($Root.Length + 1)) { continue }
		$Count++
		$Reason = Test-SelfXFileSignature -Path $Item.FullName -AllowedThumbprint $Allowed
		If($Reason -ne 'Ok') { $Problems.Add("$($Item.FullName.Substring($Root.Length + 1)) ($Reason)") }
	}
	If($Count -eq 0) { throw 'Trust mode Signature: the package contains no script. Nothing was changed.' }
	If($Problems.Count -gt 0)
	{
		$Shown = @($Problems | Select-Object -First 10) -join ', '
		$More = $(If($Problems.Count -gt 10) { " and $($Problems.Count - 10) more" } Else { '' })
		throw "Trust mode Signature: $($Problems.Count) of $Count scripts of the package have no valid signature of a signer of this device: $Shown$More. Nothing was changed."
	}
	$ConfigSource = Join-Path $Root 'Config'
	$Result = Test-SelfXPackageCatalog -CatalogPath (Join-Path $ConfigSource 'SelfX.Config.cat') -Folder $ConfigSource -AllowedThumbprint $Allowed
	If($Result -ne 'Ok') { throw "Trust mode Signature: Config\SelfX.Config.cat is not a valid signed catalog of the folder Config: $Result. Nothing was changed." }
	Return [pscustomobject]@{
		Files             = $Count
		ConfigListHash    = (Get-SelfXFileSha256 -LiteralPath (Join-Path $ConfigSource 'SelfX.Config.json'))
		ConfigCatalogHash = (Get-SelfXFileSha256 -LiteralPath (Join-Path $ConfigSource 'SelfX.Config.cat'))
	}
}

function Test-SelfXConfigListsMatch {
	# Trust mode Signature: the list and the catalog in this copy of Config are byte for byte the ones that were checked in the package
	# (a change between the check and the copy is found). Throws on a difference.
	param([Parameter(Mandatory = $true)][string]$Folder, [Parameter(Mandatory = $true)]$Verified, [Parameter(Mandatory = $true)][string]$Where)
	ForEach($Item in @(@{ Name = 'SelfX.Config.json'; Hash = "$($Verified.ConfigListHash)" }, @{ Name = 'SelfX.Config.cat'; Hash = "$($Verified.ConfigCatalogHash)" }))
	{
		If($Item.Hash -notmatch '^[0-9A-Fa-f]{64}\z') { throw "The checked SHA256 of $($Item.Name) is missing." }
		$Path = Join-Path $Folder $Item.Name
		If(-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "Config\$($Item.Name) is missing in $Where." }
		If((Get-SelfXFileSha256 -LiteralPath $Path) -ne $Item.Hash) { throw "Config\$($Item.Name) in $Where is not the file that was checked in the signed package (changed between check and copy)." }
	}
}

function Read-SelfXXmlFile {
	# Reads an XML file without DTD and without external resources (a DTD or an external entity is an error: fail closed). The file is opened
	# with a time limit (Open-SelfXFileLimited): Tool_Config.xml of an installation without a private copy can be held by a user.
	param([Parameter(Mandatory = $true)][string]$Path)
	$Document = New-Object System.Xml.XmlDocument
	$Document.XmlResolver = $null
	$Settings = New-Object System.Xml.XmlReaderSettings
	$Settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
	$Settings.XmlResolver = $null
	$Stream = Open-SelfXFileLimited -Path $Path
	Try
	{
		$Reader = [System.Xml.XmlReader]::Create($Stream, $Settings)
		Try { $Document.Load($Reader) } Finally { $Reader.Dispose() }
	}
	Finally { $Stream.Dispose() }
	Return $Document
}

function Get-SelfXInstallTimeSettings {
	# The settings of Tool_Config.xml that only Install.ps1 applies (shortcuts, the status icon entry, the icon of the shortcuts, the
	# privileges of the service), as the values Install.ps1 works with (a missing or invalid value gives the same result as in
	# Install.ps1). Returns an ordered table. Throws when the file has no element GUI_Config.
	param([Parameter(Mandatory = $true)][System.Xml.XmlDocument]$ToolConfig)
	$Gui = $ToolConfig.GUI_Config
	If($null -eq $Gui) { throw 'Tool_Config.xml has no element GUI_Config.' }
	$Privileges = "$($Gui.Service_Privileges)".Trim()
	If($Privileges -notin @('Restricted', 'Default')) { $Privileges = 'Restricted' }
	Return [ordered]@{
		Shortcut_Name      = "$($Gui.Shortcut_Name)".Trim()
		Shortcut_Desktop   = [bool]("$($Gui.Shortcut_Desktop)" -eq 'True')
		Shortcut_StartMenu = [bool]("$($Gui.Shortcut_StartMenu)" -eq 'True')
		Brand_Icon         = "$($Gui.Brand_Icon)".Trim()
		Show_Tray_Icon     = [bool]("$($Gui.Show_Tray_Icon)".Trim() -ne 'False')
		TerminalServer_Tray = [bool]("$($Gui.TerminalServer_Tray)".Trim() -ieq 'On')
		Service_Privileges = $Privileges
	}
}

function Compare-SelfXInstallTimeSettings {
	# Names of the install-time settings that differ between the installed Tool_Config.xml and the one of the package (empty = equal).
	param([Parameter(Mandatory = $true)][string]$InstalledFile, [Parameter(Mandatory = $true)][string]$PackageFile)
	$Installed = Get-SelfXInstallTimeSettings -ToolConfig (Read-SelfXXmlFile -Path $InstalledFile)
	$Package = Get-SelfXInstallTimeSettings -ToolConfig (Read-SelfXXmlFile -Path $PackageFile)
	$Different = New-Object System.Collections.Generic.List[string]
	ForEach($Name in @($Installed.Keys)) { If("$($Installed[$Name])" -cne "$($Package[$Name])") { $Different.Add($Name) } }
	Return $Different.ToArray()
}

function Get-SelfXInstalledDeleteHelper {
	# The delete helper for the work folders: SelfXService.exe of the installation, used only when its SHA256 is the one in the installed
	# App\SelfX.Code.json (otherwise nothing is deleted by it: fail closed). Returns the path.
	# F24: the private copy System\App first (only SYSTEM and administrators can open it). Every user can read App\SelfX.Code.json and
	# hold an oplock on it; the read would then wait without end while this run holds the install lock. An installation without the
	# private copy (before 3.1.3) uses App as before.
	param([Parameter(Mandatory = $true)][string]$InstallFolder)
	$Rel = 'System\App'
	If(-not (Test-Path -LiteralPath (Join-Path (Join-Path $InstallFolder $Rel) 'SelfX.Code.json') -PathType Leaf)) { $Rel = 'App' }
	$App = Join-Path $InstallFolder $Rel
	$Exe = Join-Path $App 'SelfXService.exe'
	$ListPath = Join-Path $App 'SelfX.Code.json'
	If(-not (Test-Path -LiteralPath $Exe -PathType Leaf) -or -not (Test-Path -LiteralPath $ListPath -PathType Leaf)) { throw "The installation is incomplete ($Rel\SelfXService.exe or $Rel\SelfX.Code.json is missing). Install the full package first. Nothing was changed." }
	$Entry = @(Read-SelfXFileList -Path $ListPath -ListName 'SelfX.Code.json' -Where 'the installation folder' | Where-Object { $_.Name -ceq 'SelfXService.exe' })
	If($Entry.Count -ne 1) { throw "$Rel\SelfX.Code.json does not list SelfXService.exe. Nothing was changed." }
	If((Get-SelfXFileSha256 -LiteralPath $Exe) -ne $Entry[0].Hash) { throw "$Rel\SelfXService.exe does not match $Rel\SelfX.Code.json: it is not used to delete folders. Install the full package again. Nothing was changed." }
	Return $Exe
}

function Set-SelfXInstallFolderRights {
	# Rights of the install folder, which App and Config inherit: SYSTEM and administrators full control, users read and execute, not
	# inherited from Program Files, by SID. /grant:r replaces only the rules of these three identities: a rule of another identity
	# that was added later (other software, a script, a policy) would stay, and the service starts nothing while normal users may
	# change the installation. So the install folder, App and Config first get their inherited rights back (/reset), each folder on
	# its own: /reset /T would follow a junction below them and reset rights outside the install folder as SYSTEM. The files and
	# folders below App and Config were copied new and inherit. Every step is checked; a failure stops the installation.
	param([Parameter(Mandatory = $true)][string]$InstallFolder)
	ForEach($Folder in @($InstallFolder, (Join-Path $InstallFolder 'App'), (Join-Path $InstallFolder 'Config')))
	{
		& (Join-Path ([Environment]::SystemDirectory) 'icacls.exe') $Folder /reset /Q | Out-Null
		If($LASTEXITCODE -ne 0) { throw "icacls /reset failed for '$Folder' (exit code $LASTEXITCODE)." }
	}
	& (Join-Path ([Environment]::SystemDirectory) 'icacls.exe') $InstallFolder /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' | Out-Null
	If($LASTEXITCODE -ne 0) { throw "icacls failed for '$InstallFolder' (exit code $LASTEXITCODE)." }
}

function Initialize-SelfXUserLogFolder {
	# Logs\Users: owner Administrators; users may only create their own folder (CREATOR OWNER = full control on it); they cannot list the
	# folder or read the folders of other users. By SID. A failure stops the installation (before, the folder kept the rights of Logs and
	# the installation reported success).
	param([Parameter(Mandatory = $true)][string]$Path)
	& (Join-Path ([Environment]::SystemDirectory) 'icacls.exe') $Path /setowner '*S-1-5-32-544' | Out-Null
	If($LASTEXITCODE -ne 0) { throw "icacls /setowner failed for '$Path' (exit code $LASTEXITCODE)." }
	& (Join-Path ([Environment]::SystemDirectory) 'icacls.exe') $Path /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-32-545:(AD,X,RA)' '*S-1-3-0:(OI)(CI)(IO)F' | Out-Null
	If($LASTEXITCODE -ne 0) { throw "icacls failed for '$Path' (exit code $LASTEXITCODE)." }
}

function Reset-SelfXConfigFolderRights {
	# After a folder has been moved: its rights are the inherited ones of the new place again (Config in the install folder, exactly as after a
	# full installation; App and Config of before in the private work folder of an update). Only the folder itself (no /T, no /C): /T would follow a junction below it
	# and reset rights outside the install folder as SYSTEM; the files and folders below inherit from it (Set-SelfXInstallFolderRights does
	# the same for App and Config).
	param([Parameter(Mandatory = $true)][string]$Path)
	& (Join-Path ([Environment]::SystemDirectory) 'icacls.exe') $Path /reset /Q | Out-Null
	If($LASTEXITCODE -ne 0) { throw "icacls /reset failed for '$Path' (exit code $LASTEXITCODE)." }
}

function Test-SelfXFolderInUse {
	# R6b-R8: true when the rename of a folder failed because a file in it is open or the access was refused, so that a new try can work:
	# UnauthorizedAccessException, or an IOException with the Win32 code 5 (access denied; [IO.Directory]::Move gives it for a folder with an
	# open file), 32 (sharing violation) or 33 (lock violation). A missing folder (DirectoryNotFoundException), a target that exists (183)
	# and every other failure are not in use.
	param([Exception]$Exception)
	While(($Exception -is [System.Management.Automation.MethodInvocationException]) -and $Exception.InnerException) { $Exception = $Exception.InnerException }
	If($Exception -is [UnauthorizedAccessException]) { return $true }
	If(($Exception -is [IO.DirectoryNotFoundException]) -or ($Exception -is [IO.FileNotFoundException])) { return $false }
	If($Exception -is [IO.IOException]) { return (@(5, 32, 33) -contains ($Exception.HResult -band 0xFFFF)) }
	return $false
}

function Move-SelfXFolderWithRetry {
	# Renames a folder. A folder that holds a file which is open (a script of a running action) cannot be renamed: the rename is tried
	# again (Attempts x DelaySeconds), then it throws and nothing has moved.
	param(
		[Parameter(Mandatory = $true)][string]$From,
		[Parameter(Mandatory = $true)][string]$To,
		[int]$Attempts = 10,
		[int]$DelaySeconds = 2
	)
	For($Attempt = 1; $Attempt -le $Attempts; $Attempt++)
	{
		Try { [IO.Directory]::Move($From, $To); return }
		Catch
		{
			If($Attempt -ge $Attempts)
			{
				# R6b-R8: transient (1618) only when a file in the folder is open or the access is refused; a missing folder, a target that
				# exists and every other failure stay permanent (1). Every failure is tried again above.
				If(Test-SelfXFolderInUse -Exception $_.Exception) { Register-SelfXTransientFailure }
				throw "The folder '$From' is in use and cannot be exchanged (a SelfX action may be running), or it cannot be moved: $($_.Exception.Message)"
			}
			Start-Sleep -Seconds $DelaySeconds
		}
	}
}

function Restore-SelfXInterruptedConfig {
	# A run that stopped between the two renames leaves no Config and the old one in InstallFolder.ConfigOld: it is put back (the
	# installation works again) before anything else is looked at. -Private: the same for the private copy System\Config and
	# InstallFolder.SystemConfigOld (only while the folder System is there).
	param([Parameter(Mandatory = $true)][string]$InstallFolder, [int]$Attempts = 10, [int]$DelaySeconds = 2, [switch]$Private)
	$Root = [IO.Path]::GetFullPath($InstallFolder).TrimEnd('\')
	$Config = $(If($Private) { Join-Path $Root 'System\Config' } Else { Join-Path $Root 'Config' })
	$Old = $Root + $(If($Private) { '.SystemConfigOld' } Else { '.ConfigOld' })
	If($Private -and -not (Test-Path -LiteralPath (Join-Path $Root 'System') -PathType Container)) { return }
	If(-not (Test-Path -LiteralPath $Config) -and (Test-Path -LiteralPath $Old))
	{
		Move-SelfXFolderWithRetry -From $Old -To $Config -Attempts $Attempts -DelaySeconds $DelaySeconds
		Write-Host $(If($Private) { 'The private copy of the configuration of an interrupted update was put back.' } Else { 'The configuration of an interrupted update was put back.' })
	}
}

function Install-SelfXConfigFolder {
	# Exchanges the folder Config of the installation for the one of the package, with these steps (each before the next):
	#  1. The work folders next to the install folder are cleaned: InstallFolder.ConfigStage, InstallFolder.ConfigOld (left over from an
	#     interrupted run; when Config is missing and ConfigOld exists, ConfigOld is put back first).
	#  2. The package folder is copied into InstallFolder.ConfigStage (only SYSTEM and administrators can open it) and checked there against its
	#     list (and in the mode Signature against the checked list and catalog). A difference stops here; Config is untouched.
	#  3. Config is renamed to ConfigOld, ConfigStage to Config (two renames, the only moment without a complete Config), Config is checked
	#     again while users still have no right on it, and its rights are reset to the inherited ones. Any error puts ConfigOld back as Config.
	#  4. ConfigOld is deleted (link-safe, by the helper of the installation).
	# The work folders are next to the install folder, not in it: Install.ps1 refuses an install folder with more than App, Config and
	# System. Returns the number of files of the new Config.
	# F15/F16/F24, -Private: the same steps for the private copy System\Config that the service reads (work folders
	# InstallFolder.SystemConfigStage and .SystemConfigOld). The folder System must be there and private (Test-SelfXPrivateTree) or nothing
	# is changed; the package folder Config is written into the stage with the rights of the private copy from the first moment
	# (Copy-SelfXPrivateTree: every folder and file is created with them), checked there and after the renames also for its rights; the
	# rights are not reset (they are not inherited). FullControlSids is a parameter for the tests only.
	param(
		[Parameter(Mandatory = $true)][string]$PackageFolder,
		[Parameter(Mandatory = $true)][string]$InstallFolder,
		[Parameter(Mandatory = $true)][string]$SafeDeleteExe,
		[switch]$SignedPackage,
		$Verified,
		[int]$Attempts = 10,
		[int]$DelaySeconds = 2,
		[switch]$Private,
		[string[]]$FullControlSids = @('S-1-5-18', 'S-1-5-32-544')
	)
	$Root = [IO.Path]::GetFullPath($InstallFolder).TrimEnd('\')
	$Config = $(If($Private) { Join-Path $Root 'System\Config' } Else { Join-Path $Root 'Config' })
	$Stage = $Root + $(If($Private) { '.SystemConfigStage' } Else { '.ConfigStage' })
	$Old = $Root + $(If($Private) { '.SystemConfigOld' } Else { '.ConfigOld' })
	$Shown = $(If($Private) { 'System\Config' } Else { 'Config' })
	# 1. left over from an interrupted run
	Restore-SelfXInterruptedConfig -InstallFolder $Root -Attempts $Attempts -DelaySeconds $DelaySeconds -Private:$Private
	If($Private)
	{
		$SystemItem = Get-Item -LiteralPath (Join-Path $Root 'System') -Force -ErrorAction SilentlyContinue
		If(-not $SystemItem -or -not $SystemItem.PSIsContainer -or ($SystemItem.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'The private copy System of the installation is missing or a link (an installation of an older version). Install the full package. Nothing was changed.' }
		$Problem = Test-SelfXPrivateTree -Path $SystemItem.FullName -TrustedSids $FullControlSids
		If($Problem) { throw "The private copy System of the installation is not private ($Problem). Install the full package. Nothing was changed." }
	}
	$ConfigItem = Get-Item -LiteralPath $Config -Force -ErrorAction SilentlyContinue
	If(-not $ConfigItem -or -not $ConfigItem.PSIsContainer -or ($ConfigItem.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "The folder $Shown of the installation is missing or a link. Install the full package. Nothing was changed." }
	ForEach($Left in @($Stage, $Old))
	{
		If(Test-Path -LiteralPath $Left) { Invoke-SelfXSafeDelete -Exe $SafeDeleteExe -Arguments @("/removetree:$Left") }
		If(Test-Path -LiteralPath $Left) { throw "The work folder '$Left' could not be removed. Nothing was changed." }
	}
	$Succeeded = $false
	Try
	{
		# 2. copy and check next to the install folder
		If($Private)
		{
			$null = Copy-SelfXPrivateTree -From (Join-Path $PackageFolder 'Config') -To $Stage -FullControlSids $FullControlSids
			$Problem = Test-SelfXPrivateTree -Path $Stage -TrustedSids $FullControlSids
			If($Problem) { throw "The private copy of the configuration is not private after it was written: $Problem." }
		}
		Else
		{
			New-SelfXPrivateFolder -Path $Stage -FullControlSids $FullControlSids
			Copy-Item -Path (Join-Path (Join-Path $PackageFolder 'Config') '*') -Destination $Stage -Recurse -Force
		}
		$Count = Test-SelfXConfigFolder -Folder $Stage -Where 'the copy of the package' -SignedPackage:$SignedPackage
		If($SignedPackage) { Test-SelfXConfigListsMatch -Folder $Stage -Verified $Verified -Where 'the copy of the package' }
		# 3. exchange
		Move-SelfXFolderWithRetry -From $Config -To $Old -Attempts $Attempts -DelaySeconds $DelaySeconds
		Try
		{
			[IO.Directory]::Move($Stage, $Config)
			If($Private)
			{
				$Problem = Test-SelfXPrivateTree -Path (Join-Path $Root 'System') -TrustedSids $FullControlSids
				If($Problem) { throw "The private copy System is not private after the exchange: $Problem." }
			}
			$null = Test-SelfXConfigFolder -Folder $Config -Where 'the installation folder' -SignedPackage:$SignedPackage
			If($SignedPackage) { Test-SelfXConfigListsMatch -Folder $Config -Verified $Verified -Where 'the installation folder' }
			If(-not $Private) { Reset-SelfXConfigFolderRights -Path $Config }
		}
		Catch
		{
			$Failure = $_
			# The old folder goes back; a new Config that is already in place is moved out of the way first.
			Try
			{
				If(Test-Path -LiteralPath $Config) { [IO.Directory]::Move($Config, $Stage + '.Failed') }
				[IO.Directory]::Move($Old, $Config)
			}
			Catch { throw "The new configuration was refused ($($Failure.Exception.Message)) and the old one could not be put back ($($_.Exception.Message)). The old configuration is in '$Old'; run the package again to put it back." }
			throw $Failure
		}
		$Succeeded = $true
		Return $Count
	}
	Finally
	{
		ForEach($Leftover in @($Stage, ($Stage + '.Failed')))
		{
			If(Test-Path -LiteralPath $Leftover) { Try { Invoke-SelfXSafeDelete -Exe $SafeDeleteExe -Arguments @("/removetree:$Leftover") } Catch { Write-Warning "The work folder '$Leftover' could not be removed: $($_.Exception.Message)" } }
		}
		If($Succeeded -and (Test-Path -LiteralPath $Old)) { Try { Invoke-SelfXSafeDelete -Exe $SafeDeleteExe -Arguments @("/removetree:$Old") } Catch { Write-Warning "The work folder '$Old' could not be removed: $($_.Exception.Message)" } }
	}
}

function Invoke-SelfXConfigOnly {
	# The whole mode -ConfigOnly after the anchor was read. Anchor: the object of Get-SelfXTrustAnchor (Mode Hash or Signature and
	# Signers), already checked for safe rights by the caller. All checks come before the first change:
	#  - the package is Install.ps1 + Config (+ Detection.ps1 and the licence texts in Licenses); mode Signature: the signatures (signers of the anchor); mode Hash: no catalog;
	#  - Config\SelfX.Config.json lists exactly the files of Config;
	#  - F15/F16/F24: the private copy System of the installation is there and private (an installation of an older version has none);
	#  - MinCodeVersion is not newer than the installed code (System\App\SelfX.Code.json);
	#  - the install-time settings of Tool_Config.xml are the installed ones (System\Config\Tool_Config.xml).
	# Then Install-SelfXConfigFolder for Config (the users' copy) and then with -Private for System\Config (the copy that the service
	# reads). Config goes first: a file of it that a user holds open stops the run before anything was changed, while nobody but SYSTEM
	# and the administrators can open System\Config. Throws with a plain text; returns an object with Version, MinCodeVersion, Files and
	# Mode. PrivateSids is a parameter for the tests only.
	param(
		[Parameter(Mandatory = $true)][string]$PackageFolder,
		[Parameter(Mandatory = $true)][string]$InstallFolder,
		$Anchor,
		[int]$Attempts = 10,
		[int]$DelaySeconds = 2,
		[string[]]$PrivateSids = @('S-1-5-18', 'S-1-5-32-544')
	)
	If($null -eq $Anchor) { throw '-ConfigOnly needs an installed SelfX with a trust anchor (HKLM\SOFTWARE\SelfX\Trust). Install the full package first. Nothing was changed.' }
	# R3: an update that stopped in the middle is finished or undone only by the full package.
	$UpdateWork = Get-SelfXUpdateWorkFolder -InstallFolder $InstallFolder
	If((Test-Path -LiteralPath $UpdateWork.Old) -and -not (Test-Path -LiteralPath $UpdateWork.Done)) { throw 'An update of SelfX did not finish on this device. Install the full package first. Nothing was changed.' }
	Restore-SelfXInterruptedConfig -InstallFolder $InstallFolder -Attempts $Attempts -DelaySeconds $DelaySeconds
	Restore-SelfXInterruptedConfig -InstallFolder $InstallFolder -Attempts $Attempts -DelaySeconds $DelaySeconds -Private
	$SignedPackage = ($Anchor.Mode -ceq 'Signature')
	If(-not $SignedPackage -and ($Anchor.Mode -cne 'Hash')) { throw 'The trust anchor of the device has no valid mode. Install the full package again. Nothing was changed.' }
	Test-SelfXConfigPackageLayout -PackageFolder $PackageFolder
	$Verified = $null
	If($SignedPackage)
	{
		$Allowed = @(ConvertTo-SelfXTrustedSignerList -TrustedSigner @($Anchor.Signers))
		$Verified = Test-SelfXConfigPackageSignatures -PackageFolder $PackageFolder -AllowedThumbprint $Allowed
		Write-Host "Trust mode Signature: $($Verified.Files) scripts are signed by a signer of this device; Config\SelfX.Config.cat is signed and matches the package. Signers of the device: $($Allowed -join ', ')."
	}
	Else { Write-Host 'Trust mode Hash (the mode of this device).' }
	$PackageConfig = Join-Path $PackageFolder 'Config'
	$Checked = Test-SelfXConfigFolder -Folder $PackageConfig -Where 'the package' -SignedPackage:$SignedPackage
	Write-Host "Package files checked against Config\SelfX.Config.json ($Checked files)."
	$Minimum = Get-SelfXConfigMinCodeVersion -Path (Join-Path $PackageConfig 'SelfX.Config.json')
	# The version and the settings of the installation are read from its private copy, which users cannot open and so cannot hold.
	$PrivateProblem = Test-SelfXPrivateTree -Path (Join-Path $InstallFolder 'System') -TrustedSids $PrivateSids
	If($PrivateProblem) { throw "The private copy System of the installation cannot be used ($PrivateProblem). Install the full package first. Nothing was changed." }
	$InstalledSystem = Join-Path $InstallFolder 'System'
	$Installed = Get-SelfXPackageToolVersion -PackageFolder $InstalledSystem
	$InstalledVersion = ConvertTo-SelfXCodeVersion -Text $Installed
	If($null -eq $InstalledVersion) { throw "The installed code version '$Installed' cannot be compared. Install the full package. Nothing was changed." }
	If($InstalledVersion -lt (ConvertTo-SelfXCodeVersion -Text $Minimum)) { throw "This configuration needs code version $Minimum or newer; installed is $Installed. Install the full package first. Nothing was changed." }
	$InstalledToolConfig = Join-Path $InstalledSystem 'Config\Tool_Config.xml'
	If(-not (Test-Path -LiteralPath $InstalledToolConfig -PathType Leaf)) { throw 'The installation has no System\Config\Tool_Config.xml. Install the full package. Nothing was changed.' }
	$Different = @(Compare-SelfXInstallTimeSettings -InstalledFile $InstalledToolConfig -PackageFile (Join-Path $PackageConfig 'Tool_Config.xml'))
	If($Different.Count -gt 0) { throw "These settings are applied only by the full package, and the package changes them: $($Different -join ', '). Build and install the full package, or keep them as they are. Nothing was changed." }
	$Helper = Get-SelfXInstalledDeleteHelper -InstallFolder $InstallFolder
	Write-Host "Installed code version $Installed, the configuration needs $Minimum or newer."
	$Files = Install-SelfXConfigFolder -PackageFolder $PackageFolder -InstallFolder $InstallFolder -SafeDeleteExe $Helper -SignedPackage:$SignedPackage -Verified $Verified -Attempts $Attempts -DelaySeconds $DelaySeconds -FullControlSids $PrivateSids
	Try { $null = Install-SelfXConfigFolder -PackageFolder $PackageFolder -InstallFolder $InstallFolder -SafeDeleteExe $Helper -SignedPackage:$SignedPackage -Verified $Verified -Attempts $Attempts -DelaySeconds $DelaySeconds -Private -FullControlSids $PrivateSids }
	Catch { throw "The configuration of the window was replaced, but its private copy for the service (System\Config) was not: $($_.Exception.Message) The service keeps the configuration of before until the package runs again." }
	Return [pscustomobject]@{ Version = $Installed; MinCodeVersion = $Minimum; Files = $Files; Mode = $(If($SignedPackage) { 'Signature' } Else { 'Hash' }) }
}

function Get-SelfXServicePrivileges {
	# Privileges the service (LocalSystem) keeps. Everything else of the LocalSystem token is removed, so the
	# service and every script it starts cannot use SeTcb, SeDebug, SeCreateToken, SeSecurity and the like.
	# Needed: ChangeNotify (every process), Impersonate (pipe client), CreateGlobal (global objects), Shutdown (restart
	# action), Systemtime (time sync), Backup/Restore/TakeOwnership (file repairs), ManageVolume (disk check),
	# LoadDriver (restart of the network adapters: Plug and Play refuses MSFT_NetAdapter.Restart without it). The service
	# removes LoadDriver from every script it starts except SelfX_Device_AirePlaneMode.ps1 (ChildPrivileges in SelfXService.cs).
	return @(
		'SeChangeNotifyPrivilege', 'SeImpersonatePrivilege', 'SeCreateGlobalPrivilege', 'SeShutdownPrivilege',
		'SeSystemtimePrivilege', 'SeBackupPrivilege', 'SeRestorePrivilege', 'SeTakeOwnershipPrivilege', 'SeManageVolumePrivilege',
		'SeLoadDriverPrivilege'
	)
}

function Set-SelfXServicePrivileges {
	# Sets the required privileges of the service and checks the result. A failure is a warning only: the installation
	# (Autopilot) must not fail because of this setting; the service then keeps the default LocalSystem privileges.
	param([string]$Name, [string]$Mode)
	if ($Mode -eq 'Default') { return 'Default (all LocalSystem privileges; Service_Privileges = Default).' }
	$wanted = @(Get-SelfXServicePrivileges)
	$output = @(& (Join-Path ([Environment]::SystemDirectory) 'sc.exe') privs $Name ($wanted -join '/') 2>&1)
	if ($LASTEXITCODE -ne 0) { Write-Warning "sc.exe privs failed (exit code $LASTEXITCODE): the service keeps the default privileges. $($output -join ' ')"; return 'Default (setting failed).' }
	$actual = @([regex]::Matches((@(& (Join-Path ([Environment]::SystemDirectory) 'sc.exe') qprivs $Name 2>&1) -join ' '), 'Se\w+Privilege') | ForEach-Object { $_.Value } | Sort-Object -Unique)
	$missing = @($wanted | Where-Object { $actual -notcontains $_ })
	$extra = @($actual | Where-Object { $wanted -notcontains $_ })
	if ($missing.Count -or $extra.Count) { Write-Warning "The privileges of the service differ from the list (missing: $($missing -join ', '); extra: $($extra -join ', '))." }
	return "Restricted to: $($actual -join ', ')."
}

# Windows event log of the service: own classic log "SelfX" (Applications and Services Logs) with the source "SelfXService".
# Versions before 3.1.0 wrote with this source to the Application log; a source belongs to exactly one log, so it is moved.
function Get-SelfXEventSourceLog {
	# Name of the log in which the source is registered, '' when it is not registered.
	param([Parameter(Mandatory = $true)][string]$Source)
	if (-not [Diagnostics.EventLog]::SourceExists($Source)) { return '' }
	return "$([Diagnostics.EventLog]::LogNameFromSourceName($Source, '.'))"
}

# P7: the event log is prepared with [System.Diagnostics.EventLog] in Windows PowerShell 5.1 and PowerShell 7 alike (PowerShell 7 has no
# New-EventLog, Limit-EventLog or Remove-EventLog). Tests replace these three functions; nothing else touches the registration.
function Register-SelfXEventSource {
	# Registers the source in the log (the log is created with it) with the message file of the .NET Framework of Windows, the entry that
	# New-EventLog of Windows PowerShell 5.1 writes (PowerShell 7 would name a file in its own folder, which an update or removal of
	# PowerShell 7 would take away). The service writes plain text events; the message file only formats them for the Event Viewer.
	param([Parameter(Mandatory = $true)][string]$LogName, [Parameter(Mandatory = $true)][string]$Source)
	$Data = New-Object System.Diagnostics.EventSourceCreationData($Source, $LogName)
	$MessageFile = Join-Path ([Environment]::GetFolderPath('Windows')) 'Microsoft.NET\Framework64\v4.0.30319\EventLogMessages.dll'
	If(Test-Path -LiteralPath $MessageFile -PathType Leaf) { $Data.MessageResourceFile = $MessageFile }
	[System.Diagnostics.EventLog]::CreateEventSource($Data)
}

function Unregister-SelfXEventSource {
	# Removes only the registration of the source; the entries of its log stay.
	param([Parameter(Mandatory = $true)][string]$Source)
	[System.Diagnostics.EventLog]::DeleteEventSource($Source)
}

function Set-SelfXEventLogLimit {
	# Size of the log and its overflow: the oldest entries are overwritten as needed (as Limit-EventLog -OverflowAction OverwriteAsNeeded).
	param([Parameter(Mandatory = $true)][string]$LogName, [Parameter(Mandatory = $true)][long]$MaximumSize)
	$Log = New-Object System.Diagnostics.EventLog($LogName)
	Try
	{
		$Log.MaximumKilobytes = [long]($MaximumSize / 1KB)
		$Log.ModifyOverflowPolicy([System.Diagnostics.OverflowAction]::OverwriteAsNeeded, 0)
	}
	Finally { $Log.Dispose() }
}

function Set-SelfXEventLogRights {
	# Who may open the log (as SIDs in SDDL): SYSTEM and Administrators read, write and clear; signed-in users, services and the readers of event
	# logs (S-1-5-32-573) only read. Without it the log has the rights of the Application log, where every signed-in user can write events
	# under the source of the service. wevtutil sets the rights of a running log; the result is read back.
	param([Parameter(Mandatory = $true)][string]$LogName)
	$Rights = 'O:BAG:SYD:(A;;0xf0007;;;SY)(A;;0x7;;;BA)(A;;0x1;;;IU)(A;;0x1;;;SU)(A;;0x1;;;S-1-5-32-573)'
	$Tool = Join-Path ([Environment]::SystemDirectory) 'wevtutil.exe'
	$Output = @(& $Tool 'sl' $LogName "/ca:$Rights" 2>&1 | ForEach-Object { "$_" })
	If($LASTEXITCODE -ne 0) { throw "wevtutil sl returned $($LASTEXITCODE): $($Output -join ' ')" }
	$Access = "$(@(& $Tool 'gl' $LogName 2>&1 | ForEach-Object { "$_" }) -match '^\s*channelAccess:')"
	If(($Access -notmatch 'D:\(') -or ($Access -match '\(A;;(0x[2367]|0xf0007);;;(?!SY\)|BA\))')) { throw "the log still gives other accounts write access ($Access)" }
}

function Initialize-SelfXEventLog {
	# Creates the log and the source when they are missing, moves the source out of another log (the old entries stay there) and
	# sets size and overflow (overwrite the oldest entries as needed). A failure is a warning only: the event log is monitoring,
	# not a protection, and the installation (Autopilot) must not fail because of it; the service then writes only its own log file.
	param([string]$LogName = 'SelfX', [string]$Source = 'SelfXService', [long]$MaximumSize = 20MB)
	try {
		$steps = New-Object System.Collections.Generic.List[string]
		$current = Get-SelfXEventSourceLog -Source $Source
		if ($current -and ($current -ne $LogName)) {
			Unregister-SelfXEventSource -Source $Source
			$steps.Add("source $Source moved from the log '$current' (older entries stay there)")
			$current = ''
		}
		if (-not $current) {
			Register-SelfXEventSource -LogName $LogName -Source $Source
			if (-not $steps.Count) { $steps.Add("log $LogName with source $Source created") }
		}
		Set-SelfXEventLogLimit -LogName $LogName -MaximumSize $MaximumSize
		# A failure here leaves the log usable: a warning, and the service still writes its events.
		try { Set-SelfXEventLogRights -LogName $LogName }
		catch { Write-Warning "The rights of the event log $LogName could not be limited: $($_.Exception.Message)" }
		$after = Get-SelfXEventSourceLog -Source $Source
		if ($after -ne $LogName) { Write-Warning "The event source $Source is registered in '$after', not in '$LogName': the service writes no Windows events."; return 'not ready.' }
		if (-not $steps.Count) { $steps.Add('already in place') }
		return "$LogName ($($steps -join '; '); at most $([int]($MaximumSize / 1MB)) MB, oldest entries overwritten)."
	} catch {
		Write-Warning "The event log $LogName could not be prepared ($($_.Exception.Message)): the service writes no Windows events. The installation continues."
		return 'not ready.'
	}
}

function Invoke-SelfXSafeDelete {
	# Runs the delete helper of SelfXService.exe (/removetree:, /cleandata: or /securedata:, class SafeTree). The helper opens every entry
	# once without following links and deletes through that handle, so a folder that a user replaces by a junction between
	# check and delete is never followed (no time window as with Get-Item + Remove-Item). Fail closed: anything but the
	# exit code 0 together with the marker line is an error; there is no fallback to a delete by path.
	param(
		[Parameter(Mandatory = $true)][string]$Exe,
		[Parameter(Mandatory = $true)][string[]]$Arguments
	)
	If(-not (Test-Path -LiteralPath $Exe -PathType Leaf)) { throw "The delete helper '$Exe' is missing." }
	$output = @(Invoke-SelfXWithoutRuntimeVariables { & $Exe @Arguments 2>&1 | ForEach-Object { "$_" } })
	$exitCode = $LASTEXITCODE
	If(($exitCode -ne 0) -or (@($output | Where-Object { $_ -eq 'SELFX-SAFEDELETE-OK' }).Count -ne 1))
	{
		# F24: the helper ended itself after its time limit (an entry that a user holds with an oplock and never lets go). Nothing unsafe
		# is left; the next try starts again (1618).
		If(($exitCode -eq 4) -and (@($output | Where-Object { $_ -eq 'SELFX-SAFEDELETE-TIMEOUT' }).Count -eq 1)) { Register-SelfXTransientFailure }
		throw "The delete helper failed (exit code $exitCode): $($output -join ' | ')"
	}
}

function Initialize-SelfXDataFolder {
	# Prepares ProgramData\SelfXService before anything is written there as SYSTEM. A user can create this folder
	# (or a link in it) before the installation; the service later writes, rotates and deletes files in it as SYSTEM.
	# F1: one call of the helper in SelfXService.exe (SafeDeleteExe, from the checked package; /securedata:, SafeTree.SecureData) does
	# every step on ONE handle of the folder that does not follow a link and is held without share-delete. Nothing here looks at the
	# path (no Get-Item, no New-Item, no icacls), so a user cannot switch the folder between a check and a use:
	#   - a missing folder is created with its final owner and rights in one call (no moment in which users may open it);
	#   - an existing folder is kept only when it is a real folder owned by SYSTEM, administrators or TrustedInstaller that no other
	#     account may change. Owner (Administrators) and rights (SYSTEM and administrators full control, not inherited) are set first,
	#     then links and entries of other owners below it are deleted (link-safe);
	#   - a link, a file, a folder of another owner or a folder that another account may change is deleted (a link itself, never its
	#     target) and created again: that account could keep a handle on it that new rights do not take back. When it is in use and
	#     cannot be deleted, the installation stops.
	# Logs\Users is the area of the users (their own folders are owned by them by design): it is neither entered nor changed.
	param(
		[Parameter(Mandatory = $true)][string]$Path,
		[Parameter(Mandatory = $true)][string]$SafeDeleteExe,
		[string[]]$TrustedOwnerSids = @('S-1-5-18', 'S-1-5-32-544', 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464'),
		[string]$UserArea = 'Logs\Users'
	)
	Invoke-SelfXSafeDelete -Exe $SafeDeleteExe -Arguments @("/securedata:$Path", "/trusted:$($TrustedOwnerSids -join ';')", "/skip:$UserArea")
}

function Invoke-SelfXServiceTool {
	# sc.exe with the full path of System32 (no search through PATH as SYSTEM). Returns the exit code and the output; the caller decides.
	# One place, so the tests can replace it.
	param([Parameter(Mandatory = $true)][string[]]$Arguments)
	$Output = @(& (Join-Path ([Environment]::SystemDirectory) 'sc.exe') @Arguments 2>&1 | ForEach-Object { "$_" })
	$ExitCode = $LASTEXITCODE
	Return [pscustomobject]@{ ExitCode = $ExitCode; Output = ($Output -join ' ') }
}

function Get-SelfXServiceConfig {
	# R3-R2: binary path, logon account and type of a registered service, or $null when it is not registered. Path and account as the service
	# control manager stores them (Win32_Service.PathName and StartName = lpBinaryPathName and lpServiceStartName of QUERY_SERVICE_CONFIG; no
	# name resolution, the same text in every language of Windows). The type is the number in the value Type of the service key
	# (SERVICE_WIN32_OWN_PROCESS = 0x10; Win32_Service.ServiceType also shows 0x110 as "Own Process"). A value that cannot be read is '' or -1,
	# so the caller changes the registration in place and checks it again.
	param([Parameter(Mandatory = $true)][string]$Name)
	$Service = @(Get-CimInstance -ClassName Win32_Service -Filter "Name = '$Name'" -ErrorAction SilentlyContinue)
	If($Service.Count -ne 1) { return $null }
	$Type = -1
	$Key = Get-Item -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Services\$Name" -ErrorAction SilentlyContinue
	If($Key) { $Value = $Key.GetValue('Type', $null); If($Value -is [int]) { $Type = $Value } }
	Return [pscustomobject]@{ Path = "$($Service[0].PathName)"; Account = "$($Service[0].StartName)"; Type = $Type }
}

function Test-SelfXServicePrivilegeList {
	# R3-R: does the service carry a list of required privileges (value RequiredPrivileges of its key, written by sc.exe privs)? Windows
	# documents no call that removes the list again (SERVICE_REQUIRED_PRIVILEGES_INFO), so a change to Service_Privileges = Default
	# removes the value from the key of the stopped service (Remove-SelfXServicePrivilegeList).
	param([Parameter(Mandatory = $true)][string]$Name)
	$Key = Get-Item -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Services\$Name" -ErrorAction SilentlyContinue
	Return ($null -ne $Key) -and (@($Key.GetValueNames()) -contains 'RequiredPrivileges')
}

function Remove-SelfXServicePrivilegeList {
	# F33: Service_Privileges = Default after Restricted. The list of required privileges is removed from the key of the stopped service; the
	# service gets all LocalSystem privileges when it starts again. The service is not deleted for this: Windows only marks a service for
	# deletion while any program holds a handle to it (a standard user may open it to read its state), and a marked service can be neither
	# registered again nor started. The caller checks the result (Test-SelfXServicePrivilegeList). One place, so the tests can replace it.
	param([Parameter(Mandatory = $true)][string]$Name)
	Remove-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Services\$Name" -Name 'RequiredPrivileges' -ErrorAction Stop
}

function Set-SelfXServiceConfig {
	# F33: points a registered service to BinaryPathName and lets it run as LocalSystem in its own process, in place (Win32_Service.Change, that
	# is ChangeServiceConfig; it takes effect at the next start, the caller stops the service first). The values are passed as data, not as a
	# command line. The service is not deleted and registered anew: Windows only marks a service for deletion while any program holds a handle
	# to it (a standard user may open it to read its state), and a marked service can be neither registered again nor started, also not on the
	# way back. The caller reads the registration again and checks it. One place, so the tests can replace it.
	param([Parameter(Mandatory = $true)][string]$Name, [Parameter(Mandatory = $true)][string]$BinaryPathName)
	$Service = @(Get-CimInstance -ClassName Win32_Service -Filter "Name = '$Name'" -ErrorAction Stop)
	If($Service.Count -ne 1) { throw "The service $Name could not be read; it was not changed." }
	$Result = Invoke-CimMethod -InputObject $Service[0] -MethodName Change -Arguments @{ PathName = $BinaryPathName; ServiceType = [byte]16; DesktopInteract = $false; StartName = 'LocalSystem'; StartPassword = '' } -ErrorAction Stop
	If($Result.ReturnValue -ne 0) { throw "The service $Name could not be changed (Win32_Service.Change returned $($Result.ReturnValue))." }
}

function Get-SelfXServiceStatus {
	# R3-R: 'Running', 'Stopped' (any other state) or 'not registered', for the messages of the way back.
	param([Parameter(Mandatory = $true)][string]$Name)
	$Service = Get-Service -Name $Name -ErrorAction SilentlyContinue
	If(-not $Service) { return 'not registered' }
	If("$($Service.Status)" -eq 'Running') { return 'Running' }
	return 'Stopped'
}

function Stop-SelfXService {
	# R3: stops the service (it stays registered, so it can be started again on the way back). Nothing happens when it is not there.
	# R6b-R12: Stop-Service alone waits without a limit for the state Stopped, so a service that hangs in its stop would hold the run until
	# Intune ends it. The stop is sent without waiting (-NoWait) and the state is read once a second for at most StopSeconds. A service that
	# has not stopped then is a transient failure (1618, Intune tries again); the caller takes the way back as for every other failure.
	param([Parameter(Mandatory = $true)][string]$Name, [ValidateRange(1, 600)][int]$StopSeconds = 60)
	$Service = Get-Service -Name $Name -ErrorAction SilentlyContinue
	If($Service -and ("$($Service.Status)" -ne 'Stopped'))
	{
		Try { Stop-Service -Name $Name -Force -NoWait -ErrorAction Stop }
		Catch { Register-SelfXTransientFailure; throw }
		For($i = 0; $i -lt $StopSeconds; $i++)
		{
			$Service = Get-Service -Name $Name -ErrorAction SilentlyContinue
			If((-not $Service) -or ("$($Service.Status)" -eq 'Stopped')) { return }
			Start-Sleep -Seconds 1
		}
		$Service = Get-Service -Name $Name -ErrorAction SilentlyContinue
		If((-not $Service) -or ("$($Service.Status)" -eq 'Stopped')) { return }
		Register-SelfXTransientFailure
		throw "The service $Name did not stop within $StopSeconds seconds (state $($Service.Status)). An action of the service may hang. The run is tried again later."
	}
}

function Remove-SelfXService {
	# Stops and deletes the service and waits until Windows has removed it (at most WaitSeconds). A service that is still registered then
	# (for example marked for deletion while a program holds a handle to it) stops the step with a clear message.
	param([Parameter(Mandatory = $true)][string]$Name, [Parameter(Mandatory = $true)][int]$WaitSeconds)
	If(-not (Get-Service -Name $Name -ErrorAction SilentlyContinue)) { return }
	Stop-SelfXService -Name $Name
	$Result = Invoke-SelfXServiceTool -Arguments @('delete', $Name)
	If($Result.ExitCode -ne 0) { Write-Warning "sc.exe delete returned $($Result.ExitCode): $($Result.Output)" }
	For($i = 0; ($i -lt $WaitSeconds) -and (Get-Service -Name $Name -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Seconds 1 }
	If(Get-Service -Name $Name -ErrorAction SilentlyContinue) { Register-SelfXTransientFailure; throw "The service $Name is still registered $WaitSeconds seconds after it was deleted (it may be marked for deletion while a program holds it). Close the Services console and other tools, or restart the device, then run the package again." }
}

function Set-SelfXServiceRegistration {
	# R3-R: the service of the install folder, registered and started. A service that is not registered is registered (New-Service:
	# LocalSystem, own process). F33: a service that exists is never deleted here (Windows only marks a service for deletion while any program
	# holds a handle to it; a standard user may open it to read its state, and a marked service can be neither registered again nor started,
	# also not on the way back). It is stopped; when it does not point to exactly "<ServiceExe>" (whole value, case ignored), does not run as
	# LocalSystem or not in its own process, or a value cannot be read, it is changed in place (Set-SelfXServiceConfig) and read again: a
	# registration that still differs stops the step. With Service_Privileges = Default a list of required privileges is removed
	# (Remove-SelfXServicePrivilegeList) and checked to be gone. Display name and automatic start are set again. Then description, restart
	# after a failure and privileges, and the service is started. A failed description or restart setting is a warning only (the service
	# works without them). Can run twice without harm.
	param(
		[Parameter(Mandatory = $true)][string]$Name,
		[Parameter(Mandatory = $true)][string]$DisplayName,
		[Parameter(Mandatory = $true)][string]$ServiceExe,
		[Parameter(Mandatory = $true)][ValidateSet('Restricted', 'Default')][string]$PrivilegeMode,
		[Parameter(Mandatory = $true)][int]$WaitSeconds
	)
	$Expected = '"' + $ServiceExe + '"'
	$Current = Get-SelfXServiceConfig -Name $Name
	If($null -eq $Current)
	{
		New-Service -Name $Name -DisplayName $DisplayName -BinaryPathName $Expected -StartupType Automatic | Out-Null
		"Service $Name registered (not registered)."
	}
	Else
	{
		$Reason = $(
			If($Current.Path -ine $Expected) { 'another path' }
			ElseIf($Current.Account -ine 'LocalSystem') { 'another account' }
			ElseIf($Current.Type -ne 0x10) { 'another type' }
			Else { '' }
		)
		Stop-SelfXService -Name $Name
		If($Reason)
		{
			Set-SelfXServiceConfig -Name $Name -BinaryPathName $Expected
			$After = Get-SelfXServiceConfig -Name $Name
			If(($null -eq $After) -or ($After.Path -ine $Expected) -or ($After.Account -ine 'LocalSystem') -or ($After.Type -ne 0x10)) { throw "The service $Name was changed, but it does not point to `"$ServiceExe`" as LocalSystem in its own process." }
			"Service $Name changed in place ($Reason)."
		}
		Else { "Service $Name kept (same path)." }
		If(($PrivilegeMode -eq 'Default') -and (Test-SelfXServicePrivilegeList -Name $Name))
		{
			Remove-SelfXServicePrivilegeList -Name $Name
			If(Test-SelfXServicePrivilegeList -Name $Name) { throw "The list of required privileges of the service $Name is still set (Service_Privileges = Default)." }
			"Service ${Name}: list of required privileges removed (Service_Privileges = Default)."
		}
		Set-Service -Name $Name -DisplayName $DisplayName -StartupType Automatic
	}
	$Result = Invoke-SelfXServiceTool -Arguments @('description', $Name, 'Runs the SelfX Service actions that need administrator rights. Only scripts listed with Context System in the local SelfX catalog are accepted.')
	If($Result.ExitCode -ne 0) { Write-Warning "sc.exe description failed (exit code $($Result.ExitCode)): the service has no description." }
	$Result = Invoke-SelfXServiceTool -Arguments @('failure', $Name, 'reset=', '86400', 'actions=', 'restart/60000/restart/60000/restart/300000')
	If($Result.ExitCode -ne 0) { Write-Warning "sc.exe failure failed (exit code $($Result.ExitCode)): Windows does not restart the service after a failure." }
	"Service privileges: " + (Set-SelfXServicePrivileges -Name $Name -Mode $PrivilegeMode)
	Start-Service -Name $Name
}

function Start-SelfXServiceOfPath {
	# R3-R: starts a registered service only when its binary path points to a file that exists; it is never deleted or changed. Used on the
	# way back to a layout this installer does not register (before 3.1.0) or when the state of before is unknown. Returns a line.
	param([Parameter(Mandatory = $true)][string]$Name)
	$Config = Get-SelfXServiceConfig -Name $Name
	If($null -eq $Config) { return "Service ${Name}: not registered; nothing to start." }
	$Current = $Config.Path
	$Program = $(If($Current -match '^"([^"]+)"') { $Matches[1] } Else { ($Current -split ' ', 2)[0] })
	If(-not (Test-Path -LiteralPath $Program -PathType Leaf)) { return "Service ${Name}: its program '$Program' does not exist; it is not started (install the package again)." }
	Start-Service -Name $Name
	return "Service ${Name} started ($Program)."
}

function Stop-SelfXInstallProcess {
	# Ends every SelfX process of all users and of the service: windows and status icons (SelfX.exe /tray and its PowerShell) keep
	# App\Native\SelfXNative.dll and SelfX.exe loaded, and a check or action that the service started (PowerShell as SYSTEM, a child process
	# that Stop-Service does not end) can keep a file of App open. Windows does not move or delete a folder with a loaded or open file, so
	# the exchange would stop. The status icon is started again at the end. Returns one line per ended process.
	param([Parameter(Mandatory = $true)][string]$InstallFolder)
	$Candidates = @(Get-CimInstance -ClassName Win32_Process -Filter "Name = 'powershell.exe' OR Name = 'pwsh.exe' OR Name = 'SelfX.exe'" -ErrorAction SilentlyContinue)
	# P7-R: in PowerShell 7 the waiting Windows PowerShell 5.1 of the restart is kept (it returns the exit code of this run).
	$ParentId = -1
	If($PSVersionTable.PSEdition -eq 'Core') { Try { $ParentId = [int](Get-Process -Id $PID -ErrorAction Stop).Parent.Id } Catch { $ParentId = -1 } }
	$Keep = Get-SelfXRestartParentId -ParentId $ParentId -ScriptPath $PSCommandPath -Processes $Candidates
	$SelfXProcesses = @(Select-SelfXProcess -InstallFolder $InstallFolder -OwnId $PID -ExcludeIds @($Keep) -Processes $Candidates)
	ForEach($Process in $SelfXProcesses)
	{
		Stop-Process -Id $Process.ProcessId -Force -ErrorAction SilentlyContinue
		"Closed SelfX process $($Process.ProcessId) ($($Process.Name))."
	}
	# The loaded libraries are released when the processes have ended.
	If($SelfXProcesses.Count -gt 0) { Start-Sleep -Seconds 2 }
}

function Test-SelfXTrayWanted {
	# R5b (T2): does the Run entry of the status icon belong to this installation? Show_Tray_Icon must allow it, and on Windows Server (Kind
	# 'Server', mode TerminalServer) also TerminalServer_Tray = On (default Off: one icon per session costs memory on every sign-in). Any
	# Kind other than 'Client' counts as a server. The same rule as Test-SelfXTrayAllowedInMode (Sources\SelfXEnvironment.ps1), which the
	# installer cannot load; Test-TrayDefault.ps1 compares the two.
	param([Parameter(Mandatory = $true)][bool]$ShowTrayIcon, [Parameter(Mandatory = $true)][bool]$TerminalServerTray, [Parameter(Mandatory = $true)][string]$Kind)
	If(-not $ShowTrayIcon) { Return $false }
	If($Kind -ceq 'Client') { Return $true }
	Return $TerminalServerTray
}

function Set-SelfXTrayRunEntry {
	# The Run entry "SelfXTray" (status icon for every user at sign-in) when the caller wants it (Test-SelfXTrayWanted), otherwise none. RunKey
	# is a parameter for the tests only.
	param([Parameter(Mandatory = $true)][string]$LauncherExe, [Parameter(Mandatory = $true)][bool]$ShowTrayIcon, [string]$RunKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run')
	If($ShowTrayIcon) { Set-ItemProperty -Path $RunKey -Name 'SelfXTray' -Value "`"$LauncherExe`" /tray" }
	Else { Remove-ItemProperty -Path $RunKey -Name 'SelfXTray' -ErrorAction SilentlyContinue }
}

function Write-SelfXShortcut {
	# Writes one shortcut for all users. Every user may read the public desktop and the Start Menu and so hold an existing shortcut open or with
	# an oplock. So the existing file is never loaded: the shortcut is made in a new folder that only SYSTEM and administrators can open
	# (random name below Windows\Temp), and its content is copied to the place in a runspace with a time limit. One
	# that does not end in time is left alone and ends with this process. Returns '' or the reason; never throws.
	param(
		[Parameter(Mandatory = $true)][string]$Path,
		[Parameter(Mandatory = $true)][string]$LauncherExe,
		[Parameter(Mandatory = $true)][string]$AppFolder,
		[Parameter(Mandatory = $true)][string]$Icon,
		[int]$Seconds = 15
	)
	$WorkFolder = Join-Path (Join-Path ([Environment]::GetFolderPath('Windows')) 'Temp') ('SelfXShortcut_' + [guid]::NewGuid().ToString('N'))
	$New = Join-Path $WorkFolder 'new.lnk'
	Try
	{
		New-SelfXPrivateFolder -Path $WorkFolder
		$Shell = New-Object -ComObject WScript.Shell
		Try
		{
			$Shortcut = $Shell.CreateShortcut($New)
			$Shortcut.TargetPath = $LauncherExe
			$Shortcut.Arguments = ''
			$Shortcut.WorkingDirectory = $AppFolder
			$Shortcut.IconLocation = $Icon
			$Shortcut.Save()
		}
		Finally { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($Shell) }
		$Runner = [PowerShell]::Create()
		# A link in the place of the shortcut is not followed (only administrators can put one there).
		[void]$Runner.AddScript('param($From, $To) $ErrorActionPreference = "Stop"; If([IO.File]::Exists($To) -and ([IO.File]::GetAttributes($To) -band [IO.FileAttributes]::ReparsePoint)) { throw "it is a link" }; [IO.File]::WriteAllBytes($To, [IO.File]::ReadAllBytes($From))').AddArgument($New).AddArgument($Path)
		$Async = $Runner.BeginInvoke()
		If(-not $Async.AsyncWaitHandle.WaitOne($Seconds * 1000)) { return 'another program holds it' }
		Try { $null = $Runner.EndInvoke($Async) } Finally { $Runner.Dispose() }
		return ''
	}
	Catch
	{
		$Failure = $_.Exception
		While($Failure.InnerException) { $Failure = $Failure.InnerException }
		return $Failure.Message
	}
	Finally
	{
		# Only the one file and the folder that this call created (a copy that still waits has read its source before).
		Try { If([IO.Directory]::Exists($WorkFolder)) { [IO.File]::Delete($New); [IO.Directory]::Delete($WorkFolder) } } Catch { Write-Warning "The temporary folder '$WorkFolder' could not be removed: $($_.Exception.Message)" }
	}
}

function Install-SelfXRegistration {
	# R3-R (step Apply of the exchange): everything outside the install folder that belongs to the new version: event log, trust anchor, debug
	# key, service, shortcuts, Apps & Features and the Run entry of the status icon. Runs after the files were exchanged and checked.
	# UninstallKey, RunKey and ShortcutFolders are parameters (the tests use a key below HKCU and a temporary folder).
	param(
		[Parameter(Mandatory = $true)][string]$ServiceName,
		[Parameter(Mandatory = $true)][string]$ServiceDisplayName,
		[Parameter(Mandatory = $true)][string]$InstallFolder,
		[Parameter(Mandatory = $true)][ValidateSet('Hash', 'Signature')][string]$TrustMode,
		[string[]]$AllowedSigners = @(),
		[Parameter(Mandatory = $true)][string]$ToolVersion,
		[Parameter(Mandatory = $true)][System.Xml.XmlDocument]$ToolConfig,
		[Parameter(Mandatory = $true)][string]$UninstallKey,
		[Parameter(Mandatory = $true)][string]$PowerShellExe,
		[Parameter(Mandatory = $true)][string]$LegacyShortcutName,
		[Parameter(Mandatory = $true)][int]$WaitSeconds,
		[string]$WindowsKind = 'Client',
		[string]$RunKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run',
		[string]$DesktopFolder = (Join-Path $env:PUBLIC 'Desktop'),
		[string]$StartMenuFolder = (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs')
	)
	$AppFolder = Join-Path $InstallFolder 'App'
	$ConfigFolder = Join-Path $InstallFolder 'Config'
	$ServiceExe = Join-Path $AppFolder 'SelfXService.exe'
	$LauncherExe = Join-Path $AppFolder 'SelfX.exe'
	$Settings = Get-SelfXInstallTimeSettings -ToolConfig $ToolConfig
	If("$($ToolConfig.GUI_Config.Service_Privileges)".Trim() -and ("$($ToolConfig.GUI_Config.Service_Privileges)".Trim() -notin @('Restricted', 'Default'))) { Write-Warning "Service_Privileges '$("$($ToolConfig.GUI_Config.Service_Privileges)".Trim())' is not valid (Restricted or Default); using Restricted." }
	# The service is stopped here (not deleted): an event source is a registry entry of the event log and needs no unregistered service.
	"Windows event log: " + (Initialize-SelfXEventLog)
	# The trust anchor, before the service starts (the service reads it).
	Set-SelfXTrustAnchor -Mode $TrustMode -Signers $AllowedSigners
	"Trust anchor written: HKLM\SOFTWARE\SelfX\Trust, Mode = $TrustMode."
	# R1: the key of the debug mode, protected like the anchor (the service reads it only then). A value DebugUntilUtc stays.
	"Diagnostics key HKLM\SOFTWARE\SelfX\Diagnostics: " + (Set-SelfXDiagnosticsKey) + "."
	# F9: the key in which the service publishes the name of its pipe, protected like the anchor (the service writes it only then).
	"Service key HKLM\SOFTWARE\SelfX\Service: " + (Set-SelfXServiceKey) + "."
	Set-SelfXServiceRegistration -Name $ServiceName -DisplayName $ServiceDisplayName -ServiceExe $ServiceExe -PrivilegeMode $Settings.Service_Privileges -WaitSeconds $WaitSeconds
	# Shortcuts for all users: SelfX.exe starts Self_X.ps1 without a console window.
	$ShortcutTargets = @()
	If($Settings.Shortcut_Desktop) { $ShortcutTargets += $DesktopFolder }
	If($Settings.Shortcut_StartMenu) { $ShortcutTargets += $StartMenuFolder }
	# Retain the fallback icon unless the configured branding is an existing ICO file. Branding\... in Config, a default icon in App, a
	# rooted value as it is (same rule as SelfXPaths.ps1).
	$ShortcutIcon = Join-Path $AppFolder 'Repair.ico'
	$BrandIcon = Resolve-SelfXInstalledImage -Value $Settings.Brand_Icon -AppFolder $AppFolder -ConfigFolder $ConfigFolder
	If($BrandIcon -and ($BrandIcon -like '*.ico') -and (Test-Path -LiteralPath $BrandIcon -PathType Leaf)) { $ShortcutIcon = $BrandIcon }
	ForEach($Folder in $ShortcutTargets)
	{
		# A shortcut that a user holds open keeps its old content: a warning, no failure of the installation.
		$ShortcutProblem = Write-SelfXShortcut -Path (Join-Path $Folder "$($Settings.Shortcut_Name).lnk") -LauncherExe $LauncherExe -AppFolder $AppFolder -Icon $ShortcutIcon
		If($ShortcutProblem) { Write-Warning "The shortcut '$($Settings.Shortcut_Name)' in '$Folder' could not be written: $ShortcutProblem" }
	}
	# An update from a version that created the shortcut under the old default name: remove that shortcut at both places where this script
	# creates shortcuts (whatever the settings say now). Only a shortcut of SelfX is removed, and never one under a name the company set.
	Remove-SelfXLegacyShortcut -ShortcutName $Settings.Shortcut_Name -LegacyName $LegacyShortcutName -LauncherPath @($LauncherExe, (Join-Path $InstallFolder 'SelfX.exe')) -Folder @($DesktopFolder, $StartMenuFolder)
	# Entry in Apps & Features
	New-Item -Path $UninstallKey -Force | Out-Null
	Set-ItemProperty -Path $UninstallKey -Name DisplayName -Value 'SelfX Service'
	Set-ItemProperty -Path $UninstallKey -Name DisplayVersion -Value $ToolVersion
	Set-ItemProperty -Path $UninstallKey -Name Publisher -Value 'SelfX'
	Set-ItemProperty -Path $UninstallKey -Name InstallLocation -Value $InstallFolder
	Set-ItemProperty -Path $UninstallKey -Name DisplayIcon -Value $ShortcutIcon
	Set-ItemProperty -Path $UninstallKey -Name UninstallString -Value "`"$PowerShellExe`" -NoProfile -ExecutionPolicy Bypass -File `"$AppFolder\Uninstall.ps1`""
	Set-ItemProperty -Path $UninstallKey -Name NoModify -Value 1 -Type DWord
	Set-ItemProperty -Path $UninstallKey -Name NoRepair -Value 1 -Type DWord
	# Status icon for every user at sign-in (each user can hide it in SelfX > Settings). R5b: on Windows Server only with TerminalServer_Tray = On.
	$TrayWanted = Test-SelfXTrayWanted -ShowTrayIcon $Settings.Show_Tray_Icon -TerminalServerTray $Settings.TerminalServer_Tray -Kind $WindowsKind
	If($WindowsKind -cne 'Client')
	{
		$TrayValue = "$($ToolConfig.GUI_Config.TerminalServer_Tray)".Trim()
		If($TrayValue -and ($TrayValue -inotin @('Off', 'On'))) { Write-Warning "TerminalServer_Tray '$TrayValue' is not valid (Off or On); Off is used." }
		"Status icon on Windows Server: $(If($TrayWanted) { 'autostart set (TerminalServer_Tray = On)' } ElseIf($Settings.Show_Tray_Icon) { 'off (TerminalServer_Tray is not On), no autostart' } Else { 'off (Show_Tray_Icon = False), no autostart' })."
	}
	Set-SelfXTrayRunEntry -LauncherExe $LauncherExe -ShowTrayIcon $TrayWanted -RunKey $RunKey
}

function Restore-SelfXRegistration {
	# R3-R (step Revert of the way back): the trust anchor and the version in Apps & Features of the version that came back. With a state that
	# could not be read nothing is written or deleted (the anchor that is there stays: fail closed). Without an installation before (Layout
	# None) the entry in Apps & Features is removed. Can run twice without harm. UninstallKey is a parameter (tests: a key below HKCU).
	param([Parameter(Mandatory = $true)]$Saved, [Parameter(Mandatory = $true)][string]$UninstallKey)
	If(-not $Saved.Readable)
	{
		Write-Warning 'The state of before could not be read: the trust anchor is not written back, Apps & Features is kept.'
		return
	}
	If($Saved.Mode) { Set-SelfXTrustAnchor -Mode $Saved.Mode -Signers @($Saved.Signers); "Trust anchor of before written back: Mode = $($Saved.Mode)." }
	If($Saved.Layout -ceq 'None') { Remove-Item -Path $UninstallKey -Recurse -Force -ErrorAction SilentlyContinue; return }
	If($Saved.DisplayVersion -and (Test-Path -LiteralPath $UninstallKey)) { Set-ItemProperty -Path $UninstallKey -Name DisplayVersion -Value $Saved.DisplayVersion }
}

function Restore-SelfXService {
	# R3-R (step RestoreService of the way back): the service of the version that came back.
	#   Layout Current, or state unreadable and App\SelfXService.exe there: registered (kept when its path is the same) with its own
	#     Service_Privileges and Show_Tray_Icon from Tool_Config.xml (private copy System first; unreadable file: Restricted, Run entry unchanged) and started.
	#   Layout Old (before 3.1.0), or state unreadable without App\SelfXService.exe: the registration is not touched; the service is started
	#     only when its path points to a file that exists.
	#   Layout None: no service and no Run entry.
	# Can run twice without harm. RunKey is a parameter for the tests only.
	param(
		[Parameter(Mandatory = $true)]$Saved,
		[Parameter(Mandatory = $true)][string]$ServiceName,
		[Parameter(Mandatory = $true)][string]$ServiceDisplayName,
		[Parameter(Mandatory = $true)][string]$InstallFolder,
		[Parameter(Mandatory = $true)][int]$WaitSeconds,
		[string]$WindowsKind = 'Client',
		[string]$RunKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'
	)
	$ServiceExe = Join-Path $InstallFolder 'App\SelfXService.exe'
	$LauncherExe = Join-Path $InstallFolder 'App\SelfX.exe'
	$HasCurrent = Test-Path -LiteralPath $ServiceExe -PathType Leaf
	If($Saved.Readable -and ($Saved.Layout -ceq 'None'))
	{
		Remove-SelfXService -Name $ServiceName -WaitSeconds $WaitSeconds
		Remove-ItemProperty -Path $RunKey -Name 'SelfXTray' -ErrorAction SilentlyContinue
		return 'No installation before: no service.'
	}
	If(($Saved.Readable -and ($Saved.Layout -ceq 'Current') -and $HasCurrent) -or (-not $Saved.Readable -and $HasCurrent))
	{
		$Settings = $null
		Try { $Settings = Get-SelfXInstallTimeSettings -ToolConfig (Read-SelfXXmlFile -Path (Join-Path (Get-SelfXPrivateRoot -InstallFolder $InstallFolder) 'Config\Tool_Config.xml')) }
		Catch { Write-Warning "Tool_Config.xml of the version of before could not be read ($($_.Exception.Message)): the service gets the privileges Restricted, the autostart of the status icon is not changed." }
		$Mode = $(If($Settings) { $Settings.Service_Privileges } Else { 'Restricted' })
		Set-SelfXServiceRegistration -Name $ServiceName -DisplayName $ServiceDisplayName -ServiceExe $ServiceExe -PrivilegeMode $Mode -WaitSeconds $WaitSeconds
		If($Settings) { Set-SelfXTrayRunEntry -LauncherExe $LauncherExe -ShowTrayIcon (Test-SelfXTrayWanted -ShowTrayIcon $Settings.Show_Tray_Icon -TerminalServerTray $Settings.TerminalServer_Tray -Kind $WindowsKind) -RunKey $RunKey }
		return "Service of the version of before: $(Get-SelfXServiceStatus -Name $ServiceName)."
	}
	If($Saved.Readable -and ($Saved.Layout -ceq 'Current')) { Write-Warning 'App\SelfXService.exe of the version of before is missing: its service is not registered again.' }
	Start-SelfXServiceOfPath -Name $ServiceName
}

function Restore-SelfXFormerRegistration {
	# Step RestoreService of the way back for the layout Former: the files in the former folder were not touched, so its registration is written
	# again with the same steps as at an installation: anchor, service, shortcuts, Apps & Features and Run entry point to the former folder.
	# Afterwards a shortcut that still points to the new folder is removed. When its settings or version cannot be read, only the service is registered.
	# Can run twice without harm. The keys and folders at the end are parameters for the tests only.
	param(
		[Parameter(Mandatory = $true)]$Saved,
		[Parameter(Mandatory = $true)][string]$FormerFolder,
		[Parameter(Mandatory = $true)][string]$InstallFolder,
		[Parameter(Mandatory = $true)][string]$ServiceName,
		[Parameter(Mandatory = $true)][string]$ServiceDisplayName,
		[Parameter(Mandatory = $true)][string]$UninstallKey,
		[Parameter(Mandatory = $true)][string]$PowerShellExe,
		[Parameter(Mandatory = $true)][string]$LegacyShortcutName,
		[Parameter(Mandatory = $true)][AllowEmptyString()][string]$NewShortcutName,
		[Parameter(Mandatory = $true)][int]$WaitSeconds,
		[string]$WindowsKind = 'Client',
		[string]$RunKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run',
		[string]$DesktopFolder = (Join-Path $env:PUBLIC 'Desktop'),
		[string]$StartMenuFolder = (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs')
	)
	If(-not (Test-SelfXFormerProgram -Folder $FormerFolder))
	{
		# Somebody removed the former version after the run that stopped. There is nothing to go back to: as without an installation before. No
		# error: the state of that run would stay and stop every later installation at this place.
		Write-Warning "The version of before is no longer in '$FormerFolder': nothing is registered again."
		Remove-SelfXService -Name $ServiceName -WaitSeconds $WaitSeconds
		Remove-ItemProperty -Path $RunKey -Name 'SelfXTray' -ErrorAction SilentlyContinue
		Remove-Item -Path $UninstallKey -Recurse -Force -ErrorAction SilentlyContinue
		ForEach($Place in @($DesktopFolder, $StartMenuFolder)) { $null = Remove-SelfXOwnShortcut -Folder $Place -Name $NewShortcutName -LauncherPath @((Join-Path $InstallFolder 'App\SelfX.exe')) }
		return 'The version of before was removed meanwhile: no service.'
	}
	$FormerConfig = $null
	$FormerVersion = ''
	Try
	{
		$FormerRoot = Get-SelfXPrivateRoot -InstallFolder $FormerFolder
		$FormerConfig = Read-SelfXXmlFile -Path (Join-Path $FormerRoot 'Config\Tool_Config.xml')
		$FormerVersion = Get-SelfXPackageToolVersion -PackageFolder $FormerRoot
	}
	Catch { $FormerConfig = $null; Write-Warning "The settings of the version of before could not be read ($($_.Exception.Message)): only its service is registered again." }
	If(($null -eq $FormerConfig) -or (@('Hash', 'Signature') -cnotcontains $Saved.Mode))
	{
		Set-SelfXServiceRegistration -Name $ServiceName -DisplayName $ServiceDisplayName -ServiceExe (Join-Path $FormerFolder 'App\SelfXService.exe') -PrivilegeMode 'Restricted' -WaitSeconds $WaitSeconds
	}
	Else
	{
		Install-SelfXRegistration -ServiceName $ServiceName -ServiceDisplayName $ServiceDisplayName -InstallFolder $FormerFolder -TrustMode $Saved.Mode -AllowedSigners @($Saved.Signers) -ToolVersion $FormerVersion -ToolConfig $FormerConfig -UninstallKey $UninstallKey -PowerShellExe $PowerShellExe -LegacyShortcutName $LegacyShortcutName -WaitSeconds $WaitSeconds -WindowsKind $WindowsKind -RunKey $RunKey -DesktopFolder $DesktopFolder -StartMenuFolder $StartMenuFolder
		ForEach($Place in @($DesktopFolder, $StartMenuFolder)) { $null = Remove-SelfXOwnShortcut -Folder $Place -Name $NewShortcutName -LauncherPath @((Join-Path $InstallFolder 'App\SelfX.exe')) }
	}
	"Service of the version of before ($FormerFolder): $(Get-SelfXServiceStatus -Name $ServiceName)."
}

function Remove-SelfXFormerShortcut {
	# After the move: shortcuts that still point to SelfX.exe of the former folder (another Shortcut_Name before, or a place that is switched off now).
	# The shortcuts of the new version were written before and point to the new folder, so they stay (Remove-SelfXOwnShortcut checks the target).
	param([Parameter(Mandatory = $true)][string]$FormerFolder, [Parameter(Mandatory = $true)][string[]]$Folder)
	$Names = @('SelfX Service')
	Try { $Names += (Get-SelfXInstallTimeSettings -ToolConfig (Read-SelfXXmlFile -Path (Join-Path (Get-SelfXPrivateRoot -InstallFolder $FormerFolder) 'Config\Tool_Config.xml'))).Shortcut_Name }
	Catch { Write-Warning "The shortcut name of the version of before could not be read ($($_.Exception.GetType().Name))." }
	ForEach($Name in @($Names | Select-Object -Unique))
	{
		ForEach($Place in $Folder)
		{
			If((Remove-SelfXOwnShortcut -Folder $Place -Name $Name -LauncherPath @((Join-Path $FormerFolder 'App\SelfX.exe'))) -eq 'Removed') { "Shortcut '$Name' of the former folder removed from '$Place'." }
		}
	}
}

function Test-SelfXTrayRestart {
	# R3-R: start the status icon at the end of Install.ps1? Only when the files were exchanged or the SelfX processes were ended (otherwise
	# the running icon stays), SelfX.exe is there and the Run entry asks for it. Pure.
	param([bool]$Exchanged, [bool]$ProcessesStopped, [bool]$LauncherPresent, [bool]$RunEntryPresent)
	Return (($Exchanged -or $ProcessesStopped) -and $LauncherPresent -and $RunEntryPresent)
}

function Start-SelfXTrayInSession {
	# Shows the status icon now in the sessions of the signed-in users (SYSTEM only), not only after the next sign-in, with the program of
	# the install folder (the same path before and after an update and after the way back). SelfXSessionStarter.dll was checked at the start;
	# it is loaded from the package and not installed. The package folder (Intune staging) is not protected against changes during the
	# installation, so the file is read once, the bytes are compared with the hash verified at the start, and exactly these bytes are loaded
	# (N4: no time between check and load; no second look at the file or at the manifest). A failure is logged and does not fail the installation.
	param([Parameter(Mandatory = $true)][string]$LauncherExe, [Parameter(Mandatory = $true)][string]$BinFolder, [Parameter(Mandatory = $true)]$VerifiedBinaryHashes)
	Try
	{
		If(-not ('SelfXInstall.SessionStarter' -as [type]))
		{
			$StarterBytes = [IO.File]::ReadAllBytes((Join-Path $BinFolder 'SelfXSessionStarter.dll'))
			$Sha256 = [Security.Cryptography.SHA256]::Create()
			Try { $StarterHash = [BitConverter]::ToString($Sha256.ComputeHash($StarterBytes)).Replace('-', '') } Finally { $Sha256.Dispose() }
			If($StarterHash -ne "$($VerifiedBinaryHashes['SelfXSessionStarter.dll'])") { throw 'SelfXSessionStarter.dll changed after the check; it was not loaded.' }
			[void][Reflection.Assembly]::Load($StarterBytes)
		}
		ForEach($Line in [SelfXInstall.SessionStarter]::StartInActiveSessions($LauncherExe, '/tray', $env:SystemRoot)) { "Status icon: $Line" }
	}
	Catch
	{
		"Status icon not started (starts at the next sign-in): $($_.Exception.Message)"
	}
}

# P7: PowerShell 7 first. Windows PowerShell 5.1 starts this script once in the checked PowerShell 7 and ends with its exit code; it goes
# on itself only when PowerShell 7 is missing, too old or not safe to use (Autopilot without PowerShell 7 keeps working; an unsafe
# PowerShell 7 stops below in Test-SelfXPowerShell7 as before). Nothing has been changed on the device at this point. P7-R: the check for a 64-bit PowerShell comes first (a 32-bit
# PowerShell would look for PowerShell 7 in the folder of 32-bit programs).
# P7-R14: -InstallFolder must be a full path (drive letter and backslash, or a UNC path). A relative path would depend on the working
# folder of the caller, which differs between Windows PowerShell 5.1, PowerShell 7 and the .NET calls of this script.
If($InstallFolder -notmatch '^([A-Za-z]:\\|\\\\[^\\])') { throw "-InstallFolder must be a full path, for example C:\Program Files\SelfXService ('$InstallFolder' is not one)." }
# P7-N3: the target of -InstallFolder is checked before anything else too (Test-SelfXInstallFolderTarget): an update moves everything in
# that folder aside, deletes it at the end and sets the rights of the folder. Only reads (also the folder that Apps & Features names).
$InstallFolderProblem = Test-SelfXInstallFolderTarget -InstallFolder $InstallFolder -RegisteredFolder "$((Get-ItemProperty -LiteralPath $UninstallKey -Name InstallLocation -ErrorAction SilentlyContinue).InstallLocation)"
If($InstallFolderProblem) { throw "-InstallFolder '$InstallFolder' cannot be used: $InstallFolderProblem." }
If([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) { throw 'Run Install.ps1 in a 64-bit PowerShell (use %SystemRoot%\sysnative\WindowsPowerShell\v1.0\powershell.exe from 32-bit agents).' }
Import-SelfXSecurityModule
$PowerShellRun = Get-SelfXPowerShell7Restart -ScriptPath $PSCommandPath -Bound $PSBoundParameters -Allowed @{ InstallFolder = 'Path'; TrustedSigner = 'TextList'; AllowHashMode = 'Switch'; ConfigOnly = 'Switch' }
If($PowerShellRun.Restart)
{
	$PowerShellChildExit = Start-SelfXPowerShell7 -Restart $PowerShellRun
	If($null -ne $PowerShellChildExit) { exit $PowerShellChildExit }
	$PowerShellRun.Line = 'PowerShell 7 could not be started. This run stays in Windows PowerShell 5.1.'
}
# One line for Install.log: which PowerShell runs the installation and why (a warning when it stays in Windows PowerShell 5.1).
$PowerShellRunLine = $(If($PSVersionTable.PSEdition -eq 'Desktop') { "Windows PowerShell $($PSVersionTable.PSVersion): $($PowerShellRun.Line)" } Else { $PowerShellRun.Line })
If($PSVersionTable.PSEdition -eq 'Desktop') { Write-Warning $PowerShellRunLine }
$IsAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
If(-not $IsAdmin) { throw 'Install.ps1 must run with administrator rights.' }
# The folders above the install folder, before the lock is created next to it.
$ParentProblem = Get-SelfXParentFolderProblem -InstallFolder $InstallFolder
If($ParentProblem) { throw "-InstallFolder '$InstallFolder' cannot be used: $ParentProblem. Nothing was changed." }
# One run at a time (also -ConfigOnly): the lock stays open until this process ends. Nothing has been changed on the device at this point.
$script:SelfXInstallLock = Enter-SelfXInstallLock -InstallFolder $InstallFolder
If($null -eq $script:SelfXInstallLock)
{
	Write-Output "Another run of Install.ps1 is in progress for '$InstallFolder'. Nothing was changed; the package is tried again later."
	exit $script:SelfXExitRetry
}
# Versions up to 3.1.2 lock the former folder: their package must not run at the same time either.
If($MoveFromFormer)
{
	$script:SelfXFormerLock = Enter-SelfXInstallLock -InstallFolder $FormerInstallFolder
	If($null -eq $script:SelfXFormerLock)
	{
		Write-Output "Another run of Install.ps1 is in progress for '$FormerInstallFolder'. Nothing was changed; the package is tried again later."
		exit $script:SelfXExitRetry
	}
}
$SelfXWindows = Test-SelfXWindowsSupport

# Mode -ConfigOnly: only the folder Config of an existing installation is replaced (Invoke-SelfXConfigOnly). The trust mode is the one
# of the anchor on the device: the anchor must exist and must not be changeable by users (Test-SelfXTrustAnchorState); the signers of the
# command line cannot widen it. The service, the programs, the shortcuts and the anchor are not touched; nothing is restarted.
If($ConfigOnly)
{
	$ConfigOnlyExit = $script:SelfXExitFailed
	$ConfigOnlyTranscript = $false
	Try
	{
		If($PSBoundParameters.ContainsKey('TrustedSigner') -or $AllowHashMode) { throw '-ConfigOnly cannot be combined with -TrustedSigner or -AllowHashMode: the trust anchor of the device is not changed. Nothing was changed.' }
		If(-not (Test-Path -LiteralPath $LogFolder -PathType Container)) { throw 'SelfX is not installed on this device (no folder ProgramData\SelfXService\Logs). Install the full package first. Nothing was changed.' }
		# Before the full package ran, a standard user can create ProgramData\SelfXService with a link in it (default rights of ProgramData): SYSTEM
		# writes the log only into the folder that the installation protected, and never through a link in the place of Logs.
		If(-not (Test-SelfXPrivateData -DataFolder $DataFolder) -or ((Get-Item -LiteralPath $LogFolder -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'The folder ProgramData\SelfXService is not protected as the installation leaves it. Install the full package first. Nothing was changed.' }
		Start-Transcript -Path (Join-Path $LogFolder 'Install.log') -Append | Out-Null
		$ConfigOnlyTranscript = $true
		If($PSVersionTable.PSEdition -eq 'Desktop') { Write-Warning $PowerShellRunLine } Else { Write-Output $PowerShellRunLine }
		Write-Output "Configuration update (-ConfigOnly) for '$InstallFolder'."
		$ConfigOnlyAnchor = Get-SelfXTrustAnchor
		If($null -eq $ConfigOnlyAnchor) { throw 'The trust anchor HKLM\SOFTWARE\SelfX\Trust is missing: the installed version is too old or SelfX is not installed. Install the full package first. Nothing was changed.' }
		If($ConfigOnlyAnchor.Mode -ceq 'Invalid') { throw 'The trust anchor HKLM\SOFTWARE\SelfX\Trust cannot be understood. Install the full package again. Nothing was changed.' }
		$AnchorProblem = Test-SelfXTrustAnchorState -Mode $ConfigOnlyAnchor.Mode -Signers @($ConfigOnlyAnchor.Signers)
		If($AnchorProblem) { throw "The trust anchor HKLM\SOFTWARE\SelfX\Trust is not safe ($AnchorProblem). Install the full package again. Nothing was changed." }
		# The installed helper needs the .NET runtime: checked before the first change.
		Write-Output ".NET runtime $(Assert-SelfXRuntime -Exe (Get-SelfXInstalledDeleteHelper -InstallFolder $InstallFolder)) checked."
		$ConfigOnlyResult = Invoke-SelfXConfigOnly -PackageFolder $PackageFolder -InstallFolder $InstallFolder -Anchor $ConfigOnlyAnchor
		Write-Output "SelfX configuration installed ($($ConfigOnlyResult.Files) files, trust mode $($ConfigOnlyResult.Mode), code version $($ConfigOnlyResult.Version) unchanged). The service and the programs were not restarted; an open SelfX window shows the new settings after it is closed and opened again."
		$ConfigOnlyExit = $script:SelfXExitSuccess
	}
	Catch { Write-Output "Configuration update failed: $($_.Exception.Message)"; $ConfigOnlyExit = Get-SelfXFailureExitCode }
	Finally { If($ConfigOnlyTranscript) { Stop-Transcript | Out-Null } }
	exit $ConfigOnlyExit
}

# Trust mode: Signature with -TrustedSigner, otherwise Hash. The list of signers comes from the command line (Intune), never from
# the package. An invalid list, a contradiction and a downgrade (the anchor on the device says Signature, -TrustedSigner is missing
# and -AllowHashMode was not given) stop here, before anything is changed.
$SignatureRequested = $PSBoundParameters.ContainsKey('TrustedSigner')
$AllowedSigners = @()
If($SignatureRequested) { $AllowedSigners = @(ConvertTo-SelfXTrustedSignerList -TrustedSigner $TrustedSigner) }
$InstalledAnchor = Get-SelfXTrustAnchor
$InstalledMode = $(If($null -eq $InstalledAnchor) { '' } Else { $InstalledAnchor.Mode })
# R3-R: after an interrupted update the next step goes back to the state in SelfXService.UpdateOld; its trust mode is the one to compare with
# (read only; the anchor of the device counts in every other case).
$InterruptedTrust = Get-SelfXInterruptedTrustMode -InstallFolder $InstallFolder -MaxBytes $UpdateStateMaxBytes
If($null -ne $InterruptedTrust) { $InstalledMode = $InterruptedTrust.Mode }
$TrustMode = Resolve-SelfXTrustMode -InstalledMode $InstalledMode -SignatureRequested $SignatureRequested -AllowHashMode ([bool]$AllowHashMode)
# Mode Signature: every program and script and both signed catalogs of the package, before anything on the device is changed
# (also before the data folder is prepared). A failure throws; nothing is written, also no log.
$VerifiedSignatures = $null
If($TrustMode -eq 'Signature') { $VerifiedSignatures = Test-SelfXPackageSignatures -PackageFolder $PackageFolder -AllowedThumbprint $AllowedSigners }

# R3-R: every check that changes nothing comes before the data folder is prepared: the programs of Bin, both lists of the package, the
# version, Tool_Config.xml (read without DTD) and PowerShell 7. A failure throws like the signature check (exit code 1, no log); the
# lines are written to Install.log after the transcript started.
$VerifiedBinaryHashes = Test-SelfXPrebuiltBinaries -BinFolder $BinFolder -PackageFolder $PackageFolder
$CheckedFiles = Test-SelfXFileManifest -PackageFolder $PackageFolder -SignedPackage:($TrustMode -eq 'Signature')
If($null -eq $CheckedFiles) { throw 'SelfX.Code.json and SelfX.Config.json are missing in the package: it has no version and its files cannot be checked. Build the package with tools\New-SelfXIntuneWin.ps1. Nothing was changed.' }
# The version of the code, from the checked list. Tool_Config.xml is a configuration file: the version is not read from it.
$ToolVersion = Get-SelfXPackageToolVersion -PackageFolder $PackageFolder
$ToolConfigFile = Join-Path $ConfigSource 'Tool_Config.xml'
If(-not (Test-Path -LiteralPath $ToolConfigFile -PathType Leaf)) { throw 'Config\Tool_Config.xml is missing in the package (old package layout or broken package). Nothing was changed.' }
$ToolConfig = Read-SelfXXmlFile -Path $ToolConfigFile
$null = Get-SelfXInstallTimeSettings -ToolConfig $ToolConfig
$PowerShell7 = Test-SelfXPowerShell7
# The .NET runtime: without it neither the helper below nor the service starts, so this is no warning as for PowerShell 7. Checked with the
# program that was just checked, before its first use. The installed version is untouched and keeps running.
Try { $RuntimeVersion = Assert-SelfXRuntime -Exe (Join-Path $BinFolder 'SelfXService.exe') }
Catch
{
	# The line also goes into Logs\Install.log, but only under the rule of -ConfigOnly (Start-SelfXCheckedTranscript); Intune shows only the exit code.
	$RuntimeTranscript = Start-SelfXCheckedTranscript
	Write-Output "Installation stopped: $($_.Exception.Message)"
	If($RuntimeTranscript) { Stop-Transcript | Out-Null }
	exit (Get-SelfXFailureExitCode)
}
$CheckLines = New-Object System.Collections.Generic.List[string]
$CheckLines.Add(".NET runtime $RuntimeVersion checked (place, rights, probe; before the data folder was prepared).")
$CheckLines.Add('Programs in Bin checked against the manifest (before the data folder was prepared).')
If($TrustMode -eq 'Signature') { $CheckLines.Add("Trust mode Signature: $($VerifiedSignatures.Files) programs and scripts are signed by an allowed signer; Config\SelfX.Config.cat and SelfX.Code.cat are signed and match the package (checked before the data folder was prepared). Allowed signers: $($AllowedSigners -join ', ').") }
ElseIf($InstalledMode -and ($InstalledMode -cne 'Hash')) { $CheckLines.Add("Trust mode Hash: the device was in the mode $InstalledMode; the change was allowed with -AllowHashMode.") }
Else { $CheckLines.Add('Trust mode Hash (no -TrustedSigner).') }
If($null -ne $InterruptedTrust) { $CheckLines.Add("An update did not finish on this device: its trust mode of before ('$($InterruptedTrust.Mode)') was compared with the package.") }
$CheckLines.Add("Package files checked against SelfX.Code.json and SelfX.Config.json ($CheckedFiles files; before the data folder was prepared).")

# Logs may contain script output; only SYSTEM and administrators can read them. F1: owner and rights of the folder are set first
# (a missing folder is created with them), then links and foreign-owned entries are deleted, all on one handle of the folder. The
# helper is the checked SelfXService.exe of the package.
# F34: the folder that an earlier run published is tried first, then the fixed ProgramData\SelfXService, then a new fallback
# ProgramData\SelfXService.<32 lower-case hexadecimal characters> (128 bits of the cryptographic random number generator). A folder that
# belongs to another account and cannot be replaced (a standard user created it before the installation and holds it open, gave it rules
# that shut out SYSTEM, or filled it with a tree too deep to remove) is left as it is and never used: nothing of SelfX goes there. The
# chosen name is published in HKLM\SOFTWARE\SelfX\Service (value DataFolder, Publish-SelfXDataFolder), which every reader checks
# (Get-SelfXDataRoot, SelfXService.ResolveDataFolder). F24: when no folder could be prepared and one of them ended at the time limit of
# the helper, the run ends with 1618 (try again later); otherwise with 1. No transcript yet: no folder is prepared.
$DataRoot = [Environment]::GetFolderPath('CommonApplicationData')
$DataCandidates = New-Object System.Collections.Generic.List[string]
$DataCandidates.Add($DataFolder)
$FixedDataFolder = Join-Path $DataRoot 'SelfXService'
If(-not [string]::Equals($DataFolder, $FixedDataFolder, [StringComparison]::OrdinalIgnoreCase)) { $DataCandidates.Add($FixedDataFolder) }
$DataCandidates.Add((Join-Path $DataRoot (New-SelfXFallbackDataName)))
$DataFailures = New-Object System.Collections.Generic.List[string]
$DataTransient = $false
$DataReady = $false
ForEach($DataFolder in @($DataCandidates))
{
	$script:SelfXTransientFailure = $false
	Try { Initialize-SelfXDataFolder -Path $DataFolder -SafeDeleteExe (Join-Path $BinFolder 'SelfXService.exe'); $DataReady = $true }
	Catch
	{
		If($script:SelfXTransientFailure) { $DataTransient = $true }
		$DataFailures.Add("$DataFolder`: $($_.Exception.Message)")
	}
	If($DataReady) { break }
}
If(-not $DataReady)
{
	If($DataTransient)
	{
		Write-Output "Installation stopped: no data folder could be prepared ($($DataFailures -join ' | ')). Try again later; nothing was installed."
		exit $script:SelfXExitRetry
	}
	throw "No data folder could be prepared: $($DataFailures -join ' | ')"
}
$script:SelfXTransientFailure = $false
$LogFolder = Join-Path $DataFolder 'Logs'
$CheckLines.Add("Data folder $DataFolder prepared ($(Publish-SelfXDataFolder -DataFolder $DataFolder)).")
If($DataFailures.Count) { $CheckLines.Add("Not used as the data folder (it belongs to another account or could not be prepared): $($DataFailures -join ' | ')") }
New-Item -ItemType Directory -Path $LogFolder -Force | Out-Null
# The SelfX window, the status icon and the user actions log as the user into Logs\Users\<SID> (SelfXLog.ps1).
# Users may only create their own folder (CREATOR OWNER = full control on it); they cannot list the Users
# folder or read the folders of other users.
$UserLogFolder = Join-Path $LogFolder 'Users'
New-Item -ItemType Directory -Path $UserLogFolder -Force | Out-Null
Initialize-SelfXUserLogFolder -Path $UserLogFolder
Start-Transcript -Path (Join-Path $LogFolder 'Install.log') -Append | Out-Null
If($PSVersionTable.PSEdition -eq 'Desktop') { Write-Warning $PowerShellRunLine } Else { Write-Output $PowerShellRunLine }
If($SelfXWindows.Kind -eq 'Server') { Write-Output "Windows Server build $($SelfXWindows.Build): SelfX works as on a terminal server (mode TerminalServer)." }
Else { Write-Output "Windows 11 build $($SelfXWindows.Build): SelfX works in the mode Client." }
ForEach($Line in $CheckLines) { Write-Output $Line }

Try
{
	Write-Output "Installing SelfX $ToolVersion to '$InstallFolder'."
	If($PowerShell7.Ready) { Write-Output "PowerShell $($PowerShell7.Version) found (machine-wide)." }
	Else { Write-Warning "$($PowerShell7.Reason) The installation continues." }

	# R3: the update has a way back. The new version is copied and checked next to the install folder while the old one keeps running; only
	# then the service is stopped and App and Config are exchanged by renames. A failure after that puts the old version back (files, trust
	# anchor, Apps & Features, service) and the status icon is started again; a run that stopped (power loss) is finished or undone at the
	# next start (Restore-SelfXInterruptedUpdate). Paths stay the same: InstallFolder\App\SelfX.exe and SelfXService.exe.
	$LauncherExe = Join-Path $AppFolder 'SelfX.exe'
	# The delete helper for the work folders: the checked SelfXService.exe of the package (as for the data folder).
	$PackageDeleteHelper = Join-Path $BinFolder 'SelfXService.exe'
	$Steps = @{
		StopService = { Stop-SelfXService -Name $ServiceName }
		StopProcesses = {
			$script:SelfXProcessesStopped = $true
			Stop-SelfXInstallProcess -InstallFolder $InstallFolder
			# The program of the former folder: only below its own folders, never a program of somebody else next to them.
			If($MoveFromFormer -and (Test-SelfXFormerProgram -Folder $FormerInstallFolder)) { ForEach($Part in @('App', 'Config', 'System')) { Stop-SelfXInstallProcess -InstallFolder (Join-Path $FormerInstallFolder $Part) } }
		}
		# The update stopped before anything was moved: the service of before runs again (it was only stopped).
		StartService = { If(Get-Service -Name $ServiceName -ErrorAction SilentlyContinue) { Start-Service -Name $ServiceName } }
		Apply = { Install-SelfXRegistration -ServiceName $ServiceName -ServiceDisplayName $ServiceDisplayName -InstallFolder $InstallFolder -TrustMode $TrustMode -AllowedSigners $AllowedSigners -ToolVersion $ToolVersion -ToolConfig $ToolConfig -UninstallKey $UninstallKey -PowerShellExe $PowerShellExe -LegacyShortcutName $LegacyShortcutName -WaitSeconds $ServiceDeleteWaitSeconds -WindowsKind $SelfXWindows.Kind }
		Revert = { param($Saved) Restore-SelfXRegistration -Saved $Saved -UninstallKey $UninstallKey }
		RestoreService = {
			param($Saved)
			If($Saved.Readable -and ($Saved.Layout -ceq 'Former')) { Restore-SelfXFormerRegistration -Saved $Saved -FormerFolder $FormerInstallFolder -InstallFolder $InstallFolder -ServiceName $ServiceName -ServiceDisplayName $ServiceDisplayName -UninstallKey $UninstallKey -PowerShellExe $PowerShellExe -LegacyShortcutName $LegacyShortcutName -NewShortcutName (Get-SelfXInstallTimeSettings -ToolConfig $ToolConfig).Shortcut_Name -WaitSeconds $ServiceDeleteWaitSeconds -WindowsKind $SelfXWindows.Kind }
			Else { Restore-SelfXService -Saved $Saved -ServiceName $ServiceName -ServiceDisplayName $ServiceDisplayName -InstallFolder $InstallFolder -WaitSeconds $ServiceDeleteWaitSeconds -WindowsKind $SelfXWindows.Kind }
		}
		ServiceStatus = { Get-SelfXServiceStatus -Name $ServiceName }
	}
	$script:SelfXProcessesStopped = $false
	$ExchangeDone = $false
	Try
	{
		# R3-N3: inside the Try, so the status icon starts again also when the run that finishes an interrupted update fails after it ended
		# the SelfX processes.
		# A run that stopped in the middle is finished or undone first (the version of before comes back; then this package is installed).
		$Interrupted = Restore-SelfXInterruptedUpdate -InstallFolder $InstallFolder -SafeDeleteExe $PackageDeleteHelper -Steps $Steps -Attempts $UpdateMoveAttempts -DelaySeconds $UpdateMoveDelaySeconds -MaxBytes $UpdateStateMaxBytes
		If($Interrupted -ne 'Clean') { Write-Output "Work folders of an interrupted update found: $Interrupted." }
		# What the way back writes again: the layout, the anchor and the version in Apps & Features of the installed version (read after the step above).
		$SavedAnchor = Get-SelfXTrustAnchor
		If($SavedAnchor -and (@('Hash', 'Signature') -cnotcontains $SavedAnchor.Mode)) { $SavedAnchor = $null }
		$SavedVersion = "$((Get-ItemProperty -Path $UninstallKey -Name DisplayVersion -ErrorAction SilentlyContinue).DisplayVersion)"
		If($SavedVersion -notmatch '^[0-9A-Za-z.\-]{1,30}\z') { $SavedVersion = '' }
		$Saved = [pscustomobject]@{
			Layout         = (Get-SelfXInstallLayout -InstallFolder $InstallFolder)
			Mode           = $(If($SavedAnchor) { $SavedAnchor.Mode } Else { '' })
			Signers        = $(If($SavedAnchor) { @($SavedAnchor.Signers) } Else { @() })
			DisplayVersion = $SavedVersion
		}
		If(Test-SelfXUninstallRest -Layout $Saved.Layout -InstallFolder $InstallFolder -ServicePath "$((Get-SelfXServiceConfig -Name $ServiceName).Path)" -RegisteredFolder "$((Get-ItemProperty -Path $UninstallKey -Name InstallLocation -ErrorAction SilentlyContinue).InstallLocation)")
		{
			$Saved.Layout = 'None'
			Write-Output "'$InstallFolder' holds the rest of an uninstallation that was not finished. It is replaced."
		}
		# A new install folder while the version of before still runs in the former one: the way back registers that version again.
		If($MoveFromFormer -and ($Saved.Layout -ceq 'None')) { $Saved.Layout = Get-SelfXFormerLayout -FormerFolder $FormerInstallFolder -ServiceName $ServiceName }
		If($Saved.Layout -ceq 'Former') { Write-Output "The installed version is in '$FormerInstallFolder': SelfX moves to '$InstallFolder'. The former files are removed at the end." }
		If($Saved.Layout -eq 'Old') { Write-Output 'Update from a version before 3.1.0: a failure after the exchange puts the files back; its service may have to be installed again.' }
		$InstalledFiles = Invoke-SelfXPayloadExchange -PackageFolder $PackageFolder -InstallFolder $InstallFolder -SafeDeleteExe $PackageDeleteHelper -Steps $Steps -Saved $Saved -SignedPackage:($TrustMode -eq 'Signature') -Verified $VerifiedSignatures -Attempts $UpdateMoveAttempts -DelaySeconds $UpdateMoveDelaySeconds -MaxBytes $UpdateStateMaxBytes
		Write-Output "Installed App (code, licence texts, SelfXService.exe, SelfX.exe, audio, disturb, native and search libraries from Bin) and Config (configuration); files checked against App\SelfX.Code.json and Config\SelfX.Config.json ($InstalledFiles files)."
		If($TrustMode -eq 'Signature') { Write-Output 'Installed lists and catalogs (App\SelfX.Code.cat, Config\SelfX.Config.cat) are the ones of the signed package.' }
		$ExchangeDone = $true
	}
	Finally
	{
		# The status icon of the installed version (new, or the one of before after the way back), when its Run entry is there. Not when the
		# update stopped before any SelfX process was ended (the running icon stays).
		$RunEntry = [bool](Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' -Name 'SelfXTray' -ErrorAction SilentlyContinue)
		# After a way back to the former folder the icon of that version.
		If(-not $ExchangeDone -and $MoveFromFormer -and -not (Test-Path -LiteralPath $LauncherExe -PathType Leaf) -and (Test-SelfXFormerProgram -Folder $FormerInstallFolder)) { $LauncherExe = Join-Path $FormerInstallFolder 'App\SelfX.exe' }
		If(Test-SelfXTrayRestart -Exchanged $ExchangeDone -ProcessesStopped $script:SelfXProcessesStopped -LauncherPresent (Test-Path -LiteralPath $LauncherExe -PathType Leaf) -RunEntryPresent $RunEntry)
		{
			ForEach($Line in (Start-SelfXTrayInSession -LauncherExe $LauncherExe -BinFolder $BinFolder -VerifiedBinaryHashes $VerifiedBinaryHashes)) { Write-Output $Line }
		}
	}

	# The new version runs. What a version up to 3.1.2 left in its former folders is removed (its logs stay). A failure is a line in the log
	# and no failure of the installation; the next run tries again.
	If($MoveFromFormer -and (Test-SelfXFormerProgram -Folder $FormerInstallFolder)) { ForEach($Line in @(Remove-SelfXFormerShortcut -FormerFolder $FormerInstallFolder -Folder @((Join-Path $env:PUBLIC 'Desktop'), (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs')))) { Write-Output $Line } }
	$FormerDelete = { param($Path) Invoke-SelfXSafeDelete -Exe $PackageDeleteHelper -Arguments @("/removetree:$Path"); If(Test-Path -LiteralPath $Path) { throw "'$Path' is still there." } }
	ForEach($Line in @(Remove-SelfXFormerInstallation -Folder $FormerInstallFolder -DataFolder $FormerDataFolder -Delete $FormerDelete -DataOnly:(-not $MoveFromFormer))) { Write-Output $Line }

	Write-Output "SelfX $ToolVersion installed. Service '$ServiceName' status: $((Get-Service -Name $ServiceName).Status)."
	$ExitCode = $script:SelfXExitSuccess
}
Catch
{
	Write-Output "Installation failed: $($_.Exception.Message)"
	$ExitCode = Get-SelfXFailureExitCode
}
Finally
{
	Stop-Transcript | Out-Null
}
exit $ExitCode
