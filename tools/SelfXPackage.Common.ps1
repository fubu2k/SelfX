<#
.SYNOPSIS
    Shared functions of the SelfX package tools: file classes, the two file lists and the digest of a list.

.DESCRIPTION
    Dot-sourced by tools\New-SelfXIntuneWin.ps1 and by the tests. The file only defines functions; it changes nothing
    when it is dot-sourced.

    Every file that Install.ps1 installs belongs to exactly one class (docs\Architecture.md):
      Code    The programs, the libraries and the scripts, language files and images of the project. They are the same for
              every company and are listed in SelfX.Code.json.
      Config  The settings files (Tool_Config.xml, Issues_List.xml, Health_Config.xml, Ticket_Config.xml,
              Network_Test_Config.xml), everything below Branding, own scripts and language files of the company in
              Scripts_to_run, HealthChecks and Languages, and the text overrides Texts\<culture>.xml. They are listed in
              SelfX.Config.json.
    Get-SelfXFileClass is the one place of this rule. A file that no rule knows is an error (fail closed). Install.ps1 and
    SelfXService.cs cannot load this file (it is not part of the package); they apply the placement rule
    Test-SelfXListPlacement in their own copy, and the tests check that all copies give the same answers.

    SelfX.Code.json and SelfX.Config.json have the format of the former SelfX.Files.json: ManifestVersion 1 and Files (relative
    name with '/' -> SHA256). SelfX.Code.json also has ToolVersion; it has no build time, so the same package contents always
    give the same bytes. SelfX.Config.json also has ConfigRevision (UTC time of the packaging run).

    The version is a property of the code: it comes from the file 'SelfX Service\Version.txt' of the repository (one line, read by
    Get-SelfXVersionFromFile) and is written only into SelfX.Code.json. Tool_Config.xml does not carry it any more, so a change of
    the version changes no configuration file and a change of the configuration does not change the version.

    Layout of the package (ConvertTo-SelfXPackageLayout; the repository keeps the folder Sources):
      App\     the code files of Sources (names unchanged), the licence texts in App\Licenses (Add-SelfXLicenseFolder: the texts of
               Bin\Licenses written by the build, LICENSE.md, NOTICE.md, NOTICE.en.md and THIRD-PARTY-NOTICES.txt of the repository) and SelfX.Code.json
      Config\  the configuration files of Sources (names unchanged) and SelfX.Config.json
      Bin\, Service\*.cs, Service\SelfXService\*.cs, Install.ps1, Uninstall.ps1, Detection.ps1 stay at the top of the package. Install.ps1 installs App\, the
      programs and libraries of Bin and Uninstall.ps1 into %ProgramFiles%\SelfXService\App and Config\ into %ProgramFiles%\SelfXService\Config.
    The names in both lists are relative to their own folder (App or Config), so they are the same as before.

.NOTES
    Name    : SelfXPackage.Common.ps1
    Package : tools
    Context : Build machine (administrator of the package; not installed, not shipped)
    Version : 3.1.14
    Works in Windows PowerShell 5.1 and PowerShell 7.

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    1.0.0    2026-11-27  fubu2k               Initial version: file classes, SelfX.Code.json, SelfX.Config.json, digest and Detection.ps1 writer
    1.1.0    2026-11-27  fubu2k               The version comes from Version.txt (Get-SelfXVersionFromFile) and is written only into SelfX.Code.json;
                                              SelfX.Config.json has ConfigRevision (UTC time of the run) instead of BuiltUtc
    3.1.0    2026-11-27  fubu2k               Package layout App\ and Config\ (ConvertTo-SelfXPackageLayout); the lists are written into
                                              App\SelfX.Code.json and Config\SelfX.Config.json; SelfXPaths.ps1 is a file of the project
    3.1.0    2026-11-27  fubu2k               Text overrides: Texts/<culture>.xml is a configuration file; nothing below Texts may be in SelfX.Code.json
    3.1.0    2026-11-27  fubu2k               One-step build (Invoke-SelfXPackageBuild): Copy-SelfXPayloadPackage, Test-SelfXPayloadFolder, New-SelfXPayloadFromRepository,
                                              Assert-SelfXIntuneWinTool, New-SelfXIntuneWinFile
    3.1.0    2026-11-27  fubu2k               Configuration package: New-SelfXConfigManifest -MinCodeVersion (writes MinCodeVersion, reads only the folder Config),
                                              Get-SelfXConfigFolderHashes, Convert-SelfXPackageToConfigOnly; New-SelfXDetectionScript -Kind (Full,
                                              FullWithoutConfig, ConfigOnly)
    3.1.0    2026-11-27  fubu2k               Code files SelfX_Device_FreeSpace.ps1 and SelfX_Device_FreeSpaceUser.ps1 (free up space)
    3.1.0    2026-11-27  fubu2k               Code file SelfXEnvironment.ps1 (Environment_Mode)
    3.1.0    2026-11-28  fubu2k               Code file SelfXDisturb.ps1 (warning before disruptive actions)
    3.1.0    2026-11-28  fubu2k               Library Disturb/SelfXDisturb.dll (Bin\Disturb) is part of the package entries and of the required binaries
    3.1.0    2026-11-28  fubu2k               Code file UserName.ps1 (greeting with the first name)
    3.1.0    2026-11-28  fubu2k               Code file SelfXNative.ps1 and library Native/SelfXNative.dll (Bin\Native, native calls of the window and the
                                              status icon) are part of the package entries and of the required binaries
    3.1.0    2026-11-29  fubu2k               Code file SelfXSearch.ps1 and library Search/SelfXSearch.dll (Bin\Search, state of the Windows Search catalog) are
                                              part of the package entries and of the required binaries
    3.1.0    2026-11-28  fubu2k               Code file DiagnosticPayload.ps1 (payload of the on-premises AI interface)
    3.1.0    2026-11-29  fubu2k               Settings file Assist_Config.xml (class Config) and code file AssistPolicy.ps1
    3.1.0    2026-11-29  fubu2k               Program Assist/SelfX.Assist.exe (Bin\Assist, MCP client of the AI help) and code file AssistHelper.ps1 are part of
                                              the package entries and of the required binaries
    3.1.0    2026-11-29  fubu2k               On-premises AI interface removed: no Assist_Config.xml, Assist/SelfX.Assist.exe, AssistHelper.ps1 and
                                              AssistPolicy.ps1 and DiagnosticPayload.ps1; Bin\Assist is no longer read
    3.1.0    2026-11-29  fubu2k               Code file Scripts_to_run/SelfX_Updates_Install.ps1 removed (the row Updates opens the Settings app)
    3.1.0    2026-11-29  fubu2k               Windows SDK projection removed: no WinRT/<name>.dll (pattern and Bin\WinRT gone), code files SelfXWinRT.ps1 and
                                              UserName.ps1 removed; licence texts Licenses/<name> (fixed list $script:SelfXLicenseFileNames, class Code) staged
                                              by Add-SelfXLicenseFolder from Bin\Licenses (checked against SelfX.Binaries.json) and the repository root
    3.1.0    2026-11-30  fubu2k               Code file SelfX_Styles.xaml (shared accents and shapes of the status icon)
    3.1.0    2026-11-29  fubu2k               Code file Scripts_to_run/SelfX_Search_ResetIndex.ps1 (repair of the row Windows search)
    3.1.0    2026-11-30  fubu2k               Code file SelfXFlow.ps1 (guided run of a solution in the window)
    3.1.1    2026-12-01  fubu2k               Licence text Licenses/dotnet-library.LICENSE.txt (Microsoft .NET Library License)
    3.1.1    2026-12-01  fubu2k               Licence text Licenses/THIRD-PARTY-NOTICES.txt from the root of the repository (list, root files, payload archive)
    3.1.1    2026-12-02  fubu2k               Invoke-SelfXWindowsPowerShell: child process of Windows PowerShell 5.1 without PSModulePath (B7)
    3.1.1    2026-12-03  fubu2k               Code files SelfXPrivacy.ps1 and SelfXOwnRuns.ps1 (privacy filter and own actions of the device logs report)
    3.1.2    2026-12-04  fubu2k               E2 (R6b): the exit code block of Install.ps1 and Uninstall.ps1 (0 success, 1618 retry, 1 failed); a test compares the three copies
    3.1.3    2026-12-04  fubu2k               R6b-R5, R6b-R8, R6b-R10: comment of the exit code block (folder in use, sc.exe, interrupted update, unhandled exception)
    3.1.4    2026-12-04  fubu2k               R4: code file SelfXPolicy.ps1 (policies of SelfX, HKLM\SOFTWARE\Policies\SelfX)
    3.1.5    2026-12-05  fubu2k               Licence texts in every package: Test-SelfXPayloadFolder refuses a payload without one of the licence texts of
                                              $script:SelfXLicenseFileNames in App\SelfX.Code.json; Convert-SelfXPackageToConfigOnly moves App\Licenses to
                                              Licenses at the top of the configuration package (exactly the listed texts, fail closed)
    3.1.6    2026-12-05  fubu2k               R7: sources of a program ($script:SelfXProgramSources): a file Service/<name>.cs or the folder Service/SelfXService
                                              (all .cs files in it, Get-SelfXProgramSourceFiles); Assert-SelfXProgramSources compares them with
                                              Bin\SelfX.Binaries.json (also a listed source of the folder that is missing); Test-SelfXPayloadFolder uses it and
                                              takes the required programs from the same list
    3.1.7    2026-12-06  fubu2k               F4/F55: New-SelfXPrivateFolder (created with its protected rights in one step), Test-SelfXPrivateTree (no link, owner
                                              and rights of every entry) and Remove-SelfXTreeNoLink (a link is removed, never followed; \\?\ paths)
    3.1.8    2026-12-08  fubu2k               Comments only: folders ProgramFiles\SelfXService and ProgramData\SelfXService
    3.1.9    2026-12-08  fubu2k               F9: code file SelfX_Printer_ClearQueue.ps1 (print queue)
    3.1.10   2026-12-09  fubu2k               Comment of the exit codes: a missing or too old .NET runtime is transient
    3.1.11   2026-12-10  fubu2k               F12: code file SelfX_Keyboard_ResetLayout.ps1 (keyboard layout)
    3.1.12   2026-12-13  fubu2k               F24: the exit code block names the time limit of the delete helper (the same text as in Install.ps1 and
                                              Uninstall.ps1)
    3.1.13   2026-12-25  fubu2k               New-SelfXIntuneWinFile runs a private copy of IntuneWinAppUtil.exe whose signature is checked
                                              directly before the start; files next to the original have no effect
    3.1.14   2026-12-28  fubu2k               Code file SelfX_Account_RepairSignIn.ps1 (repeated sign-in prompts)
#>

# R7: the programs of Bin and their sources (relative to the package folder, '/' as separator). A source is a file Service/<name>.cs or
# a folder Service/<name>: then every .cs file directly in that folder is built into the program (the service is one partial class in
# several files). Same list as $Expected in Test-SelfXPrebuiltBinaries of Install.ps1 and $Programs of tools\Build-SelfXBinaries.ps1.
$script:SelfXProgramSources = [ordered]@{
    'SelfXService.exe'         = 'Service/SelfXService'
    'SelfX.exe'                = 'Service/SelfXLauncher.cs'
    'SelfXSessionStarter.dll'  = 'Service/SelfXSessionStarter.cs'
    'Audio/SelfXAudio.dll'     = 'Service/SelfXAudio.cs'
    'Disturb/SelfXDisturb.dll' = 'Service/SelfXDisturb.cs'
    'Native/SelfXNative.dll'   = 'Service/SelfXNative.cs'
    'Search/SelfXSearch.dll'   = 'Service/SelfXSearch.cs'
}

# Names (relative to the installation folder, '/' as separator) of the settings files.
$script:SelfXConfigFileNames = @('Health_Config.xml', 'Issues_List.xml', 'Network_Test_Config.xml', 'Ticket_Config.xml', 'Tool_Config.xml')

# Licence texts of the third-party code and of SelfX, installed into App\Licenses (Add-SelfXLicenseFolder). The names are fixed: a new
# package in a lock file gives a new <package id>.LICENSE.txt, and the build of the package stops until the name is added here.
$script:SelfXLicenseFileNames = @(
    'Licenses/LICENSE.md', 'Licenses/NOTICE.en.md', 'Licenses/NOTICE.md', 'Licenses/THIRD-PARTY-NOTICES.txt',
    'Licenses/System.Diagnostics.EventLog.LICENSE.txt', 'Licenses/System.ServiceProcess.ServiceController.LICENSE.txt',
    'Licenses/dotnet-runtime.LICENSE.TXT', 'Licenses/dotnet-runtime.THIRD-PARTY-NOTICES.TXT', 'Licenses/dotnet-library.LICENSE.txt'
)
# The licence texts that the build writes into Bin\Licenses (the others come from the root of the repository).
$script:SelfXRepositoryLicenseFiles = @('LICENSE.md', 'NOTICE.en.md', 'NOTICE.md', 'THIRD-PARTY-NOTICES.txt')

# Names of all files of the project that are installed and are code (the programs come from Bin, the rest from Sources).
# A new file of the project has to be added here; the tests fail until it is.
$script:SelfXCodeFileNames = @(
    'Audio/SelfXAudio.dll', 'Branding.ps1', 'CopilotClipboard.ps1', 'CopilotFacts.ps1', 'CopilotPrompt.ps1',
    'Disturb/SelfXDisturb.dll', 'HealthChecks/Check-Compliance.ps1', 'HealthStatus.ps1', 'Languages/ar.xml', 'Languages/bn.xml',
    'Languages/de.xml', 'Languages/en.xml', 'Languages/es.xml', 'Languages/fa.xml', 'Languages/fr.xml',
    'Languages/hi.xml', 'Languages/id.xml', 'Languages/it.xml', 'Languages/ja.xml', 'Languages/ko.xml',
    'Languages/nl.xml', 'Languages/pl.xml', 'Languages/pt.xml', 'Languages/ru.xml', 'Languages/sw.xml',
    'Languages/th.xml', 'Languages/tr.xml', 'Languages/uk.xml', 'Languages/ur.xml', 'Languages/vi.xml',
    'Languages/zh-Hans.xml', 'Languages/zh-Hant.xml', 'Localization.ps1', 'Native/SelfXNative.dll', 'Repair.ico',
    'Scripts_to_run/Collect-DeviceLogs.ps1', 'Scripts_to_run/SelfX_Account_RepairSignIn.ps1', 'Scripts_to_run/SelfX_Apps_RetryInstall.ps1',
    'Scripts_to_run/SelfX_Audio_Restore.ps1', 'Scripts_to_run/SelfX_Browser_ClearChromeCache.ps1',
    'Scripts_to_run/SelfX_Browser_ClearEdgeCache.ps1', 'Scripts_to_run/SelfX_Browser_ClearFirefoxCache.ps1',
    'Scripts_to_run/SelfX_Citrix_RestartWorkspace.ps1', 'Scripts_to_run/SelfX_Defender_QuickScan.ps1',
    'Scripts_to_run/SelfX_Defender_UpdateSignature.ps1', 'Scripts_to_run/SelfX_Device_AirePlaneMode.ps1',
    'Scripts_to_run/SelfX_Device_BringWindowsBack.ps1', 'Scripts_to_run/SelfX_Device_ClearCache.ps1',
    'Scripts_to_run/SelfX_Device_CollectLogs.ps1', 'Scripts_to_run/SelfX_Device_CollectSessionLogs.ps1', 'Scripts_to_run/SelfX_Device_DeviceSlow.ps1',
    'Scripts_to_run/SelfX_Device_FreeSpace.ps1', 'Scripts_to_run/SelfX_Device_FreeSpaceUser.ps1',
    'Scripts_to_run/SelfX_Device_GpUpdate.ps1', 'Scripts_to_run/SelfX_Device_Restart.ps1',
    'Scripts_to_run/SelfX_Device_SyncTime.ps1', 'Scripts_to_run/SelfX_Excel_NewInstance.ps1',
    'Scripts_to_run/SelfX_Excel_Reboot.ps1', 'Scripts_to_run/SelfX_Intune_RestartService.ps1', 'Scripts_to_run/SelfX_Keyboard_ResetLayout.ps1',
    'Scripts_to_run/SelfX_Office_ResetLicence.ps1', 'Scripts_to_run/SelfX_OneDrive_CHKDSK.ps1',
    'Scripts_to_run/SelfX_OneDrive_Reboot.ps1', 'Scripts_to_run/SelfX_OneDrive_Reset.ps1',
    'Scripts_to_run/SelfX_OneDrive_Run.ps1', 'Scripts_to_run/SelfX_Outlook_CleanAutoComplete.ps1',
    'Scripts_to_run/SelfX_Outlook_Reboot.ps1', 'Scripts_to_run/SelfX_Outlook_TeamsAddIn.ps1',
    'Scripts_to_run/SelfX_Poste_WSReset.ps1', 'Scripts_to_run/SelfX_Printer_ClearQueue.ps1', 'Scripts_to_run/SelfX_Search_ResetIndex.ps1', 'Scripts_to_run/SelfX_Teams_Reboot.ps1',
    'Scripts_to_run/SelfX_Teams_ResetCache.ps1',
    'Scripts_to_run/SelfX_Word_Reboot.ps1', 'Search/SelfXSearch.dll', 'SelfX.exe', 'SelfXAudio.ps1', 'SelfXDefender.ps1',
    'SelfXDeviceSecurity.ps1', 'SelfXDisturb.ps1', 'SelfXEnvironment.ps1', 'SelfXFlow.ps1', 'SelfXLog.ps1', 'SelfXNative.ps1', 'SelfXNetwork.ps1', 'SelfXOffice.ps1', 'SelfXOwnRuns.ps1', 'SelfXPaths.ps1', 'SelfXPolicy.ps1', 'SelfXPrivacy.ps1', 'SelfXSearch.ps1', 'SelfXService.exe',
    'SelfXServiceClient.ps1', 'SelfXWindows.ps1', 'SelfX_Styles.xaml', 'SelfX_Tray.ps1', 'Self_X.ps1',
    'SessionReport.ps1', 'SupportLinks.ps1', 'SupportReport.ps1', 'SystemInfo.ps1', 'TicketMail.ps1', 'TicketSend.ps1', 'Uninstall.ps1',
    'icon_systray.ico', 'logo.png'
) + $script:SelfXLicenseFileNames

# One file name of a list: plain relative names, never '.' or '..' as a segment.
$script:SelfXListedNamePattern = '^[A-Za-z0-9_][A-Za-z0-9_ .()\-]*(/[A-Za-z0-9_][A-Za-z0-9_ .()\-]*)*$'

# F4/F55: folders of the build machine. Another account of the machine may be able to write next to the output folder (for example in a folder
# made below C:\ or on a share) and plant a junction in a tree that the tools delete later; Remove-Item -Recurse -Force of Windows PowerShell
# 5.1 follows it. The tools therefore create their folders private from the first moment and delete only private trees, without following a
# link. Accounts by SID: the account of this process, SYSTEM (S-1-5-18) and the administrators (S-1-5-32-544).
function Get-SelfXPrivateTreeSids {
    return @([Security.Principal.WindowsIdentity]::GetCurrent().User.Value, 'S-1-5-18', 'S-1-5-32-544')
}

# Owner and rights of one file or folder, read for the item itself (a link is not followed by the callers: they refuse it before).
function Get-SelfXItemSecurity {
    param([Parameter(Mandatory = $true)][IO.FileSystemInfo]$Item)
    $sections = [Security.AccessControl.AccessControlSections]'Owner, Access'
    if ($PSVersionTable.PSEdition -eq 'Core') {
        if ($Item -is [IO.DirectoryInfo]) { return [IO.FileSystemAclExtensions]::GetAccessControl([IO.DirectoryInfo]$Item, $sections) }
        return [IO.FileSystemAclExtensions]::GetAccessControl([IO.FileInfo]$Item, $sections)
    }
    if ($Item -is [IO.DirectoryInfo]) { return [IO.Directory]::GetAccessControl($Item.FullName, $sections) }
    return [IO.File]::GetAccessControl($Item.FullName, $sections)
}

# True when the folder and every entry below it is no link (junction, symbolic link, other reparse point), is owned by the account of this
# process, SYSTEM or the administrators, and gives no other SID a right to change it (write, append, delete, change rights or owner; the generic
# rights too; every allow rule counts). Links are never followed. A tree that cannot be read completely is not private.
function Test-SelfXPrivateTree {
    param([Parameter(Mandatory = $true)][string]$Path)
    try {
        $trusted = Get-SelfXPrivateTreeSids
        $root = New-Object IO.DirectoryInfo ('\\?\' + [IO.Path]::GetFullPath($Path).TrimEnd('\'))
        if (-not $root.Exists) { return $false }
        $pending = New-Object 'System.Collections.Generic.Stack[IO.FileSystemInfo]'
        $pending.Push($root)
        while ($pending.Count -gt 0) {
            $item = $pending.Pop()
            if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { return $false }
            $acl = Get-SelfXItemSecurity -Item $item
            $owner = $acl.GetOwner([Security.Principal.SecurityIdentifier])
            if ($null -eq $owner -or $trusted -notcontains $owner.Value) { return $false }
            foreach ($rule in $acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])) {
                if ($rule.AccessControlType -ne [Security.AccessControl.AccessControlType]::Allow) { continue }
                # WriteData, AppendData, WriteExtendedAttributes, DeleteSubdirectoriesAndFiles, WriteAttributes, Delete, ChangePermissions,
                # TakeOwnership and the generic rights MAXIMUM_ALLOWED, GENERIC_ALL, GENERIC_WRITE.
                if (([int]$rule.FileSystemRights -band 0x520D0156) -eq 0) { continue }
                if ($trusted -contains $rule.IdentityReference.Value) { continue }
                return $false
            }
            if ($item -is [IO.DirectoryInfo]) { foreach ($child in $item.EnumerateFileSystemInfos()) { $pending.Push($child) } }
        }
        return $true
    } catch { return $false }
}

# Creates a new folder that only the account of this process, SYSTEM and the administrators can open (protected, inherited by everything below
# it). The folder gets these rights when it is created (no moment with the rights of the parent). Stops when the path exists or the new folder
# is not private (for example when another account created the name first).
function New-SelfXPrivateFolder {
    param([Parameter(Mandatory = $true)][string]$Path)
    $full = [IO.Path]::GetFullPath($Path).TrimEnd('\')
    if (Test-Path -LiteralPath $full) { throw "The folder exists already: $full" }
    $security = New-Object Security.AccessControl.DirectorySecurity
    $security.SetAccessRuleProtection($true, $false)
    $inherit = [Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit'
    foreach ($sid in (Get-SelfXPrivateTreeSids)) {
        $identity = New-Object Security.Principal.SecurityIdentifier $sid
        $rule = New-Object Security.AccessControl.FileSystemAccessRule($identity, [Security.AccessControl.FileSystemRights]::FullControl, $inherit, [Security.AccessControl.PropagationFlags]::None, [Security.AccessControl.AccessControlType]::Allow)
        $security.AddAccessRule($rule)
    }
    if ($PSVersionTable.PSEdition -eq 'Core') { $null = [IO.FileSystemAclExtensions]::Create((New-Object IO.DirectoryInfo $full), $security) }
    else { $null = [IO.Directory]::CreateDirectory($full, $security) }
    if (-not (Test-SelfXPrivateTree -Path $full)) { throw "The folder is not private (another account owns it or may change it): $full" }
    return $full
}

# Deletes a folder and everything below it without following a link: a junction or symbolic link below it is removed itself (its target stays);
# only real folders are entered. Full paths with the \\?\ prefix, so Windows does not change a name with trailing spaces or dots. Use it only
# for a tree that Test-SelfXPrivateTree accepted: there no other account can swap a folder for a link between the listing and the delete.
function Remove-SelfXTreeNoLink {
    param([Parameter(Mandatory = $true)][string]$Path)
    if ($Path -notmatch '^[A-Za-z]:\\[^\\]') { throw "Only a full local path below a drive root is deleted: $Path" }
    $full = [IO.Path]::GetFullPath($Path).TrimEnd('\')
    $root = New-Object IO.DirectoryInfo ('\\?\' + $full)
    if (-not $root.Exists) {
        $file = New-Object IO.FileInfo ('\\?\' + $full)
        if ($file.Exists) { throw "The path is a file, not a folder: $full" }
        return
    }
    if ($root.Attributes -band [IO.FileAttributes]::ReparsePoint) { [IO.Directory]::Delete($root.FullName); return }
    $folders = New-Object System.Collections.Generic.List[string]
    $pending = New-Object 'System.Collections.Generic.Stack[string]'
    $pending.Push($root.FullName)
    while ($pending.Count -gt 0) {
        $folder = $pending.Pop()
        $folders.Add($folder)
        foreach ($child in (New-Object IO.DirectoryInfo $folder).EnumerateFileSystemInfos()) {
            $isFolder = [bool]($child.Attributes -band [IO.FileAttributes]::Directory)
            if ($child.Attributes -band [IO.FileAttributes]::ReparsePoint) {
                if ($isFolder) { [IO.Directory]::Delete($child.FullName) } else { [IO.File]::Delete($child.FullName) }
                continue
            }
            if ($isFolder) { $pending.Push($child.FullName); continue }
            if ($child.Attributes -band [IO.FileAttributes]::ReadOnly) { $child.Attributes = $child.Attributes -band (-bnot [IO.FileAttributes]::ReadOnly) }
            [IO.File]::Delete($child.FullName)
        }
    }
    # A folder is listed before the folders below it: delete in the opposite order, each one empty (not recursive).
    for ($i = $folders.Count - 1; $i -ge 0; $i--) { [IO.Directory]::Delete($folders[$i], $false) }
}

# Starts a program (Windows PowerShell 5.1) as a child process and waits for it. The child gets no PSModulePath: a PowerShell 7 session hands its
# own module folders on, and Windows PowerShell 5.1 then loads modules it cannot use (Get-FileHash is not found). Without the variable Windows
# PowerShell builds its default path itself (CurrentUser, AllUsers and its own folder; about_PSModulePath). The variable is removed from this
# process only while the child runs and is put back in every case; nothing is written to the machine or user settings. Every argument is its own
# element (no command line is built from text). Returns ExitCode and Output (one text per line, standard error included).
function Invoke-SelfXWindowsPowerShell {
    param([Parameter(Mandatory = $true)][string]$Path, [string[]]$Arguments = @())
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "The program was not found: $Path" }
    # Windows PowerShell 5.1 raises an error for every line a child writes to standard error when this is Stop; the exit code decides.
    $ErrorActionPreference = 'Continue'
    $saved = [Environment]::GetEnvironmentVariable('PSModulePath', 'Process')
    $lines = @()
    $exitCode = -1
    try {
        [Environment]::SetEnvironmentVariable('PSModulePath', $null, 'Process')
        $lines = @(& $Path @Arguments 2>&1)
        $exitCode = $LASTEXITCODE
    }
    finally { [Environment]::SetEnvironmentVariable('PSModulePath', $saved, 'Process') }
    return [pscustomobject]@{ ExitCode = $exitCode; Output = @($lines | ForEach-Object { "$_" }) }
}

function Test-SelfXListedName {
    param([string]$Name)
    return ($Name -match $script:SelfXListedNamePattern -and $Name -notmatch '(^|/)\.\.?(/|$)')
}

# A version: letters, digits, '.' and '-', at most 30 characters. It becomes part of file names, a registry value and log lines.
# Install.ps1, Detection.ps1 and Self_X.ps1 have a copy of the same pattern (Test-FileManifest.ps1 checks that they agree).
$script:SelfXVersionPattern = '^[0-9A-Za-z.\-]{1,30}\z'

function Test-SelfXVersionText {
    param([string]$Text)
    return ($Text -match $script:SelfXVersionPattern)
}

function Get-SelfXVersionFromFile {
    # Reads the version of the code from Version.txt (the only source): exactly one non-empty line. A missing file, an empty
    # file, more than one line and a version with other characters than Test-SelfXVersionText allows are errors (fail closed).
    param([Parameter(Mandatory = $true)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "The version file is missing: $Path" }
    $lines = @(([IO.File]::ReadAllText($Path) -split '\r?\n') | Where-Object { $_.Trim().Length -gt 0 })
    if ($lines.Count -ne 1) { throw "The version file '$(Split-Path -Leaf $Path)' must contain exactly one line with the version." }
    $version = $lines[0].Trim()
    if (-not (Test-SelfXVersionText $version)) { throw "Invalid version '$version' in '$(Split-Path -Leaf $Path)'." }
    return $version
}

function Test-SelfXConfigName {
    # True for a name that may be in SelfX.Config.json: a settings file, a file below Branding, an own script in
    # Scripts_to_run or HealthChecks, an own language file in Languages, a text override Texts/<culture>.xml.
    param([string]$Name)
    if ($script:SelfXConfigFileNames -contains $Name) { return $true }
    if ($Name -match '^Branding/.+') { return $true }
    if ($Name -match '^(Scripts_to_run|HealthChecks)/[A-Za-z0-9._-]+\.ps1$') { return $true }
    if ($Name -match '^Languages/[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}\.xml$') { return $true }
    if ($Name -match '^Texts/[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}\.xml$') { return $true }
    return $false
}

function Test-SelfXListPlacement {
    # The placement rule of Install.ps1 and the service: may this name be in this list? Code may be anything that is not a
    # settings file or below Branding; Config only what Test-SelfXConfigName accepts (so no program, library, Uninstall.ps1,
    # root script or image can be put into the list of the company).
    param([string]$Name, [ValidateSet('Code', 'Config')][string]$List)
    if (-not (Test-SelfXListedName $Name)) { return $false }
    $isConfigFile = ($script:SelfXConfigFileNames -contains $Name) -or ($Name -match '^(Branding|Texts)/.+')
    if ($List -eq 'Code') { return (-not $isConfigFile) }
    return (Test-SelfXConfigName $Name)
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

function Get-SelfXFileClass {
    # Returns 'Code' or 'Config' for a file name relative to the installation folder, or throws for a file that no rule knows.
    param([Parameter(Mandatory = $true)][string]$Name)
    if (-not (Test-SelfXListedName $Name)) { throw "Unsupported file name in the package: $Name" }
    $comparer = [StringComparer]::OrdinalIgnoreCase
    foreach ($known in $script:SelfXConfigFileNames) { if ($comparer.Equals($known, $Name)) { return 'Config' } }
    if ($Name -match '^Branding/.+') { return 'Config' }
    foreach ($known in $script:SelfXCodeFileNames) { if ($comparer.Equals($known, $Name)) { return 'Code' } }
    # Not a file of the project: an own script or language file of the company.
    if (Test-SelfXConfigName $Name) { return 'Config' }
    throw "The file '$Name' belongs to no file class (see docs\Architecture.md)."
}

function Add-SelfXLicenseFolder {
    # Puts the licence texts into Stage\Sources\Licenses before the files are sorted into App and Config: the texts that the build wrote
    # into Stage\Bin\Licenses (each one listed under Licenses in Bin\SelfX.Binaries.json with its SHA256) and LICENSE.md, NOTICE.md, NOTICE.en.md and
    # THIRD-PARTY-NOTICES.txt of LicenseSource (the root of the repository or of the payload). Bin\Licenses is removed from the stage afterwards, so
    # Bin holds only programs and libraries. Throws when a text is missing, changed, not listed or not one of $script:SelfXLicenseFileNames,
    # or when Sources\Licenses exists already (fail closed). Returns the number of licence texts.
    param([Parameter(Mandatory = $true)][string]$Stage, [Parameter(Mandatory = $true)][string]$LicenseSource)
    $sources = Join-Path $Stage 'Sources'
    if (-not (Test-Path -LiteralPath $sources -PathType Container)) { throw 'The folder Sources is missing in the package.' }
    $target = Join-Path $sources 'Licenses'
    if (Test-Path -LiteralPath $target) { throw 'The package already has a folder Sources\Licenses.' }
    $binLicenses = Join-Path $Stage 'Bin\Licenses'
    $manifestPath = Join-Path $Stage 'Bin\SelfX.Binaries.json'
    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) { throw 'Bin\SelfX.Binaries.json is missing. Run tools\Build-SelfXBinaries.ps1 first.' }
    $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
    if ($null -eq $manifest.Licenses) { throw 'Bin\SelfX.Binaries.json lists no licence texts. Run tools\Build-SelfXBinaries.ps1 again.' }
    if (-not (Test-Path -LiteralPath $binLicenses -PathType Container)) { throw 'The folder Bin\Licenses is missing. Run tools\Build-SelfXBinaries.ps1 again.' }
    $listed = @{}
    foreach ($property in @($manifest.Licenses.PSObject.Properties)) { $listed[$property.Name.ToLowerInvariant()] = @{ Name = $property.Name; Hash = "$($property.Value)".ToUpperInvariant() } }
    $root = (Get-Item -LiteralPath $binLicenses -Force).FullName.TrimEnd('\')
    $copies = New-Object System.Collections.Generic.List[object]
    foreach ($item in @(Get-ChildItem -LiteralPath $root -Recurse -Force)) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "A link is not allowed in Bin\Licenses: $($item.Name)" }
        if ($item.PSIsContainer -or $item.DirectoryName -ne $root) { throw "Unexpected sub folder in Bin\Licenses: $($item.Name)" }
        $entry = $listed[$item.Name.ToLowerInvariant()]
        if ($null -eq $entry) { throw "Bin\Licenses\$($item.Name) is not listed in Bin\SelfX.Binaries.json." }
        if ((Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash -ne $entry.Hash) { throw "Bin\Licenses\$($item.Name) does not match its SHA256 in Bin\SelfX.Binaries.json." }
        $copies.Add([pscustomobject]@{ Path = $item.FullName; Name = $entry.Name })
        $listed.Remove($item.Name.ToLowerInvariant())
    }
    if ($listed.Count -gt 0) { throw "Bin\Licenses\$(@($listed.Values)[0].Name) is listed in Bin\SelfX.Binaries.json but missing." }
    foreach ($name in $script:SelfXRepositoryLicenseFiles) {
        $path = Join-Path $LicenseSource $name
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "$name is missing next to the package folder ($LicenseSource)." }
        if ((Get-Item -LiteralPath $path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "$name is a link." }
        $copies.Add([pscustomobject]@{ Path = $path; Name = $name })
    }
    $comparer = [StringComparer]::OrdinalIgnoreCase
    $names = @($copies | ForEach-Object { 'Licenses/' + $_.Name })
    foreach ($name in $names) { if (-not @($script:SelfXLicenseFileNames | Where-Object { $comparer.Equals($_, $name) }).Count) { throw "The licence text $name is not in the list of licence texts (SelfXPackage.Common.ps1)." } }
    foreach ($name in $script:SelfXLicenseFileNames) { if (-not @($names | Where-Object { $comparer.Equals($_, $name) }).Count) { throw "The licence text $name is missing." } }
    New-Item -ItemType Directory -Path $target | Out-Null
    foreach ($copy in $copies) {
        $known = @($script:SelfXLicenseFileNames | Where-Object { $comparer.Equals($_, 'Licenses/' + $copy.Name) })[0]
        Copy-Item -LiteralPath $copy.Path -Destination (Join-Path $target $known.Substring('Licenses/'.Length))
    }
    Remove-Item -LiteralPath $binLicenses -Recurse -Force
    return $copies.Count
}

function ConvertTo-SelfXPackageLayout {
    # Sorts the files of Stage\Sources into Stage\App (class Code) and Stage\Config (class Config) by Get-SelfXFileClass, with the
    # same relative names, and removes Sources. Throws when Sources is missing, App or Config already exist, a file has no class
    # or Sources is not empty afterwards (fail closed). Returns an object with the numbers of code and configuration files.
    param([Parameter(Mandatory = $true)][string]$Stage)
    $sources = Join-Path $Stage 'Sources'
    $app = Join-Path $Stage 'App'
    $config = Join-Path $Stage 'Config'
    if (-not (Test-Path -LiteralPath $sources -PathType Container)) { throw 'The folder Sources is missing in the package.' }
    if ((Test-Path -LiteralPath $app) -or (Test-Path -LiteralPath $config)) { throw 'The package already has a folder App or Config.' }
    $root = (Get-Item -LiteralPath $sources -Force).FullName.TrimEnd('\')
    $moves = New-Object System.Collections.Generic.List[object]
    foreach ($item in @(Get-ChildItem -LiteralPath $root -Recurse -Force)) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "A link is not allowed in the package: $($item.FullName.Substring($root.Length + 1))" }
        if ($item.PSIsContainer) { continue }
        $name = $item.FullName.Substring($root.Length + 1).Replace('\', '/')
        $class = Get-SelfXFileClass -Name $name
        $moves.Add([pscustomobject]@{ Path = $item.FullName; Name = $name; Target = $(if ($class -eq 'Code') { $app } else { $config }) })
    }
    New-Item -ItemType Directory -Path $app, $config -Force | Out-Null
    foreach ($move in $moves) {
        $target = Join-Path $move.Target $move.Name.Replace('/', '\')
        New-Item -ItemType Directory -Path (Split-Path -Parent $target) -Force | Out-Null
        Move-Item -LiteralPath $move.Path -Destination $target
    }
    if (@(Get-ChildItem -LiteralPath $root -Recurse -File -Force).Count -ne 0) { throw 'Sources is not empty after sorting the files into App and Config.' }
    Remove-Item -LiteralPath $root -Recurse -Force
    return [pscustomobject]@{
        Code   = @($moves | Where-Object { $_.Target -eq $app }).Count
        Config = @($moves | Where-Object { $_.Target -eq $config }).Count
    }
}

function Get-SelfXPackageEntries {
    # Every file that Install.ps1 installs, with its name (relative to App or Config, '/' as separator), its path in the package
    # and its class: everything below App (except SelfX.Code.json) and Config (except SelfX.Config.json), Uninstall.ps1, the DLLs of
    # Bin\Audio (Audio/<name>), Bin\Disturb (Disturb/<name>), Bin\Native (Native/<name>), Bin\Search (Search/<name>) and the two programs SelfXService.exe and SelfX.exe from Bin. Sorted by name
    # (ordinal). Throws for the old layout (Sources), a name that is not allowed, a duplicate, a missing program, a file that has no
    # class and a file in the wrong folder (a configuration file in App or a code file in Config).
    param([Parameter(Mandatory = $true)][string]$Stage)
    if (Test-Path -LiteralPath (Join-Path $Stage 'Sources')) { throw 'The package still has the folder Sources: call ConvertTo-SelfXPackageLayout first.' }
    $entries = New-Object System.Collections.Generic.List[object]
    foreach ($folder in @(@{ Name = 'App'; Class = 'Code'; List = 'SelfX.Code.json' }, @{ Name = 'Config'; Class = 'Config'; List = 'SelfX.Config.json' })) {
        $path = Join-Path $Stage $folder.Name
        if (-not (Test-Path -LiteralPath $path -PathType Container)) { throw "The folder $($folder.Name) is missing in the package." }
        $root = (Get-Item -LiteralPath $path -Force).FullName.TrimEnd('\')
        foreach ($item in @(Get-ChildItem -LiteralPath $root -Recurse -File -Force)) {
            $relative = $item.FullName.Substring($root.Length + 1).Replace('\', '/')
            if ($relative -ceq $folder.List) { continue }
            $entries.Add([pscustomobject]@{ Path = $item.FullName; Name = $relative; Folder = $folder.Class })
        }
    }
    $entries.Add([pscustomobject]@{ Path = (Get-Item -LiteralPath (Join-Path $Stage 'Uninstall.ps1') -Force).FullName; Name = 'Uninstall.ps1'; Folder = 'Code' })
    # Bin\WinRT (Windows SDK projection) is not part of SelfX any more: a package that still has it is refused.
    if (Test-Path -LiteralPath (Join-Path $Stage 'Bin\WinRT')) { throw 'The package has the folder Bin\WinRT (Windows SDK projection); it is not part of SelfX any more. Build Bin again with tools\Build-SelfXBinaries.ps1.' }
    # The audio library comes from Bin (built by tools\Build-SelfXBinaries.ps1) and is installed into the folder App\Audio.
    $audio = Join-Path $Stage 'Bin\Audio'
    if (Test-Path -LiteralPath $audio -PathType Container) {
        foreach ($item in @(Get-ChildItem -LiteralPath $audio -Recurse -File -Force)) {
            if ($item.DirectoryName -ne (Get-Item -LiteralPath $audio).FullName) { throw "Unexpected sub folder in Bin\Audio: $($item.DirectoryName)" }
            $entries.Add([pscustomobject]@{ Path = $item.FullName; Name = 'Audio/' + $item.Name; Folder = 'Code' })
        }
    }
    # The library of the disturbance hint comes from Bin too and is installed into the folder App\Disturb.
    $disturb = Join-Path $Stage 'Bin\Disturb'
    if (Test-Path -LiteralPath $disturb -PathType Container) {
        foreach ($item in @(Get-ChildItem -LiteralPath $disturb -Recurse -File -Force)) {
            if ($item.DirectoryName -ne (Get-Item -LiteralPath $disturb).FullName) { throw "Unexpected sub folder in Bin\Disturb: $($item.DirectoryName)" }
            $entries.Add([pscustomobject]@{ Path = $item.FullName; Name = 'Disturb/' + $item.Name; Folder = 'Code' })
        }
    }
    # The library of the native calls of the window and the status icon comes from Bin too and is installed into the folder App\Native.
    $native = Join-Path $Stage 'Bin\Native'
    if (Test-Path -LiteralPath $native -PathType Container) {
        foreach ($item in @(Get-ChildItem -LiteralPath $native -Recurse -File -Force)) {
            if ($item.DirectoryName -ne (Get-Item -LiteralPath $native).FullName) { throw "Unexpected sub folder in Bin\Native: $($item.DirectoryName)" }
            $entries.Add([pscustomobject]@{ Path = $item.FullName; Name = 'Native/' + $item.Name; Folder = 'Code' })
        }
    }
    # The library that reads the state of the Windows Search catalog comes from Bin too and is installed into the folder App\Search.
    $search = Join-Path $Stage 'Bin\Search'
    if (Test-Path -LiteralPath $search -PathType Container) {
        foreach ($item in @(Get-ChildItem -LiteralPath $search -Recurse -File -Force)) {
            if ($item.DirectoryName -ne (Get-Item -LiteralPath $search).FullName) { throw "Unexpected sub folder in Bin\Search: $($item.DirectoryName)" }
            $entries.Add([pscustomobject]@{ Path = $item.FullName; Name = 'Search/' + $item.Name; Folder = 'Code' })
        }
    }
    # The two programs (service and starter) come from Bin and are installed into App next to the scripts; a missing one is an error.
    foreach ($program in 'SelfXService.exe', 'SelfX.exe') {
        $programPath = Join-Path $Stage "Bin\$program"
        if (-not (Test-Path -LiteralPath $programPath -PathType Leaf)) { throw "Bin\$program is missing in the package." }
        $entries.Add([pscustomobject]@{ Path = $programPath; Name = $program; Folder = 'Code' })
    }
    $names = [string[]]@($entries | ForEach-Object { $_.Name })
    $order = [string[]]@($names)
    [Array]::Sort($order, [StringComparer]::Ordinal)
    $byName = @{}
    $result = New-Object System.Collections.Generic.List[object]
    foreach ($name in $order) {
        if (-not (Test-SelfXListedName $name)) { throw "Unsupported file name in the package: $name" }
        if ($byName.ContainsKey($name.ToLowerInvariant())) { throw "Duplicate file name in the package: $name" }
        $byName[$name.ToLowerInvariant()] = $true
        $entry = $entries | Where-Object { $_.Name -ceq $name } | Select-Object -First 1
        $class = Get-SelfXFileClass -Name $name
        if ($class -ne $entry.Folder) { throw "$name is in the folder $(if ($entry.Folder -eq 'Code') { 'App' } else { 'Config' }) but belongs to the class $class." }
        $result.Add([pscustomobject]@{ Name = $name; Path = $entry.Path; Class = $class })
    }
    return $result.ToArray()
}

function Get-SelfXListPath {
    # Path of a list in the staged package: App\SelfX.Code.json or Config\SelfX.Config.json.
    param([Parameter(Mandatory = $true)][string]$Stage, [Parameter(Mandatory = $true)][ValidateSet('SelfX.Code.json', 'SelfX.Config.json')][string]$ListName)
    $folder = if ($ListName -eq 'SelfX.Code.json') { 'App' } else { 'Config' }
    return (Join-Path (Join-Path $Stage $folder) $ListName)
}

function Get-SelfXClassHashes {
    param([Parameter(Mandatory = $true)][string]$Stage, [Parameter(Mandatory = $true)][ValidateSet('Code', 'Config')][string]$Class)
    $files = [ordered]@{}
    foreach ($entry in @(Get-SelfXPackageEntries -Stage $Stage | Where-Object { $_.Class -eq $Class })) {
        $files[$entry.Name] = (Get-FileHash -LiteralPath $entry.Path -Algorithm SHA256).Hash
    }
    return $files
}

function New-SelfXCodeManifest {
    # Writes App\SelfX.Code.json into the staged package: the SHA256 of every file of the class Code. Same contents give the same
    # bytes (no build time). Returns the number of files.
    param([Parameter(Mandatory = $true)][string]$Stage, [Parameter(Mandatory = $true)][string]$Version)
    if (-not (Test-SelfXVersionText $Version)) { throw "Invalid version '$Version'." }
    $files = Get-SelfXClassHashes -Stage $Stage -Class Code
    $manifest = [ordered]@{
        ManifestVersion = 1
        ToolVersion     = $Version
        Files           = $files
    }
    [IO.File]::WriteAllText((Get-SelfXListPath -Stage $Stage -ListName 'SelfX.Code.json'), ($manifest | ConvertTo-Json -Depth 4), (New-Object System.Text.UTF8Encoding($false)))
    return $files.Count
}

# A code version that Install.ps1 -ConfigOnly can compare: two to four numbers separated by dots (the same rule as ConvertTo-SelfXCodeVersion
# in Install.ps1; Test-InstallConfigOnly.ps1 checks that both agree).
function Test-SelfXCodeVersionText {
    param([string]$Text)
    return ("$Text" -match '^[0-9]{1,5}(\.[0-9]{1,5}){1,3}\z')
}

function Get-SelfXConfigFolderHashes {
    # The SHA256 of every file in the folder Config of the staged package (names relative to Config, '/' as separator, sorted by name,
    # SelfX.Config.json and SelfX.Config.cat left out). Needs only Stage\Config (the staged configuration package has no App); every name
    # must be of the class Config (Get-SelfXFileClass), a link or another class is an error. For a full package the result is the same as
    # Get-SelfXClassHashes -Class Config.
    param([Parameter(Mandatory = $true)][string]$Stage)
    $path = Join-Path $Stage 'Config'
    if (-not (Test-Path -LiteralPath $path -PathType Container)) { throw 'The folder Config is missing in the package.' }
    $root = (Get-Item -LiteralPath $path -Force).FullName.TrimEnd('\')
    $items = New-Object System.Collections.Generic.List[object]
    foreach ($item in @(Get-ChildItem -LiteralPath $root -Recurse -File -Force)) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "A link is not allowed in the package: Config/$($item.Name)" }
        $relative = $item.FullName.Substring($root.Length + 1).Replace('\', '/')
        if ($relative -ceq 'SelfX.Config.json' -or $relative -ieq 'SelfX.Config.cat') { continue }
        if ((Get-SelfXFileClass -Name $relative) -ne 'Config') { throw "$relative is in the folder Config but belongs to the class Code." }
        $items.Add([pscustomobject]@{ Name = $relative; Path = $item.FullName })
    }
    $names = [string[]]@($items | ForEach-Object { $_.Name })
    [Array]::Sort($names, [StringComparer]::Ordinal)
    $files = [ordered]@{}
    foreach ($name in $names) {
        $entry = $items | Where-Object { $_.Name -ceq $name } | Select-Object -First 1
        $files[$name] = (Get-FileHash -LiteralPath $entry.Path -Algorithm SHA256).Hash
    }
    return $files
}

function New-SelfXConfigManifest {
    # Writes Config\SelfX.Config.json into the staged package: the SHA256 of every file of the class Config and ConfigRevision, the UTC
    # time of this packaging run (yyyy-MM-ddTHH:mm:ssZ; the caller may pass it, otherwise it is now). The revision is not part of the
    # digest that Detection.ps1 compares. Returns the number of files.
    # With -MinCodeVersion (the configuration package, Install.ps1 -ConfigOnly) the list also has MinCodeVersion, the oldest code version
    # that the configuration is made for, and only the folder Config is read: the package has no App.
    param([Parameter(Mandatory = $true)][string]$Stage, [string]$ConfigRevision, [string]$MinCodeVersion)
    if (-not $ConfigRevision) { $ConfigRevision = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ', [Globalization.CultureInfo]::InvariantCulture) }
    if ($ConfigRevision -notmatch '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z\z') { throw "Invalid ConfigRevision '$ConfigRevision' (expected yyyy-MM-ddTHH:mm:ssZ, UTC)." }
    if ($MinCodeVersion -and -not (Test-SelfXCodeVersionText $MinCodeVersion)) { throw "Invalid MinCodeVersion '$MinCodeVersion' (expected two to four numbers separated by dots, for example 3.1.0)." }
    $files = $(if ($MinCodeVersion) { Get-SelfXConfigFolderHashes -Stage $Stage } else { Get-SelfXClassHashes -Stage $Stage -Class Config })
    $manifest = [ordered]@{
        ManifestVersion = 1
        ConfigRevision  = $ConfigRevision
    }
    if ($MinCodeVersion) { $manifest['MinCodeVersion'] = $MinCodeVersion }
    $manifest['Files'] = $files
    [IO.File]::WriteAllText((Get-SelfXListPath -Stage $Stage -ListName 'SelfX.Config.json'), ($manifest | ConvertTo-Json -Depth 4), (New-Object System.Text.UTF8Encoding($false)))
    return $files.Count
}

# Digest of a file list: SHA256 over the lines "<name>=<SHA256>", sorted by name (ordinal), joined by LF, UTF-8.
# Detection.ps1 has the same function (Test-Detection.ps1 checks that both give the same value for the same list).
function Get-SelfXFilesDigest {
    param([Parameter(Mandatory = $true)][System.Collections.IDictionary]$Files)
    $names = [string[]]@($Files.Keys)
    [Array]::Sort($names, [StringComparer]::Ordinal)
    $text = [string]::Join("`n", @($names | ForEach-Object { '{0}={1}' -f $_, "$($Files[$_])".ToUpperInvariant() }))
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($text))) -replace '-', '') }
    finally { $sha.Dispose() }
}

function Get-SelfXListDigest {
    # Digest of SelfX.Code.json or SelfX.Config.json of the staged package, read back from the file (exactly what Install.ps1 installs).
    param([Parameter(Mandatory = $true)][string]$Stage, [Parameter(Mandatory = $true)][ValidateSet('SelfX.Code.json', 'SelfX.Config.json')][string]$ListName)
    $list = Get-Content -LiteralPath (Get-SelfXListPath -Stage $Stage -ListName $ListName) -Raw | ConvertFrom-Json
    $files = [ordered]@{}
    foreach ($property in @($list.Files.PSObject.Properties)) { $files[$property.Name] = "$($property.Value)" }
    if ($files.Count -eq 0) { throw "$ListName lists no files." }
    return (Get-SelfXFilesDigest -Files $files)
}

# Writes the Detection.ps1 for Intune: the copy of the package with the digests of SelfX.Code.json and SelfX.Config.json instead of
# the two placeholders. The detection script is uploaded to Intune separately from the .intunewin, so it must come from the same
# build. Returns an object with the properties Code and Config (the two digests).
# -Kind sets $PackageKind of the script: Full (default), FullWithoutConfig (the full package of a setup with a separate configuration
# package; the configuration digest is written but not compared) or ConfigOnly (the configuration package: it has no App, so only the
# configuration digest is written; Code is $null and the placeholder of the code digest stays).
function New-SelfXDetectionScript {
    param(
        [Parameter(Mandatory = $true)][string]$Stage,
        [Parameter(Mandatory = $true)][string]$Target,
        [ValidateSet('Full', 'FullWithoutConfig', 'ConfigOnly')][string]$Kind = 'Full'
    )
    $codeDigest = $(if ($Kind -eq 'ConfigOnly') { $null } else { Get-SelfXListDigest -Stage $Stage -ListName 'SelfX.Code.json' })
    $configDigest = Get-SelfXListDigest -Stage $Stage -ListName 'SelfX.Config.json'
    $path = Join-Path $Stage 'Detection.ps1'
    $bytes = [IO.File]::ReadAllBytes($path)
    $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
    $text = [IO.File]::ReadAllText($path)
    $replacements = @(@{ Variable = 'ExpectedConfigHash'; Placeholder = '__SELFX_CONFIG_HASH__'; Value = $configDigest })
    if ($Kind -ne 'ConfigOnly') { $replacements = @(@{ Variable = 'ExpectedCodeHash'; Placeholder = '__SELFX_CODE_HASH__'; Value = $codeDigest }) + $replacements }
    foreach ($replacement in $replacements) {
        $pattern = "(\`$$($replacement.Variable)\s*=\s*')$($replacement.Placeholder)(')"
        if (@([regex]::Matches($text, $pattern)).Count -ne 1) { throw "Detection.ps1 must contain the placeholder for `$$($replacement.Variable) exactly once." }
        $text = [regex]::Replace($text, $pattern, ('${1}' + $replacement.Value + '${2}'))
    }
    if ($Kind -ne 'Full') {
        $kindPattern = "(\`$PackageKind\s*=\s*')Full(')"
        if (@([regex]::Matches($text, $kindPattern)).Count -ne 1) { throw 'Detection.ps1 must contain $PackageKind = ''Full'' exactly once.' }
        $text = [regex]::Replace($text, $kindPattern, ('${1}' + $Kind + '${2}'))
    }
    [IO.File]::WriteAllText($Target, $text, (New-Object System.Text.UTF8Encoding($hasBom)))
    return [pscustomobject]@{ Code = $codeDigest; Config = $configDigest }
}

function Convert-SelfXPackageToConfigOnly {
    # Reduces a staged package to the configuration package: Install.ps1, Detection.ps1 and Config\ stay (with SelfX.Config.json and, when
    # signed, SelfX.Config.cat); the licence texts of App\Licenses move to Licenses\ at the top, so the configuration package carries the
    # licence texts of SelfX and of the third-party code like the full package (Install.ps1 -ConfigOnly accepts this folder and neither runs
    # nor installs it); App, Bin, Service, Uninstall.ps1 and the readme files are removed. The caller then writes the list with
    # New-SelfXConfigManifest -MinCodeVersion (before the catalog). Throws when Install.ps1 or Config is missing, when Licenses exists already
    # at the top, or when App\Licenses does not hold exactly the licence texts of $script:SelfXLicenseFileNames (fail closed). Nothing outside
    # Stage is touched; a link inside Stage is an error.
    param([Parameter(Mandatory = $true)][string]$Stage)
    $root = (Get-Item -LiteralPath $Stage -Force).FullName.TrimEnd('\')
    foreach ($item in @(Get-ChildItem -LiteralPath $root -Recurse -Force)) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "A link is not allowed in the package: $($item.FullName.Substring($root.Length + 1))" }
    }
    foreach ($name in @('Install.ps1', 'Config')) {
        if (-not (Test-Path -LiteralPath (Join-Path $root $name))) { throw "$name is missing in the package." }
    }
    $licenceSource = Join-Path $root 'App\Licenses'
    $licenceTarget = Join-Path $root 'Licenses'
    if (Test-Path -LiteralPath $licenceTarget) { throw 'The package already has a folder Licenses at the top.' }
    if (-not (Test-Path -LiteralPath $licenceSource -PathType Container)) { throw 'App\Licenses is missing in the package: the configuration package must carry the licence texts. Use the payload archive of a release.' }
    $comparer = [StringComparer]::OrdinalIgnoreCase
    $expected = @($script:SelfXLicenseFileNames | ForEach-Object { $_.Substring('Licenses/'.Length) })
    $found = @(Get-ChildItem -LiteralPath $licenceSource -Force)
    foreach ($item in $found) {
        if ($item.PSIsContainer -or -not @($expected | Where-Object { $comparer.Equals($_, $item.Name) }).Count) { throw "App\Licenses holds the unexpected entry '$($item.Name)'." }
    }
    foreach ($name in $expected) {
        if (-not @($found | Where-Object { $comparer.Equals($_.Name, $name) }).Count) { throw "The licence text App\Licenses\$name is missing in the package. Use the payload archive of a release." }
    }
    Move-Item -LiteralPath $licenceSource -Destination $licenceTarget
    $keep = @('Install.ps1', 'Detection.ps1', 'Config', 'Licenses')
    foreach ($item in @(Get-ChildItem -LiteralPath $root -Force)) {
        $kept = $false
        foreach ($name in $keep) { if ($item.Name -ieq $name) { $kept = $true } }
        if (-not $kept) { Remove-Item -LiteralPath $item.FullName -Recurse -Force }
    }
}

# ------------------------------------------------------------------------------------------------ payload and packaging (one-step build)

# The entries at the top of the payload folder that are the package itself (what goes into the .intunewin).
$script:SelfXPackageTopLevel = @('Install.ps1', 'Uninstall.ps1', 'Detection.ps1', 'README.md', 'README.en.md', 'Bin', 'App', 'Config', 'Service')
# Entries of the payload archive that are not part of the package (tools of the assistant, licence texts); they are not copied.
$script:SelfXPayloadOnlyTopLevel = @('tools', 'LICENSE.md', 'NOTICE.md', 'NOTICE.en.md', 'THIRD-PARTY-NOTICES.txt')

function Copy-SelfXPayloadPackage {
    # Copies the package part of an unpacked payload archive (see $script:SelfXPackageTopLevel) into Target (a new, empty folder or one
    # that does not exist yet). The payload folder is never changed. Throws for a link anywhere in the payload, for an entry at the top
    # that is neither package nor tool/licence file (fail closed) and for a missing Install.ps1, App, Config or Bin.
    param([Parameter(Mandatory = $true)][string]$PayloadFolder, [Parameter(Mandatory = $true)][string]$Target)
    if (-not (Test-Path -LiteralPath $PayloadFolder -PathType Container)) { throw "The payload folder does not exist: $PayloadFolder" }
    $root = (Get-Item -LiteralPath $PayloadFolder -Force).FullName.TrimEnd('\', '/')
    foreach ($item in @(Get-ChildItem -LiteralPath $root -Recurse -Force)) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "A link is not allowed in the payload: $($item.FullName.Substring($root.Length + 1))" }
    }
    $comparer = [StringComparer]::OrdinalIgnoreCase
    $copy = New-Object System.Collections.Generic.List[object]
    foreach ($item in @(Get-ChildItem -LiteralPath $root -Force)) {
        $known = $false
        foreach ($name in $script:SelfXPackageTopLevel) { if ($comparer.Equals($name, $item.Name)) { $known = $true } }
        if ($known) { $copy.Add($item); continue }
        $skip = $false
        foreach ($name in $script:SelfXPayloadOnlyTopLevel) { if ($comparer.Equals($name, $item.Name)) { $skip = $true } }
        if (-not $skip) { throw "The payload folder has an entry that is not part of SelfX: '$($item.Name)'. Use the unpacked payload archive of a release." }
    }
    foreach ($required in 'Install.ps1', 'Uninstall.ps1', 'Detection.ps1') {
        if (-not (@($copy | Where-Object { $_.Name -ieq $required -and -not $_.PSIsContainer }).Count)) { throw "The payload folder has no $required." }
    }
    foreach ($required in 'App', 'Config', 'Bin') {
        if (-not (@($copy | Where-Object { $_.Name -ieq $required -and $_.PSIsContainer }).Count)) { throw "The payload folder has no folder $required." }
    }
    New-Item -ItemType Directory -Path $Target -Force | Out-Null
    foreach ($item in $copy) {
        Copy-Item -LiteralPath $item.FullName -Destination (Join-Path $Target $item.Name) -Recurse -Force
    }
}

function Get-SelfXProgramSourceFiles {
    # R7: the source files of one program, relative to the package folder with '/', sorted by ordinal name. A source file
    # Service/<name>.cs is the only source; a source folder Service/<name> means every .cs file directly in it (the folder holds nothing
    # else: a sub folder, a link or another file stops, so the files that are hashed are the files that the project builds). Throws when
    # the file or the folder is missing or the folder is empty. Same rule as Get-SelfXProgramSourceFiles in Install.ps1.
    param([Parameter(Mandatory = $true)][string]$PackageFolder, [Parameter(Mandatory = $true)][string]$Source)
    $path = Join-Path $PackageFolder ($Source.Replace('/', '\'))
    if ($Source -cmatch '^Service/[A-Za-z0-9_]+\.cs$') {
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Source $Source is missing in the package." }
        return , @($Source)
    }
    if ($Source -cnotmatch '^Service/[A-Za-z0-9_]+$') { throw "Unsupported source '$Source'." }
    if (-not (Test-Path -LiteralPath $path -PathType Container)) { throw "Source folder $Source is missing in the package." }
    if ((Get-Item -LiteralPath $path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Source folder $Source is a link." }
    $names = New-Object System.Collections.Generic.List[string]
    foreach ($item in @(Get-ChildItem -LiteralPath $path -Force)) {
        if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $item.PSIsContainer -or $item.Name -cnotmatch '^[A-Za-z0-9_.-]+\.cs$') {
            throw "Source folder $Source holds '$($item.Name)', which is no source file."
        }
        $names.Add("$Source/$($item.Name)")
    }
    if ($names.Count -eq 0) { throw "Source folder $Source is empty in the package." }
    $sorted = $names.ToArray()
    [Array]::Sort($sorted, [StringComparer]::Ordinal)
    return , $sorted
}

function Assert-SelfXProgramSources {
    # R7: every source of every program ($script:SelfXProgramSources) is in the package and has the SHA256 that Bin\SelfX.Binaries.json
    # lists, and the manifest lists no source of a source folder that the package does not have. The same rule as Test-SelfXPrebuiltBinaries
    # in Install.ps1, which would otherwise refuse the package on every device. Throws at the first problem.
    param([Parameter(Mandatory = $true)][string]$PackageFolder, [Parameter(Mandatory = $true)]$Manifest)
    foreach ($binary in $script:SelfXProgramSources.Keys) {
        $source = $script:SelfXProgramSources[$binary]
        $files = Get-SelfXProgramSourceFiles -PackageFolder $PackageFolder -Source $source
        foreach ($file in $files) {
            $hash = (Get-FileHash -LiteralPath (Join-Path $PackageFolder ($file.Replace('/', '\'))) -Algorithm SHA256).Hash
            if ($hash -ne "$($Manifest.Sources.$file)".ToUpperInvariant()) { throw "Bin was not built from the current $file. Run tools\Build-SelfXBinaries.ps1 again." }
        }
        foreach ($listed in @($Manifest.Sources.PSObject.Properties.Name | Where-Object { $_.StartsWith($source + '/', [StringComparison]::Ordinal) })) {
            if ($files -cnotcontains $listed) { throw "Bin was built from the source $listed, which is missing. Run tools\Build-SelfXBinaries.ps1 again." }
        }
    }
}

function Test-SelfXPayloadFolder {
    # Checks a package folder (a copy of the payload) before anything is changed: it is not signed yet, App\SelfX.Code.json lists exactly
    # the files of the class Code with their SHA256, Bin\SelfX.Binaries.json matches the sources in Service and the programs in Bin, and
    # Detection.ps1 expects the version of the list and holds both placeholders once. Throws with a plain text at the first problem
    # (fail closed). Returns Version and the number of listed code files.
    param([Parameter(Mandatory = $true)][string]$Package)
    if (Test-Path -LiteralPath (Join-Path $Package 'Sources')) { throw 'The payload has the old layout (folder Sources). Use the payload archive of a release.' }
    foreach ($catalog in 'SelfX.Code.cat', 'App\SelfX.Code.cat', 'Config\SelfX.Config.cat') {
        if (Test-Path -LiteralPath (Join-Path $Package $catalog)) { throw "The payload is already signed ($catalog exists). Use the unpacked payload archive of a release." }
    }
    $listPath = Get-SelfXListPath -Stage $Package -ListName 'SelfX.Code.json'
    if (-not (Test-Path -LiteralPath $listPath -PathType Leaf)) { throw 'App\SelfX.Code.json is missing in the payload.' }
    try { $list = Get-Content -LiteralPath $listPath -Raw | ConvertFrom-Json } catch { throw 'App\SelfX.Code.json is not valid JSON.' }
    if ("$($list.ManifestVersion)" -ne '1' -or $null -eq $list.Files) { throw 'App\SelfX.Code.json has an unknown format.' }
    $version = "$($list.ToolVersion)"
    if (-not (Test-SelfXVersionText $version)) { throw 'App\SelfX.Code.json has no valid ToolVersion.' }

    $listed = @{}
    foreach ($property in @($list.Files.PSObject.Properties)) { $listed[$property.Name] = "$($property.Value)".ToUpperInvariant() }
    $actual = Get-SelfXClassHashes -Stage $Package -Class Code
    $differences = New-Object System.Collections.Generic.List[string]
    foreach ($name in $actual.Keys) {
        if (-not $listed.ContainsKey($name)) { $differences.Add("$name (not in the list)") }
        elseif ($listed[$name] -ne "$($actual[$name])".ToUpperInvariant()) { $differences.Add("$name (changed)") }
    }
    foreach ($name in $listed.Keys) { if (-not $actual.Contains($name)) { $differences.Add("$name (missing)") } }
    if ($differences.Count -gt 0) {
        $shown = (@($differences | Sort-Object | Select-Object -First 5)) -join ', '
        throw "The payload does not match App\SelfX.Code.json: $($differences.Count) difference(s), for example $shown. The archive is damaged or was changed."
    }
    # Every licence text is part of the package: listed in App\SelfX.Code.json (and so present with its SHA256, checked above). A payload
    # without one is refused even when its list leaves the text out, so no package is built without the licence texts.
    $missingLicences = @($script:SelfXLicenseFileNames | Where-Object { -not $listed.ContainsKey($_) })
    if ($missingLicences.Count -gt 0) {
        throw "The payload has no licence text $(($missingLicences | ForEach-Object { 'App\' + $_.Replace('/', '\') }) -join ', '). Use the payload archive of a release."
    }

    $bin = Join-Path $Package 'Bin'
    $manifestPath = Join-Path $bin 'SelfX.Binaries.json'
    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) { throw 'Bin\SelfX.Binaries.json is missing in the payload.' }
    try { $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json } catch { throw 'Bin\SelfX.Binaries.json is not valid JSON.' }
    if ("$($manifest.ManifestVersion)" -ne '3' -or $null -eq $manifest.Sources -or $null -eq $manifest.Binaries) { throw 'Bin\SelfX.Binaries.json has an unknown format.' }
    foreach ($property in @($manifest.Sources.PSObject.Properties)) {
        if ($property.Name -notmatch '^Service/([A-Za-z0-9_]+/)?[A-Za-z0-9._-]+\.cs$') { throw "Bin\SelfX.Binaries.json lists an unexpected source '$($property.Name)'." }
        $path = Join-Path $Package $property.Name.Replace('/', '\')
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "The source $($property.Name) is missing in the payload." }
        if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne "$($property.Value)".ToUpperInvariant()) { throw "The source $($property.Name) does not match Bin\SelfX.Binaries.json." }
    }
    # R7: every source of every program is in the payload and listed (a source of the folder Service/SelfXService that the manifest does
    # not list, or that the payload does not have, would make Install.ps1 refuse the package).
    try { Assert-SelfXProgramSources -PackageFolder $Package -Manifest $manifest } catch { throw "The payload does not match Bin\SelfX.Binaries.json: $($_.Exception.Message)" }
    # The programs of $script:SelfXProgramSources (the same seven names as before) must be listed.
    foreach ($required in $script:SelfXProgramSources.Keys) {
        if ($null -eq $manifest.Binaries.PSObject.Properties[$required]) { throw "Bin\SelfX.Binaries.json does not list $required." }
    }
    foreach ($property in @($manifest.Binaries.PSObject.Properties)) {
        if ($property.Name -notmatch '^((Audio|Disturb|Native|Search)/)?[A-Za-z0-9._-]+\.(exe|dll)$') { throw "Bin\SelfX.Binaries.json lists an unexpected file '$($property.Name)'." }
        $path = Join-Path $bin $property.Name.Replace('/', '\')
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Bin\$($property.Name) is missing in the payload." }
        if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne "$($property.Value)".ToUpperInvariant()) { throw "Bin\$($property.Name) does not match Bin\SelfX.Binaries.json." }
    }

    $detection = Get-Content -LiteralPath (Join-Path $Package 'Detection.ps1') -Raw
    if ($detection -notmatch "\`$ExpectedVersion\s*=\s*'([^']+)'") { throw 'Detection.ps1 has no $ExpectedVersion.' }
    if ($Matches[1] -ne $version) { throw "Detection.ps1 expects version $($Matches[1]) but App\SelfX.Code.json has $version." }
    foreach ($assignment in @(@{ Variable = 'ExpectedCodeHash'; Placeholder = '__SELFX_CODE_HASH__' }, @{ Variable = 'ExpectedConfigHash'; Placeholder = '__SELFX_CONFIG_HASH__' })) {
        $pattern = "\`$$($assignment.Variable)\s*=\s*'$($assignment.Placeholder)'"
        if (@([regex]::Matches($detection, $pattern)).Count -ne 1) { throw "Detection.ps1 must set `$$($assignment.Variable) to the placeholder $($assignment.Placeholder) exactly once." }
    }
    return [pscustomobject]@{ Version = $version; CodeFiles = $listed.Count }
}

function New-SelfXPayloadFromRepository {
    # Makes a payload-like package folder from the package folder of the repository ('SelfX Service' with the built folder Bin), the same
    # way as tools\New-SelfXIntuneWin.ps1 stages it: without tests, Version.txt and the project files, sorted into App and Config, with
    # SelfX.Code.json and SelfX.Config.json. Target must not exist. Returns the version.
    # LicenseSource: folder with LICENSE.md, NOTICE.md, NOTICE.en.md and THIRD-PARTY-NOTICES.txt (default: the parent of SourceFolder, the root of the repository).
    param([Parameter(Mandatory = $true)][string]$SourceFolder, [Parameter(Mandatory = $true)][string]$Target, [string]$LicenseSource)
    if (-not $LicenseSource) { $LicenseSource = Split-Path -Parent ([IO.Path]::GetFullPath($SourceFolder).TrimEnd('\')) }
    $version = Get-SelfXVersionFromFile -Path (Join-Path $SourceFolder 'Version.txt')
    if (-not (Test-Path -LiteralPath (Join-Path $SourceFolder 'Bin\SelfX.Binaries.json') -PathType Leaf)) {
        throw 'The folder Bin with SelfX.Binaries.json is missing. Run tools\Build-SelfXBinaries.ps1 first or use -BuildBinaries.'
    }
    if (Test-Path -LiteralPath $Target) { throw "The folder already exists: $Target" }
    New-Item -ItemType Directory -Path $Target -Force | Out-Null
    Copy-Item -Path (Join-Path $SourceFolder '*') -Destination $Target -Recurse -Force
    Get-ChildItem -LiteralPath $Target -Recurse -File -Filter 'Test-*.ps1' | Remove-Item -Force
    Remove-Item -LiteralPath (Join-Path $Target 'Version.txt') -Force -ErrorAction SilentlyContinue
    $projects = Join-Path $Target 'Service\Projects'
    if (Test-Path -LiteralPath $projects) { Remove-Item -LiteralPath $projects -Recurse -Force }
    $null = Add-SelfXLicenseFolder -Stage $Target -LicenseSource $LicenseSource
    $null = ConvertTo-SelfXPackageLayout -Stage $Target
    $null = New-SelfXCodeManifest -Stage $Target -Version $version
    $null = New-SelfXConfigManifest -Stage $Target
    return $version
}

function Assert-SelfXIntuneWinTool {
    # IntuneWinAppUtil.exe must exist and carry a valid Microsoft Authenticode signature; otherwise it is not run.
    param([Parameter(Mandatory = $true)][string]$ToolPath)
    if (-not (Test-Path -LiteralPath $ToolPath -PathType Leaf)) { throw "IntuneWinAppUtil.exe not found: $ToolPath" }
    $signature = Get-AuthenticodeSignature -LiteralPath $ToolPath
    if ($signature.Status -ne 'Valid' -or $null -eq $signature.SignerCertificate -or $signature.SignerCertificate.Subject -notlike 'CN=Microsoft Corporation,*') {
        throw "IntuneWinAppUtil.exe is not validly signed by Microsoft ($($signature.Status))."
    }
}

function New-SelfXIntuneWinFile {
    # Runs IntuneWinAppUtil.exe on the staged package and moves the result to Target. OutputDir is a new, empty working folder.
    param(
        [Parameter(Mandatory = $true)][string]$ToolPath,
        [Parameter(Mandatory = $true)][string]$Stage,
        [Parameter(Mandatory = $true)][string]$SetupFile,
        [Parameter(Mandatory = $true)][string]$OutputDir,
        [Parameter(Mandatory = $true)][string]$Target
    )
    # F4: only the program itself is copied into a new folder that no other account can change, the signature of that copy is checked directly
    # before the start, and the copy runs. A .config file or DLL next to the original, or a file swapped after an earlier check, has no effect.
    $toolFolder = New-SelfXPrivateFolder -Path ([IO.Path]::GetFullPath($OutputDir).TrimEnd('\') + '.tool')
    $toolCopy = Join-Path $toolFolder ([IO.Path]::GetFileName($ToolPath))
    [IO.File]::Copy((Resolve-Path -LiteralPath $ToolPath).ProviderPath, $toolCopy, $false)
    Assert-SelfXIntuneWinTool -ToolPath $toolCopy
    $created = Join-Path $OutputDir ([IO.Path]::GetFileNameWithoutExtension($SetupFile) + '.intunewin')
    # -q: no prompts and overwrite.
    $toolLog = @(& $toolCopy -c $Stage -s $SetupFile -o $OutputDir -q 2>&1)
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $created -PathType Leaf)) {
        throw "IntuneWinAppUtil.exe failed (exit code $LASTEXITCODE): $(($toolLog | Select-Object -Last 5) -join ' / ')"
    }
    Move-Item -LiteralPath $created -Destination $Target -Force
}
