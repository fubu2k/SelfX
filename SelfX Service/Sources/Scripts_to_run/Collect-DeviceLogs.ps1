<#
.SYNOPSIS
    Collects all logs and system information that are needed to analyze a failed Autopilot /
    ESP deployment, a failed app (e.g. Install-DeviceLanguage) or a device problem, and merges
    them into ONE text file.

.DESCRIPTION
    Read-only: the script changes nothing on the device (no installation, no registry or
    task change, no hive is loaded, no restart). Run it on the affected notebook, elevated
    (administrator or SYSTEM, e.g. Shift+F10 during the ESP, or an elevated PowerShell after
    the ESP). Without elevation some machine logs are not readable; the report says so.
    Send the single output file for analysis. The file contains computer, user and tenant
    names and log content of this device only; the script sends nothing anywhere.

    Sections of the report:
      0  Automatic findings (at the END of the file and on the console): failed ESP apps with name,
         phase and decoded error, AppX volume problems, disk space, image language vs. profile
         language, failed language app runs
      1  Context: OS build, uptime, all drives and volumes, time, sessions, join state (dsregcmd)
      2  Windows setup / ESP state, Autopilot and Enrollment Status Page registry; ESP result per
         app for the device phase AND every user phase (app name from the IME logs, error decoded),
         ESP categories and subcategories with their state text
      3  Processes and services that compete with Install-Language (TiWorker, DISM, Windows Update ...)
      4  Pending restart indicators, servicing and Windows Update policies, proxy, time sync,
         network tests to the Windows Update / language pack download hosts
      5  Language state: current user, signed-in users, sign-in screen (.DEFAULT), system,
         installed languages and language packs (registry and file based; -Deep adds DISM queries)
      6  Intune Management Extension: log files, lines about the language apps and every app the
         ESP marked as failed or still running (found by name and by app ID), the AppWorkload.log
         context before each failure (download, install command, exit code), Win32Apps registry
         state of those apps (error codes), IMECache
      7  Windows servicing logs: CBS.log, DISM.log, setupact.log, ReportingEvents.txt
      8  Event logs of the last -Days days (setup, servicing, Windows Update, MDM, Autopilot, MUI,
         application and system errors)
      9  Crash reports (WER) of DISM / TiWorker / PowerShell
     10  AppX / MSIX deployment (e.g. new Teams, error 0x80073D3F "drive not found"): AppX volumes and
         default volume, package root, AppX policies (registry and Intune), Teams packages
         (installed and provisioned), Teams bootstrapper logs, AppX deployment event logs

.PARAMETER Days
    Days of event log history (default 7).

.PARAMETER Deep
    Also runs Get-WindowsCapability / Get-WindowsPackage / Get-AppxProvisionedPackage (DISM). They
    can take minutes and compete with a running installation. Use it only on an idle device.

.PARAMETER OutputPath
    Target file or folder. Default: as SYSTEM (Intune Win32 app or remediation) the fixed file
    C:\Windows\Temp\<computer>-DeviceLogs.log (uploaded by the Intune action "Collect diagnostics",
    overwritten by every run); otherwise DeviceLogs-<computer>-<time>.txt in C:\Windows\Temp
    (elevated) or %TEMP%.

.EXAMPLE
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Collect-DeviceLogs.ps1

.NOTES
    The same file is used as Intune Win32 app (Collect-DeviceLogs.intunewin) and as remediation script
    (on demand: device > Run remediation); detection for both: Detect-DeviceLogs.ps1.

.VERSION HISTORY
    Version  Author                    Comment
    -------  ------------------------  ------------------------------------------
    1.0.0    Wolfgang Baeck (Swisscom) Initial version
    1.0.1    Wolfgang Baeck (Swisscom) Does not read its own report; app IDs from the ESP tracking and the
                                       install log; AppWorkload.log lines about the language apps
    1.0.2    Wolfgang Baeck (Swisscom) Installed languages are listed per language (was System.Object[])
    1.0.3    Wolfgang Baeck (Swisscom) Lists the CBS folder and reads the rotated CBS logs (the failing session can be in an older file)
    1.1.0    Wolfgang Baeck (Swisscom) Holistic ESP analysis: result per app for the device and all user phases
                                       (name, decoded error), ESP categories, IME context before every failure,
                                       all drives/volumes, AppX/MSIX section (volumes, policies, Teams, event
                                       logs) and automatic findings at the end of the report
    1.1.1    Wolfgang Baeck (Swisscom) Checks the policy "Remove default Microsoft Store packages" (blocked apps, event 762;
                                       new Teams blocked -> 0x80073D3F, LAEAPTEST10); failure context anchored on the ESP failure line
    1.1.2    Wolfgang Baeck (Swisscom) Autopilot profile name also read from the policy cache (no false "No Autopilot profile" warning after the ESP)
    1.1.3    Wolfgang Baeck (Swisscom) Collects %windir%\Temp\Swisscom-FirstLogonStoreUpdate.log and the state of the one-time
                                       first sign-in Store update (Start-FirstLogonStoreUpdate.ps1)
    1.1.4    Wolfgang Baeck (Swisscom) Relaunches itself in 64-bit PowerShell (Intune Win32 app starts a 32-bit PowerShell)
    1.2.0    Wolfgang Baeck (Swisscom) Renamed from Collect-DeviceLanguageLogs.ps1 to Collect-DeviceLogs.ps1 (collects all logs
                                       relevant for an analysis, not only the language deployment); report DeviceLogs-<PC>-<time>.txt
    1.2.1    Wolfgang Baeck (Swisscom) As SYSTEM without -OutputPath the report is C:\Windows\Temp\<PC>-DeviceLogs.log, so the
                                       script runs unchanged as Win32 app and as on-demand remediation script
    1.3.0    fubu2k                    -UserView -CallerSid <SID>: report for a normal user on a multi-user device. Only the own
                                       session, profile and user hive; no serial number or console user; join state without tenant
                                       and device IDs; names, SIDs and profile folders of other local users are replaced by
                                       <other user>. Without -UserView nothing changes.
    1.3.1    fubu2k                    The report file is created safely: a file, link or hard link that was created in advance
                                       in C:\Windows\Temp (not owned by SYSTEM, administrators or the running account) is
                                       removed and replaced; the default reports are readable only by SYSTEM and administrators.
    1.3.2    fubu2k                    Removed the Swisscom specific sections (deployment markers, tasks and files, Swisscom logs)
                                       and the parameter -MaxLinesPerLog; sections renumbered 1 to 10.
    1.3.3    fubu2k                    Section 8 starts with a summary of the warnings and errors of the main event logs, counted per
                                       provider and event id (no messages, provider names cleaned); Get-EventCountSummary
    1.3.4    fubu2k                    User view (-UserView) completed: no enrollment account (UPN), no Autopilot / ESP tracking /
                                       policy cache registry dumps, no process command lines, no contents of Intune Management
                                       Extension, CBS / DISM / setup / Windows Update, Teams installer and crash report files, no event message texts; ESP apps and
                                       Win32Apps keys of other users are skipped; all report text is also scrubbed of e-mail
                                       addresses (UPN) and SIDs of other users (Protect-UserViewText).
    1.3.5    fubu2k                    Teams installer logs (section 10) are only listed and read when the file is trusted: no link or
                                       hard link, no link in the folder path, owner SYSTEM, administrators, TrustedInstaller or the
                                       running account (Test-TrustedLogFile); other files are only counted (finding N9).
    1.3.6    fubu2k                    Security: the report file is only overwritten when it existed and was checked as trusted; in every other
                                       case (also right after a planted file was removed) it is created new (CreateNew), so a file that a user
                                       creates in the gap is never written. A default report (-Protect) is opened without sharing, so nobody can
                                       hold a read handle before the access rights are set. -UserView accepts only the SID of a user account.
    1.3.7    fubu2k                    Security: no Add-Type with source text any more (the OOBEComplete API line is gone; the setup registry
                                       line shows OOBEInProgress). Windows PowerShell 5.1 compiled it with csc.exe in the TEMP folder of SYSTEM.
    1.3.8    fubu2k                    P7: PowerShell 7 first: Windows PowerShell 5.1 starts the script once in the checked PowerShell 7 (fixed
                                       path, minimum version, rights, no link, signed under a Microsoft root; fixed command line) and ends with
                                       its exit code; Microsoft.PowerShell.Security loaded from $PSHOME; the report names the PowerShell of the run.
    1.3.9    fubu2k                    P7-R: probe of pwsh.exe before the restart, signer Microsoft Corporation, start in System32, -OutputPath
                                       only as a full path, no restart from a 32-bit PowerShell (same functions as Install.ps1).
    1.3.10   fubu2k                    P7-N2: Test-SelfXSignerSubject (same functions as Install.ps1): a subject of the signer with a quotation
                                       mark is refused.
    1.3.11   fubu2k                    F13: the user view shows only the Win32Apps keys of the device (00000000-...) and of the caller (own SID,
                                       or the Entra object ID that the own Entra SID S-1-12-1-... encodes; Test-OwnWin32AppsKey). Keys of other
                                       users (their object IDs), unknown forms and the old layout without a user segment are left out, and the
                                       key count names only these keys. For a local or domain account (no Entra SID) the object ID is not known:
                                       only the device keys and keys named by the own SID stay (fail closed).
    1.3.12   fubu2k                    F36: the report writer stops at its first failure and sets rights only through its own handle (no
                                       Set-Acl by name). F35: the section of the Teams installer logs, which opens files in C:\Windows\Temp,
                                       runs in a runspace of its own and is left out after 120 seconds (Invoke-SafeLimited), so a file that a
                                       user holds with an oplock no longer keeps the collection waiting until the time limit of the action.
                                       An existing protected report is opened and emptied through its handle (truncate on open needs
                                       GENERIC_WRITE).
    1.3.13   2026-12-25  fubu2k        A default report (C:\Windows\Temp) never goes into a folder or through a link that a user made with its name,
                                       and a held file there does not stop the run: a new random name is used then (Open-SelfXDefaultReport).
                                       Log files are read with a time limit (Invoke-FileLimited), also the crash reports, which are read only
                                       up to 64 KB and never through a link. The user view lists a session only when it belongs to the SID
                                       of the caller. PowerShell 7: the folders above it count with Delete and GENERIC_ALL too.
#>

[CmdletBinding()]
param(
    [ValidateRange(1, 60)][int]$Days = 7,
    [switch]$Deep,
    [string]$OutputPath,
    # User view (1.3.0): report for a normal user. Set by SelfX_Device_CollectLogs.ps1 (SelfX Service) for callers who
    # are not elevated administrators. Without -UserView the report is complete (Intune, administrators).
    [switch]$UserView,
    [string]$CallerSid
)

# Intune starts a 32-bit PowerShell; it would read the redirected registry and System32. Relaunch in 64-bit.
if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
    $ps64 = Join-Path $env:SystemRoot 'Sysnative\WindowsPowerShell\v1.0\powershell.exe'
    if (Test-Path -LiteralPath $ps64) {
        $relaunchArguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $PSCommandPath)
        foreach ($name in $PSBoundParameters.Keys) {
            $value = $PSBoundParameters[$name]
            if ($value -is [switch]) { if ($value.IsPresent) { $relaunchArguments += "-$name" } }
            else { $relaunchArguments += "-$name"; $relaunchArguments += [string]$value }
        }
        & $ps64 @relaunchArguments
        exit $LASTEXITCODE
    }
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

# P7: PowerShell 7 first (same functions as Install.ps1). Windows PowerShell 5.1 (a start by hand, for example Shift+F10 during the ESP)
# starts this script once in the checked PowerShell 7 and ends with its exit code; without a usable PowerShell 7 it collects in 5.1 and
# the report says why. SelfX itself starts this script with PowerShell 7 (SelfX_Device_CollectLogs.ps1); then nothing is restarted.
try { Import-SelfXSecurityModule } catch { Write-Warning "Microsoft.PowerShell.Security could not be loaded: $($_.Exception.Message)" }
$PowerShellRun = Get-SelfXPowerShell7Restart -ScriptPath $PSCommandPath -Bound $PSBoundParameters -Allowed @{ Days = 'Int'; Deep = 'Switch'; OutputPath = 'Path'; UserView = 'Switch'; CallerSid = 'Sid' }
if ($PowerShellRun.Restart) {
    $PowerShellChildExit = Start-SelfXPowerShell7 -Restart $PowerShellRun
    if ($null -ne $PowerShellChildExit) { exit $PowerShellChildExit }
    $PowerShellRun.Line = 'PowerShell 7 could not be started. This run stays in Windows PowerShell 5.1.'
}
if ($PSVersionTable.PSEdition -eq 'Desktop') { Write-Warning $PowerShellRun.Line }

$ScriptVersion = '1.3.13'
if ($UserView) {
    try { $null = [Security.Principal.SecurityIdentifier]::new("$CallerSid") } catch { Write-Error 'The user view needs a valid -CallerSid.'; exit 2 }
    # Only the SID of a user account (local/domain S-1-5-21-..., Entra ID S-1-12-1-...), never a group or a well-known SID.
    if ("$CallerSid" -notmatch '^S-1-5-21-\d+-\d+-\d+-\d+$' -and "$CallerSid" -notmatch '^S-1-12-1-\d+-\d+-\d+-\d+$') { Write-Error 'The user view needs the SID of a user account as -CallerSid.'; exit 2 }
}
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
$startedAt = Get-Date

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$isAdmin = ([Security.Principal.WindowsPrincipal]$identity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$isSystem = ($identity.User.Value -eq 'S-1-5-18')

# The report is created safely: the default places are in C:\Windows\Temp, where a user can create a file with the
# same name in advance (or a link). Such a file (link, hard link, owner that is not SYSTEM, administrators, TrustedInstaller or
# the account that runs the script) is removed (the name only, never the target) and the report is created new; an existing
# file of a trusted owner is overwritten as before. The default reports are readable only by SYSTEM and administrators.
function Open-SelfXReportWriter {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string[]]$TrustedOwnerSids,
        [switch]$Protect
    )
    # F36: the collector runs with Continue, where a failed check, removal or open would end only that one line and the next line
    # would act on whatever the name points to. Here every error ends the function (fail closed).
    $ErrorActionPreference = 'Stop'
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    if ($item) {
        if ($item.PSIsContainer) { throw "The report path '$Path' is a folder." }
        $remove = $false
        $overwrite = $false
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { $remove = $true }
        elseif ("$($item.LinkType)" -eq 'HardLink') { $remove = $true }
        else {
            try { $owner = (Get-Acl -LiteralPath $Path -ErrorAction Stop).GetOwner([Security.Principal.SecurityIdentifier]).Value } catch { $owner = '' }
            if ($TrustedOwnerSids -notcontains $owner) { $remove = $true }
        }
        if ($remove) { [IO.File]::Delete($Path) } else { $overwrite = $true }
    }
    # Only a file that existed and was checked above is overwritten. In every other case (no file, or a planted file that was
    # just removed) the report is created new: CreateNew fails when someone creates the file between the check and now, and the
    # report is then not written (fail closed). A default report is opened without sharing: nobody can hold a read handle on it
    # before the access rights below are set (the rights are only checked when a file is opened).
    $mode = if ($overwrite) { [IO.FileMode]::Truncate } else { [IO.FileMode]::CreateNew }
    $share = if ($Protect) { [IO.FileShare]::None } else { [IO.FileShare]::Read }
    if ($Protect) {
        $security = New-Object System.Security.AccessControl.FileSecurity
        $security.SetAccessRuleProtection($true, $false)
        foreach ($sid in 'S-1-5-18', 'S-1-5-32-544') {
            $rule = New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'Allow')
            $security.AddAccessRule($rule)
        }
        # F36: the rights are set on the handle of the report only, never by name: a new report gets them in the call that creates it,
        # and they are set again through the same handle below (an overwritten report keeps its old rights otherwise). Windows
        # PowerShell 5.1 (.NET Framework): FileStream with FileSecurity; PowerShell 7 (.NET): FileSystemAclExtensions (as Install.ps1).
        # Windows truncates on open (TRUNCATE_EXISTING) only with GENERIC_WRITE, which these rights are not: an existing report is
        # opened (Open) and emptied through the same handle (SetLength) instead.
        $rights = [System.Security.AccessControl.FileSystemRights]'Write, ReadPermissions, ChangePermissions, Synchronize'
        $aclMode = if ($overwrite) { [IO.FileMode]::Open } else { $mode }
        if ('System.IO.FileSystemAclExtensions' -as [type]) { $stream = [System.IO.FileSystemAclExtensions]::Create((New-Object System.IO.FileInfo($Path)), $aclMode, $rights, $share, 4096, [IO.FileOptions]::None, $security) }
        else { $stream = New-Object System.IO.FileStream($Path, $aclMode, $rights, $share, 4096, [IO.FileOptions]::None, $security) }
    }
    else { $stream = New-Object System.IO.FileStream($Path, $mode, [IO.FileAccess]::Write, $share) }
    try {
        if ($Protect) {
            if ('System.IO.FileSystemAclExtensions' -as [type]) { [System.IO.FileSystemAclExtensions]::SetAccessControl($stream, $security) } else { $stream.SetAccessControl($security) }
            if ($overwrite) { $stream.SetLength(0) }
        }
        return (New-Object System.IO.StreamWriter($stream, (New-Object System.Text.UTF8Encoding($true))))
    }
    catch { $stream.Dispose(); throw }
}

# The default places are in C:\Windows\Temp, where every user can create entries. A folder or a junction with the name of the report is never
# used, and a file there that a user holds (an oplock lets an open or a delete of SYSTEM wait without end) stops nothing: the normal name is
# opened in a runspace with a time limit; when that fails, a new random name is created. "<PC>-DeviceLogs-<random>.log" still
# matches the pattern that Intune collects. Returns Writer and Path.
function Open-SelfXDefaultReport {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string[]]$TrustedOwnerSids,
        [int]$Seconds = 30
    )
    $shell = [PowerShell]::Create()
    [void]$shell.AddScript("param([string]`$Path, [string[]]`$Sids)`nfunction Open-SelfXReportWriter {`n" + (Get-Item -LiteralPath 'Function:\Open-SelfXReportWriter' -ErrorAction Stop).ScriptBlock.ToString() + "`n}`nOpen-SelfXReportWriter -Path `$Path -TrustedOwnerSids `$Sids -Protect").AddArgument($Path).AddArgument($TrustedOwnerSids)
    $async = $shell.BeginInvoke()
    # A runspace that still waits is left alone (stopping it would wait for the same open); it ends with this process.
    if ($async.AsyncWaitHandle.WaitOne($Seconds * 1000)) {
        $opened = @()
        try { $opened = @($shell.EndInvoke($async)) } catch { Write-Warning "The report '$Path' cannot be used: $($_.Exception.GetBaseException().Message)" } finally { $shell.Dispose() }
        if ($opened.Count -eq 1 -and $opened[0].BaseStream) { return [pscustomobject]@{ Writer = $opened[0]; Path = $Path } }
    }
    else { Write-Warning "The report '$Path' was not opened within $Seconds seconds: another program holds it." }
    $other = Join-Path (Split-Path -Parent $Path) ('{0}-{1}{2}' -f [IO.Path]::GetFileNameWithoutExtension($Path), [guid]::NewGuid().ToString('N'), [IO.Path]::GetExtension($Path))
    return [pscustomobject]@{ Writer = (Open-SelfXReportWriter -Path $other -TrustedOwnerSids $TrustedOwnerSids -Protect); Path = $other }
}

$defaultOutput = -not $OutputPath
if (-not $OutputPath -and $isSystem) {
    # Run by Intune (Win32 app or remediation): fixed name that "Collect diagnostics" uploads (%windir%\temp\%computername%*.log).
    $outFile = Join-Path $env:SystemRoot ('Temp\{0}-DeviceLogs.log' -f $env:COMPUTERNAME)
}
elseif (-not $OutputPath) { $OutputPath = if ($isAdmin) { Join-Path $env:SystemRoot 'Temp' } else { $env:TEMP } }
# Only a path that was passed, or the folder of the default, is looked at as a folder; the fixed name of SYSTEM never is.
if (-not $OutputPath) { }
elseif (Test-Path -LiteralPath $OutputPath -PathType Container) {
    $outFile = Join-Path $OutputPath ('DeviceLogs-{0}-{1}.txt' -f $env:COMPUTERNAME, (Get-Date -Format 'yyyyMMdd-HHmmss'))
}
else {
    $outFile = $OutputPath
}
$trustedOwners = @('S-1-5-18', 'S-1-5-32-544', 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464', $identity.User.Value)
if ($defaultOutput) {
    $defaultReport = Open-SelfXDefaultReport -Path $outFile -TrustedOwnerSids $trustedOwners
    $writer = $defaultReport.Writer
    $outFile = $defaultReport.Path
}
else { $writer = Open-SelfXReportWriter -Path $outFile -TrustedOwnerSids $trustedOwners }
if (-not $writer) { Write-Error "The report '$outFile' could not be created."; exit 1 }
$script:Problems = New-Object System.Collections.Generic.List[string]

# User view: names, SIDs and profile folders of the other local users never reach the report.
$script:OtherUserPattern = $null
$script:CallerName = ''
$script:CallerObjectId = ''
function Initialize-UserView {
    param([string]$Sid)
    $caller = ([Security.Principal.SecurityIdentifier]::new($Sid)).Value
    $script:CallerSid = $caller
    # The Entra object ID names the Win32Apps keys of the caller (Test-OwnWin32AppsKey); empty for a local or domain account.
    $script:CallerObjectId = ConvertTo-EntraObjectId -Sid $caller
    try { $script:CallerName = ([Security.Principal.SecurityIdentifier]::new($caller)).Translate([Security.Principal.NTAccount]).Value } catch { $script:CallerName = '' }
    $tokens = New-Object System.Collections.Generic.HashSet[string] ([StringComparer]::OrdinalIgnoreCase)
    $ownLeaf = ''
    foreach ($key in @(Get-ChildItem -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList' -ErrorAction SilentlyContinue)) {
        $sid = [string]$key.PSChildName
        if ($sid -notmatch '^S-1-(5-21|12-1)-[\d-]+$') { continue }
        $path = [string](Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction SilentlyContinue).ProfileImagePath
        $leaf = if ($path) { Split-Path -Leaf $path } else { '' }
        if ($sid -eq $caller) { $ownLeaf = $leaf; continue }
        [void]$tokens.Add($sid)
        if ($leaf) { [void]$tokens.Add($leaf) }
        try {
            $account = ([Security.Principal.SecurityIdentifier]::new($sid)).Translate([Security.Principal.NTAccount]).Value
            [void]$tokens.Add($account)
            [void]$tokens.Add(($account -split '\\')[-1])
        } catch { }
    }
    # Never hide the own names (the same word can be the own account and another profile folder).
    foreach ($own in @($ownLeaf, $script:CallerName, (($script:CallerName -split '\\')[-1]))) { if ($own) { [void]$tokens.Remove($own) } }
    $parts = @($tokens | Where-Object { $_ -and $_.Length -ge 2 } | Sort-Object Length -Descending | ForEach-Object { [regex]::Escape($_) })
    if ($parts.Count) { $script:OtherUserPattern = [regex]::new('(?<![\w-])(' + ($parts -join '|') + ')(?![\w-])', 'IgnoreCase') }
}
# Defense in depth for the user view: whatever a section prints, e-mail addresses / UPNs and SIDs of other users (also of
# profiles that are not in the profile list) never reach the report. The own SID stays.
$script:UserViewMailPattern = [regex]::new("[A-Za-z0-9._%+'\-]+@[A-Za-z0-9\-]+(?:\.[A-Za-z0-9\-]+)+", 'IgnoreCase')
$script:UserViewSidPattern = [regex]::new('S-1-(?:5-21|12-1)-\d+(?:-\d+)+', 'IgnoreCase')
function Protect-UserViewText {
    param([string]$Text)
    if (-not $Text) { return $Text }
    $Text = $script:UserViewMailPattern.Replace($Text, '<hidden>')
    return $script:UserViewSidPattern.Replace($Text, { param($match) if ("$script:CallerSid" -and $match.Value -ieq "$script:CallerSid") { $match.Value } else { '<other user>' } })
}
function Hide-OtherUsers {
    param([string]$Text)
    if ($script:OtherUserPattern -and $Text) { $Text = $script:OtherUserPattern.Replace($Text, '<other user>') }
    if ($UserView) { $Text = Protect-UserViewText $Text }
    return $Text
}
# True for a registry path or name that belongs to the profile (SID) of ANOTHER user.
function Test-ForeignUserSid {
    param([string]$Text)
    foreach ($match in $script:UserViewSidPattern.Matches("$Text")) { if ("$script:CallerSid" -ine $match.Value) { return $true } }
    return $false
}
# The Entra object ID of an Entra ID account: its SID S-1-12-1-a-b-c-d holds the 16 bytes of the object ID as four 32-bit numbers
# (little endian, the byte order of [guid]). Computed offline from the SID; any other SID gives '' (no object ID known).
function ConvertTo-EntraObjectId {
    param([string]$Sid)
    $match = [regex]::Match("$Sid", '^S-1-12-1-(\d+)-(\d+)-(\d+)-(\d+)$')
    if (-not $match.Success) { return '' }
    $bytes = New-Object System.Collections.Generic.List[byte]
    foreach ($index in 1..4) {
        $part = [uint32]0
        if (-not [uint32]::TryParse($match.Groups[$index].Value, [ref]$part)) { return '' }
        $partBytes = [BitConverter]::GetBytes([uint32]$part)
        if (-not [BitConverter]::IsLittleEndian) { [array]::Reverse($partBytes) }
        $bytes.AddRange($partBytes)
    }
    return ([guid]::new([byte[]]$bytes.ToArray())).ToString()
}
# User view (F13): the IME cache keeps the apps of every user below Win32Apps\<user segment>\..., where the user segment is the Entra
# object ID of the user and 00000000-0000-0000-0000-000000000000 the device. True only for a key below the device or below the own
# object ID or own SID. Any other user segment (another object ID, another SID, an unknown form, the old layout without a user segment)
# and any other path is left out (fail closed): the object IDs of other users are GUIDs, which Test-ForeignUserSid does not see.
function Test-OwnWin32AppsKey {
    param([string]$Name)
    $match = [regex]::Match("$Name", '^HKEY_LOCAL_MACHINE\\SOFTWARE\\Microsoft\\IntuneManagementExtension\\Win32Apps\\([^\\]+)', 'IgnoreCase')
    if (-not $match.Success) { return $false }
    $segment = $match.Groups[1].Value
    if ($segment -match '^0{8}(-0{4}){3}-0{12}$') { return $true }
    if ("$script:CallerSid" -and $segment -ieq "$script:CallerSid") { return $true }
    if ("$script:CallerObjectId" -and $segment -ieq "$script:CallerObjectId") { return $true }
    return $false
}
# User view: true for a line of quser.exe with the short name of the caller and a session ID that belongs to the caller. The columns are the user
# name, the session name (missing for a disconnected session), the ID; any other form is not own (fail closed).
function Test-OwnSessionLine {
    param([string]$Line, [string]$ShortName, [string[]]$SessionIds = @())
    $match = [regex]::Match($Line, '^[>\s]*(\S+)\s+(?:(?!\d+\s)\S+\s+)?(\d+)\s')
    if (-not $match.Success -or -not $ShortName) { return $false }
    return ($match.Groups[1].Value -ieq $ShortName -and $SessionIds -contains $match.Groups[2].Value)
}
function Add-Line { param([string]$Text) $writer.WriteLine((Hide-OtherUsers $Text)) }
if ($UserView) { Initialize-UserView -Sid $CallerSid }
function Add-Section {
    param([string]$Title)
    Add-Line ''
    Add-Line ('=' * 110)
    Add-Line $Title
    Add-Line ('=' * 110)
    Write-Host "  $Title"
}
function Invoke-Safe {
    param([string]$Label, [scriptblock]$Script)
    try {
        foreach ($line in @(& $Script)) { if ($null -ne $line) { Add-Line "$line" } }
    }
    catch {
        Add-Line "[collector] $Label failed: $($_.Exception.Message)"
        $script:Problems.Add("$Label : $($_.Exception.Message)")
    }
}
# F35: a section that opens files in folders where every user can create or read files (C:\Windows\Temp for the Teams installer logs)
# runs in a runspace of its own with a time limit. A user can hold such a file with an oplock and never let it go; an open of it then
# waits without end, and the collector runs as SYSTEM in the single action slot of the service. After the limit the section is left
# out with one line; the waiting thread is not stopped (that would wait for the same open) and ends with this process. Functions and
# variables of the section are passed by name; the section sees nothing else of this script.
function Invoke-SafeLimited {
    param(
        [Parameter(Mandatory = $true)][string]$Label,
        [Parameter(Mandatory = $true)][int]$Seconds,
        [string[]]$Functions = @(),
        [hashtable]$Variables = @{},
        [Parameter(Mandatory = $true)][scriptblock]$Script
    )
    $shell = $null
    $done = $false
    try {
        $definitions = foreach ($name in $Functions) { "function $name {`n" + (Get-Item -LiteralPath "Function:\$name" -ErrorAction Stop).ScriptBlock.ToString() + "`n}" }
        $shell = [PowerShell]::Create()
        $shell.Runspace = [runspacefactory]::CreateRunspace()
        $shell.Runspace.Open()
        foreach ($name in $Variables.Keys) { $shell.Runspace.SessionStateProxy.SetVariable($name, $Variables[$name]) }
        [void]$shell.AddScript((@($definitions) -join "`n") + "`n" + $Script.ToString())
        $async = $shell.BeginInvoke()
        if (-not $async.AsyncWaitHandle.WaitOne($Seconds * 1000)) {
            Add-Line "[collector] $Label left out: not finished within $Seconds seconds (a file there is kept waiting)."
            $script:Problems.Add("$Label : not finished within $Seconds seconds")
            return
        }
        $done = $true
        foreach ($line in @($shell.EndInvoke($async))) { if ($null -ne $line) { Add-Line "$line" } }
        if ($shell.Streams.Error.Count) { throw $shell.Streams.Error[0].Exception }
    }
    catch {
        Add-Line "[collector] $Label failed: $($_.Exception.Message)"
        $script:Problems.Add("$Label : $($_.Exception.Message)")
    }
    finally {
        # Only a finished runspace is closed: closing one that still waits would wait as well.
        if ($done -and $shell) { $shell.Runspace.Dispose(); $shell.Dispose() }
    }
}
# One log file is read in a runspace of its own with a time limit, for the same reason: users can read many of these logs (Intune Management
# Extension, servicing) and could hold one. A file that was not read in time is not tried again; after two such files the limit
# is short. Returns the output of the script, throws after the limit and for an error of the script.
$script:HeldFiles = New-Object System.Collections.Generic.HashSet[string] ([StringComparer]::OrdinalIgnoreCase)
function Invoke-FileLimited {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [string[]]$Functions = @(),
        [hashtable]$Variables = @{},
        [Parameter(Mandatory = $true)][scriptblock]$Script,
        [int]$Seconds = $(if ($script:HeldFiles.Count -ge 2) { 10 } else { 60 })
    )
    if ($script:HeldFiles.Contains($Path)) { throw "'$Path' is held by another program." }
    $definitions = foreach ($name in $Functions) { "function $name {`n" + (Get-Item -LiteralPath "Function:\$name" -ErrorAction Stop).ScriptBlock.ToString() + "`n}" }
    $shell = [PowerShell]::Create()
    $shell.Runspace = [runspacefactory]::CreateRunspace()
    $shell.Runspace.Open()
    $shell.Runspace.SessionStateProxy.SetVariable('FilePath', $Path)
    foreach ($name in $Variables.Keys) { $shell.Runspace.SessionStateProxy.SetVariable($name, $Variables[$name]) }
    [void]$shell.AddScript((@($definitions) -join "`n") + "`n" + $Script.ToString())
    $async = $shell.BeginInvoke()
    if (-not $async.AsyncWaitHandle.WaitOne($Seconds * 1000)) {
        [void]$script:HeldFiles.Add($Path)
        $script:Problems.Add("$Path : not read within $Seconds seconds")
        throw "'$Path' was not read within $Seconds seconds (another program holds it)."
    }
    # Only a finished runspace is closed: closing one that still waits would wait as well.
    try { return $shell.EndInvoke($async) }
    catch { throw $_.Exception.GetBaseException() }
    finally { $shell.Runspace.Dispose(); $shell.Dispose() }
}
# Matching lines (Select-String) of one log file with the time limit of Invoke-FileLimited; First or Last limits their number. A file that
# cannot be read gives nothing, with -Strict an error.
function Select-FileLines {
    param([string]$Path, [string]$Pattern, [int]$First = 0, [int]$Last = 0, [int]$Before = 0, [int]$After = 0, [switch]$Strict)
    try {
        Invoke-FileLimited -Path $Path -Variables @{ LinePattern = $Pattern; FirstCount = $First; LastCount = $Last; ContextLines = [int[]]@($Before, $After) } -Script {
            $search = @{ LiteralPath = $FilePath; Pattern = $LinePattern; ErrorAction = 'Stop' }
            if ($ContextLines[0] -or $ContextLines[1]) { $search['Context'] = $ContextLines }
            if ($FirstCount) { Select-String @search | Select-Object -First $FirstCount }
            elseif ($LastCount) { Select-String @search | Select-Object -Last $LastCount }
            else { Select-String @search }
        }
    }
    catch { if ($Strict) { throw } }
}
function Get-RegistryValues {
    param([string]$Path, [int]$MaxValueLength = 600)
    $item = Get-ItemProperty -LiteralPath $Path -ErrorAction SilentlyContinue
    if (-not $item) { return "$Path : (key not found)" }
    foreach ($property in @($item.PSObject.Properties | Where-Object { $_.Name -notmatch '^PS(Path|ParentPath|ChildName|Drive|Provider)$' })) {
        $text = (@($property.Value) -join ', ')
        if ($text.Length -gt $MaxValueLength) { $text = $text.Substring(0, $MaxValueLength) + '...' }
        '{0} : {1} = {2}' -f $Path, $property.Name, $text
    }
}
function Get-RegistryTree {
    param([string]$Path, [int]$MaxLines = 400, [int]$MaxValueLength = 600)
    if (-not (Test-Path -LiteralPath $Path)) { return "$Path : (key not found)" }
    $count = 0
    $keys = @(Get-Item -LiteralPath $Path -ErrorAction SilentlyContinue) + @(Get-ChildItem -LiteralPath $Path -Recurse -ErrorAction SilentlyContinue)
    foreach ($key in $keys) {
        foreach ($line in @(Get-RegistryValues -Path $key.PSPath -MaxValueLength $MaxValueLength)) {
            if ($count -ge $MaxLines) { return "... truncated after $MaxLines lines" }
            $count++
            $line -replace '^Microsoft\.PowerShell\.Core\\Registry::', ''
        }
    }
}
function Get-FileText {
    param([string]$Path, [int]$Tail)
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    $header = '--- {0}  (size {1} bytes, last write {2})' -f $item.FullName, $item.Length, $item.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss')
    $header
    @(Get-Content -LiteralPath $Path -Tail $Tail -ErrorAction Stop | ForEach-Object { "    $_" })
}
# Teams installer logs are searched in places where a user can create files (C:\Windows\Temp). Only a file that
# the report may trust is used: no link or hard link, no link in the folder path below the search folder, and an owner
# that is SYSTEM, administrators, TrustedInstaller or the account that runs the script (same list as the report file).
# Other files are only counted. Fails closed: when the owner cannot be read the file is not trusted.
function Test-TrustedLogFile {
    param(
        [Parameter(Mandatory = $true)][IO.FileInfo]$File,
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][string[]]$TrustedOwnerSids
    )
    if ($File.Attributes -band [IO.FileAttributes]::ReparsePoint) { return $false }
    if ("$($File.LinkType)" -eq 'HardLink') { return $false }
    $rootFull = [IO.Path]::GetFullPath($Root).TrimEnd('\')
    for ($dir = $File.Directory; $dir -and $dir.FullName.TrimEnd('\') -ne $rootFull; $dir = $dir.Parent) {
        if ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) { return $false }
    }
    try { $owner = (Get-Acl -LiteralPath $File.FullName -ErrorAction Stop).GetOwner([Security.Principal.SecurityIdentifier]).Value } catch { return $false }
    return ($TrustedOwnerSids -contains $owner)
}
function Add-FileTail {
    param([string]$Path, [int]$Tail = 200)
    Add-Line ''
    # User view: log file contents (IME, CBS, DISM, setup, Windows Update) are for administrators; fail closed for every caller.
    if ($UserView) { Add-Line "--- $Path : (user view: file contents are not part of this report)"; return }
    try { foreach ($line in @(Invoke-FileLimited -Path $Path -Functions 'Get-FileText' -Variables @{ TailLines = $Tail } -Script { Get-FileText -Path $FilePath -Tail $TailLines })) { Add-Line $line } }
    catch { Add-Line "--- $Path : not readable: $($_.Exception.Message)" }
}
function Add-FilteredLines {
    param([string]$Path, [string]$Pattern, [int]$Last = 150, [string]$Title)
    if ($UserView) { Add-Line ''; Add-Line "--- $Title (user view: file contents are not part of this report; file $Path)"; return }
    try {
        $matches = @(Select-FileLines -Path $Path -Pattern $Pattern -Last $Last -Strict)
        Add-Line ''
        Add-Line "--- $Title (last $Last lines matching; file $Path)"
        if (-not $matches.Count) { Add-Line '    (none)' }
        foreach ($match in $matches) {
            $text = $match.Line
            if ($text.Length -gt 600) { $text = $text.Substring(0, 600) + '...' }
            Add-Line "    [$($match.LineNumber)] $text"
        }
    }
    catch { Add-Line "--- $Title : $Path not readable: $($_.Exception.Message)" }
}
function Get-EventSummary {
    param([string]$LogName, [int[]]$Level, [int]$Max = 60, [string]$ProviderLike, [string]$MessageLike)
    $filter = @{ LogName = $LogName; StartTime = (Get-Date).AddDays(-$Days) }
    if ($Level) { $filter['Level'] = $Level }
    $events = @(Get-WinEvent -FilterHashtable $filter -MaxEvents $(if ($MessageLike) { 10000 } else { 2000 }) -ErrorAction SilentlyContinue)
    if ($ProviderLike) { $events = @($events | Where-Object { $_.ProviderName -match $ProviderLike }) }
    if ($MessageLike) { $events = @($events | Where-Object { "$($_.Message)" -match $MessageLike }) }
    $events = @($events | Select-Object -First $Max)
    $levelText = if ($Level) { "levels $($Level -join ',')" } else { 'all levels' }
    if ($MessageLike) { $levelText += "; message matches '$MessageLike'" }
    "--- $LogName ($levelText; $($events.Count) events, newest first, last $Days days)"
    foreach ($event in $events) {
        $message = ("$($event.Message)" -replace '\s+', ' ').Trim()
        if ($message.Length -gt 450) { $message = $message.Substring(0, 450) + '...' }
        # User view: event texts can contain names, paths, account names and other users' data.
        if ($UserView) { $message = '(message text: administrators only)' }
        '    {0} id={1} lvl={2} {3}: {4}' -f $event.TimeCreated.ToString('yyyy-MM-dd HH:mm:ss'), $event.Id, $event.LevelDisplayName, $event.ProviderName, $message
    }
}
# Counts of warnings and errors per provider and event id, no message text (data protection: messages can contain names, paths and
# addresses). Provider names are limited to harmless characters. Levels: 1 = critical, 2 = error, 3 = warning.
function Get-EventCountSummary {
    param([string]$LogName, [int[]]$Level = @(1, 2, 3), [int]$Days = 7, [int]$Top = 15, [int]$MaxEvents = 5000)
    $events = @(Get-WinEvent -FilterHashtable @{ LogName = $LogName; Level = $Level; StartTime = (Get-Date).AddDays(-$Days) } -MaxEvents $MaxEvents -ErrorAction SilentlyContinue)
    $cap = if ($events.Count -ge $MaxEvents) { "; only the newest $MaxEvents events counted" } else { '' }
    "--- $LogName (levels $($Level -join ','), counted per provider and event id, no messages; $($events.Count) events, last $Days days$cap)"
    if (-not $events.Count) { '    (none)'; return }
    $levelNames = @{ 1 = 'Critical'; 2 = 'Error'; 3 = 'Warning' }
    $groups = @($events | Group-Object { '{0}|{1}|{2}' -f $_.ProviderName, $_.Id, $_.Level } |
        Sort-Object @{ Expression = 'Count'; Descending = $true }, @{ Expression = 'Name' } | Select-Object -First $Top)
    foreach ($group in $groups) {
        $first = $group.Group[0]
        $times = @($group.Group | ForEach-Object { $_.TimeCreated } | Sort-Object)
        $provider = ("$($first.ProviderName)" -replace '[^\w .\-/]', '?')
        if ($provider.Length -gt 80) { $provider = $provider.Substring(0, 80) }
        '    {0,5}x  id={1} lvl={2} {3}  (first {4}, last {5})' -f $group.Count, $first.Id, $(if ($levelNames.ContainsKey([int]$first.Level)) { $levelNames[[int]$first.Level] } else { "$($first.Level)" }), $provider, $times[0].ToString('yyyy-MM-dd HH:mm'), $times[-1].ToString('yyyy-MM-dd HH:mm')
    }
}
function Test-Port {
    param([string]$HostName, [int]$Port, [int]$TimeoutMs = 4000)
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $ips = @([System.Net.Dns]::GetHostAddresses($HostName) | Select-Object -First 3 | ForEach-Object { $_.ToString() })
        $task = $client.ConnectAsync($HostName, $Port)
        $ok = $task.Wait($TimeoutMs) -and $client.Connected
        '{0}:{1} dns={2} tcp={3}' -f $HostName, $Port, ($ips -join ','), $(if ($ok) { 'OK' } else { 'FAILED/timeout' })
    }
    catch {
        '{0}:{1} FAILED: {2}' -f $HostName, $Port, $_.Exception.GetBaseException().Message
    }
    finally { $client.Dispose() }
}
function Get-ProfileSettings {
    param([string]$Root)
    Get-RegistryValues -Path "$Root\Control Panel\Desktop" | Where-Object { $_ -match 'PreferredUILanguages|WinUILanguageOverride|MachinePreferredUILanguages|key not found' }
    Get-RegistryValues -Path "$Root\Control Panel\Desktop\MuiCached"
    Get-RegistryValues -Path "$Root\Control Panel\International\User Profile"
    Get-RegistryValues -Path "$Root\Control Panel\International" | Where-Object { $_ -match 'LocaleName|\bLocale\b|sLanguage|sShortDate|sLongDate|sShortTime|sTimeFormat|key not found' }
    Get-RegistryValues -Path "$Root\Control Panel\International\Geo"
    Get-RegistryValues -Path "$Root\Keyboard Layout\Preload"
    Get-RegistryValues -Path "$Root\Keyboard Layout\Substitutes"
    $profileKey = Get-Item -LiteralPath "$Root\Control Panel\International\User Profile" -ErrorAction SilentlyContinue
    if ($profileKey) {
        foreach ($subKey in @($profileKey.GetSubKeyNames())) {
            $values = Get-ItemProperty -LiteralPath "$Root\Control Panel\International\User Profile\$subKey" -ErrorAction SilentlyContinue
            $names = @($values.PSObject.Properties | Where-Object { $_.Name -notmatch '^PS' } | ForEach-Object { '{0}={1}' -f $_.Name, $_.Value })
            "$Root\...\User Profile\$subKey : $($names -join '; ')"
        }
    }
}

$script:Findings = New-Object System.Collections.Generic.List[string]
function Add-Finding {
    param([ValidateSet('ERROR', 'WARN', 'INFO')][string]$Level, [string]$Text)
    $script:Findings.Add("[$Level] $Text")
}

# HRESULT as 0xXXXXXXXX with a description: known Intune / servicing / AppX codes first, then the Windows
# text of FACILITY_WIN32 codes (0x8007xxxx, includes the AppX deployment errors 0x80073Cxx / 0x80073Dxx).
function Get-HResultText {
    param($Code)
    if ($null -eq $Code -or "$Code" -eq '') { return '' }
    $value = [int64]$Code
    if ($value -lt 0) { $value += 4294967296 }
    $hex = '0x{0:X8}' -f $value
    $known = @{
        '0x80070001' = 'Win32 app returned exit code 1 (the ESP shows the exit code as 0x8007xxxx); see the log of the app'
        '0x80073D3F' = 'ERROR_INSTALL_DRIVE_NOT_FOUND: the drive referenced during package (AppX/MSIX) deployment was not found - also reported when the policy "Remove default Microsoft Store packages" blocks the package (AppXDeploymentServer event 762); check section 12'
        '0x87D1041C' = 'Intune: the application was not detected after the installation finished (detection rule)'
        '0x800F0922' = 'CBS_E_INSTALLERS_FAILED: servicing could not apply the package (see CBS.log at that time)'
    }
    if ($known.ContainsKey($hex)) { return "$hex ($($known[$hex]))" }
    if ((($value -shr 16) -band 0x1FFF) -eq 7) {
        $win32 = [int]($value -band 0xFFFF)
        $text = (New-Object System.ComponentModel.Win32Exception($win32)).Message
        if ($win32 -lt 256) { $text += " - for a Win32 app this can also be the exit code $win32 of the installer" }
        return "$hex (Win32 $win32 : $text)"
    }
    return $hex
}

# App ID -> app name from the IME logs (content info requests and ESP manager lines).
function Get-ImeAppNames {
    if ($script:AppNames) { return $script:AppNames }
    $script:AppNames = @{}
    $files = @(Get-ChildItem -LiteralPath $imeFolder -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^(AppWorkload|IntuneManagementExtension).*\.log$' })
    foreach ($file in $files) {
        foreach ($match in @(Select-FileLines -Path $file.FullName -Pattern '"ApplicationName":"[^"]+"|with name: ')) {
            foreach ($m in [regex]::Matches($match.Line, '"ApplicationId":"([0-9a-fA-F-]{36})","ApplicationVersion":"[^"]*","ApplicationName":"([^"]+)"')) {
                $script:AppNames[$m.Groups[1].Value.ToLowerInvariant()] = $m.Groups[2].Value
            }
            $m = [regex]::Match($match.Line, 'application ([0-9a-fA-F-]{36}) with name: (.+?)\.?\]LOG\]')
            if ($m.Success) { $script:AppNames[$m.Groups[1].Value.ToLowerInvariant()] = $m.Groups[2].Value }
        }
    }
    return $script:AppNames
}

$imeFolder = Join-Path $env:ProgramData 'Microsoft\IntuneManagementExtension\Logs'
# Apps to analyze in the IME logs: the language apps and every app the ESP marked as failed / running.
$languageAppIds = New-Object System.Collections.Generic.HashSet[string]
$script:FailedEspApps = New-Object System.Collections.Generic.List[object]

Write-Host "Collect-DeviceLogs $ScriptVersion - read-only. Output: $outFile"
if (-not $isAdmin) { Write-Host 'WARNING: not elevated. Machine logs may not be readable. Run as administrator for a complete report.' -ForegroundColor Yellow }

try {
Add-Line "Collect-DeviceLogs $ScriptVersion (read-only device log collector: Autopilot / ESP, apps, language deployment)"
Add-Line "Started: $($startedAt.ToString('yyyy-MM-dd HH:mm:ss')); parameters: Days=$Days; Deep=$($Deep.IsPresent)"
if ($UserView) {
    Add-Line 'User view: this report holds only the data of the requesting user and of the device. Not included (administrators only): enrollment account, tenant and Autopilot / ESP registry values, process command lines, contents of Intune Management Extension, Windows servicing (CBS, DISM, setup, Windows Update), Teams installer and crash report files, event message texts, data of other users.'
}

# ------------------------------------------------------------------------------------------------
Add-Section '1. Context'
Add-Line "Computer         : $env:COMPUTERNAME"
Add-Line "Identity         : $($identity.Name) ($($identity.User.Value)); elevated=$isAdmin; SYSTEM=$isSystem; 64-bit process=$([Environment]::Is64BitProcess); PowerShell $($PSVersionTable.PSVersion)"
Add-Line "PowerShell run   : $($PowerShellRun.Line)"
Invoke-Safe 'OS' {
    $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    $ubr = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue)
    "OS               : $($os.Caption) $($os.Version) (UBR $($ubr.UBR)); DisplayVersion=$($ubr.DisplayVersion); edition=$($ubr.EditionID); build lab=$($ubr.BuildLabEx)"
    "OS language      : MUILanguages=$($os.MUILanguages -join ','); OSLanguage=$($os.OSLanguage); CountryCode=$($os.CountryCode); Locale=$($os.Locale)"
    "Boot / uptime    : last boot $($os.LastBootUpTime.ToString('yyyy-MM-dd HH:mm:ss')); uptime $([int]((Get-Date) - $os.LastBootUpTime).TotalMinutes) minutes; now $((Get-Date).ToString('yyyy-MM-dd HH:mm:ss')) (UTC offset $([TimeZoneInfo]::Local.GetUtcOffset((Get-Date))))"
    "Memory (MB)      : total $([int]($os.TotalVisibleMemorySize / 1024)); free $([int]($os.FreePhysicalMemory / 1024))"
    "OS install date  : $($os.InstallDate.ToString('yyyy-MM-dd HH:mm:ss'))"
}
Invoke-Safe 'Computer' {
    $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
    $bios = Get-CimInstance -ClassName Win32_BIOS -ErrorAction SilentlyContinue
    if ($UserView) { "Hardware         : $($cs.Manufacturer) $($cs.Model); domain/workgroup '$($cs.Domain)' (user view: no serial number, no console user)" }
    else { "Hardware         : $($cs.Manufacturer) $($cs.Model); serial $($bios.SerialNumber); console user '$($cs.UserName)'; domain/workgroup '$($cs.Domain)'" }
}
Invoke-Safe 'Disk' {
    $types = @{ 0 = 'unknown'; 1 = 'no root'; 2 = 'removable'; 3 = 'local'; 4 = 'network'; 5 = 'CD/DVD/ISO'; 6 = 'RAM disk' }
    foreach ($disk in @(Get-CimInstance -ClassName Win32_LogicalDisk -ErrorAction Stop)) {
        $free = if ($disk.Size) { '{0} GB free of {1} GB' -f [math]::Round($disk.FreeSpace / 1GB, 1), [math]::Round($disk.Size / 1GB, 1) } else { 'no media / size unknown' }
        'Drive {0,-3}        : {1}; type {2}; file system {3}; label "{4}"' -f $disk.DeviceID, $free, $types[[int]$disk.DriveType], $disk.FileSystem, $disk.VolumeName
        if ($disk.DeviceID -eq $env:SystemDrive -and $disk.Size -and ($disk.FreeSpace / 1GB) -lt 6) {
            Add-Finding -Level ERROR -Text ('System drive {0} has only {1} GB free; language packs and app installations need several GB (0x80070070 = disk full).' -f $disk.DeviceID, [math]::Round($disk.FreeSpace / 1GB, 1))
        }
    }
    'Volumes without drive letter:'
    foreach ($volume in @(Get-CimInstance -ClassName Win32_Volume -ErrorAction SilentlyContinue | Where-Object { -not $_.DriveLetter })) {
        '    {0} label "{1}" {2} GB, {3} GB free, {4}' -f $volume.DeviceID, $volume.Label, [math]::Round($volume.Capacity / 1GB, 2), [math]::Round($volume.FreeSpace / 1GB, 2), $volume.FileSystem
    }
}
Invoke-Safe 'Time zone' { "Time zone        : $((Get-TimeZone).Id)" }
Invoke-Safe 'Sessions' {
    'Sessions (query user / quser):'
    $sessionLines = @(& "$env:SystemRoot\System32\quser.exe" 2>&1)
    if ($UserView) {
        # Only the header and the sessions of the requesting user. quser shows the short name only, and a local and a domain account can have the
        # same one: the session ID must also be one in which the SID of the caller runs explorer.exe. Not readable = not listed.
        $ownShort = ($script:CallerName -split '\\')[-1]
        $ownSessions = @(foreach ($explorer in @(Get-CimInstance -ClassName Win32_Process -Filter "Name = 'explorer.exe'" -ErrorAction SilentlyContinue)) {
                $owner = Invoke-CimMethod -InputObject $explorer -MethodName GetOwnerSid -ErrorAction SilentlyContinue
                if ($owner -and "$($owner.Sid)" -and "$($owner.Sid)" -ieq "$script:CallerSid") { [string]$explorer.SessionId }
            })
        $sessionLines = @($sessionLines | Select-Object -First 1) + @($sessionLines | Select-Object -Skip 1 | Where-Object { Test-OwnSessionLine -Line "$_" -ShortName $ownShort -SessionIds $ownSessions })
        '    (user view: sessions of other users are not listed)'
    }
    $sessionLines | ForEach-Object { "    $_" }
}
Invoke-Safe 'dsregcmd' {
    'dsregcmd /status (join state, tenant, MDM):'
    $dsreg = @(& "$env:SystemRoot\System32\dsregcmd.exe" /status 2>&1) | Where-Object { $_ -match ':' }
    if ($UserView) {
        # Join state only; tenant, device and user identifiers are for administrators.
        '    (user view: only the join and sign-in state, no tenant, device or user identifiers)'
        $dsreg = @($dsreg | Where-Object { $_ -match '^\s*(AzureAdJoined|EnterpriseJoined|DomainJoined|DeviceAuthStatus|NgcSet|AzureAdPrt|WamDefaultSet|WorkplaceJoined)\s*:' })
    }
    $dsreg | ForEach-Object { "    $_" } | Select-Object -First 120
}
Invoke-Safe 'Loaded profiles' {
    'ProfileList:'
    foreach ($key in @(Get-ChildItem -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList' -ErrorAction SilentlyContinue)) {
        if ($UserView -and $key.PSChildName -match '^S-1-(5-21|12-1)-[\d-]+$' -and $key.PSChildName -ne $script:CallerSid) { continue }
        $path = [string](Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction SilentlyContinue).ProfileImagePath
        $created = ''
        if ($path -and (Test-Path -LiteralPath $path -ErrorAction SilentlyContinue)) { $created = (Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue).CreationTime.ToString('yyyy-MM-dd HH:mm:ss') }
        '    {0}  {1}  folder created {2}; hive loaded={3}' -f $key.PSChildName, $path, $created, (Test-Path -LiteralPath "Registry::HKEY_USERS\$($key.PSChildName)")
    }
}

# ------------------------------------------------------------------------------------------------
Add-Section '2. Windows setup / ESP / Autopilot state'
# The state of the out-of-box experience comes from the setup registry below (OOBEInProgress). The former call of the API
# OOBEComplete compiled C# on the device (Add-Type); nothing is compiled on a device (as SYSTEM in Windows\Temp under 5.1).
Invoke-Safe 'Setup registry' {
    $setup = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\Setup' -ErrorAction Stop
    "HKLM\SYSTEM\Setup: OOBEInProgress=$($setup.OOBEInProgress); SystemSetupInProgress=$($setup.SystemSetupInProgress); SetupType=$($setup.SetupType); CmdLine='$($setup.CmdLine)'"
}
Invoke-Safe 'Setup processes' {
    $names = 'CloudExperienceHost', 'CloudExperienceHostBroker', 'oobe', 'msoobe', 'wwahost', 'SetupHost', 'WWAHost'
    $found = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Name -in $names })
    'Setup/ESP processes: ' + $(if ($found.Count) { ($found | ForEach-Object { "$($_.Name)($($_.Id))" }) -join ', ' } else { '(none)' })
}
Invoke-Safe 'Autopilot registry' {
    if ($UserView) {
        # Tenant name and ID, correlation and device IDs, the user of the Autopilot profile: administrators only (fail closed: nothing is printed).
        '(user view: the Autopilot registry values contain tenant and account data and are not part of this report)'
        return
    }
    Get-RegistryTree -Path 'HKLM:\SOFTWARE\Microsoft\Provisioning\Diagnostics\Autopilot' -MaxLines 150
    Get-RegistryTree -Path 'HKLM:\SOFTWARE\Microsoft\Provisioning\AutopilotSettings' -MaxLines 80
    Get-RegistryTree -Path 'HKLM:\SOFTWARE\Microsoft\Provisioning\AutopilotPolicyCache' -MaxLines 80
}
Invoke-Safe 'ESP tracking' {
    if ($UserView) {
        # The raw tree holds the SIDs and the diagnostics of every user; the per-app results below show the own phases.
        '(user view: the raw ESP tracking registry tree is not part of this report; see the ESP app results below)'
        return
    }
    Get-RegistryTree -Path 'HKLM:\SOFTWARE\Microsoft\Windows\Autopilot\EnrollmentStatusTracking' -MaxLines 400 -MaxValueLength 300
}
Invoke-Safe 'Enrollments' {
    $enrollmentNumber = 0
    foreach ($key in @(Get-ChildItem -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Enrollments' -ErrorAction SilentlyContinue)) {
        $values = Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction SilentlyContinue
        if ($values.ProviderID -eq 'MS DM Server' -or $values.EnrollmentType) {
            if ($UserView) {
                # No enrollment ID, no account (UPN) and no FirstSync tree: only whether and how the device is enrolled.
                $enrollmentNumber++
                'Enrollment {0}: ProviderID={1}; EnrollmentType={2}; EnrollmentState={3}; UPN=(administrators only)' -f $enrollmentNumber, $values.ProviderID, $values.EnrollmentType, $values.EnrollmentState
                continue
            }
            'Enrollment {0}: ProviderID={1}; EnrollmentType={2}; EnrollmentState={3}; UPN={4}' -f $key.PSChildName, $values.ProviderID, $values.EnrollmentType, $values.EnrollmentState, $values.UPN
            Get-RegistryTree -Path "$($key.PSPath)\FirstSync" -MaxLines 20
        }
    }
}
# The ESP pages as stored by Windows (JSON): state and text of every category / subcategory.
Invoke-Safe 'ESP categories' {
    ''
    '--- ESP categories (AutopilotSettings *Category.Status*, as shown on the ESP screen)'
    $settings = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Provisioning\AutopilotSettings' -ErrorAction Stop
    foreach ($property in @($settings.PSObject.Properties | Where-Object { $_.Name -like '*Category.Status*' } | Sort-Object Name)) {
        try { $json = "$($property.Value)" | ConvertFrom-Json -ErrorAction Stop }
        catch { "    $($property.Name): not readable as JSON"; continue }
        '    {0}: {1}' -f $property.Name, $json.categoryState
        foreach ($sub in @($json.PSObject.Properties | Where-Object { $_.Value -is [System.Management.Automation.PSCustomObject] })) {
            '        {0}: {1} - {2}' -f $sub.Name, $sub.Value.subcategoryState, $sub.Value.subcategoryStatusText
            if ("$($sub.Value.subcategoryState)" -eq 'failed') {
                Add-Finding -Level ERROR -Text "ESP $($property.Name) / $($sub.Name) failed: $($sub.Value.subcategoryStatusText)"
            }
        }
    }
}
# Every tracked app of the device phase (Device) and of each user phase (user SID), with name and error.
Invoke-Safe 'ESP app results' {
    ''
    '--- ESP app results (InstallationState: 1=not installed, 2=in progress, 3=completed, 4=failed)'
    $names = Get-ImeAppNames
    $guidPattern = '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}'
    $espRoot = 'HKLM:\SOFTWARE\Microsoft\Windows\Autopilot\EnrollmentStatusTracking'
    $count = 0
    foreach ($phase in @(Get-ChildItem -LiteralPath $espRoot -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -ne 'ESPTrackingInfo' -and (-not $UserView -or -not (Test-ForeignUserSid $_.PSChildName)) })) {
        $phaseName = if ($phase.PSChildName -eq 'Device') { 'device setup' } else { "account setup ($($phase.PSChildName))" }
        foreach ($provider in @(Get-ChildItem -LiteralPath "$($phase.PSPath)\Setup\Apps\Tracking" -ErrorAction SilentlyContinue)) {
            foreach ($app in @(Get-ChildItem -LiteralPath $provider.PSPath -ErrorAction SilentlyContinue)) {
                $count++
                $values = Get-ItemProperty -LiteralPath $app.PSPath -ErrorAction SilentlyContinue
                $id = ([regex]::Match($app.PSChildName, $guidPattern)).Value.ToLowerInvariant()
                $name = if ($id -and $names.ContainsKey($id)) { $names[$id] } else { '(name not in the IME logs)' }
                $errorText = Get-HResultText $values.ErrorHresult
                '    [{0}] {1} {2}: state={3}{4}' -f $phaseName, $app.PSChildName, $name, $values.InstallationState, $(if ($errorText) { "; error $errorText" } else { '' })
                if ($values.InstallationState -in 2, 4 -and $id) {
                    $null = $languageAppIds.Add($id)
                }
                if ($values.InstallationState -eq 4) {
                    $script:FailedEspApps.Add([pscustomobject]@{ Id = $id; Name = $name; Phase = $phaseName; Error = $errorText })
                    Add-Finding -Level ERROR -Text "ESP app failed in $phaseName : $name ($($app.PSChildName)), error $errorText"
                }
            }
        }
    }
    if (-not $count) { '    (no tracked apps; the ESP did not track apps on this device or the keys were removed)' }
}
# The Autopilot profile language can only be used in OOBE if its language pack is in the image.
Invoke-Safe 'Profile language vs image' {
    $profileLanguage = [string](Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Provisioning\Diagnostics\Autopilot' -ErrorAction SilentlyContinue).CloudAssignedLanguage
    $profileName = [string](Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Provisioning\Diagnostics\Autopilot' -ErrorAction SilentlyContinue).DeploymentProfileName
    if (-not $profileName) {
        # After the ESP the name can be only in the policy cache (JSON).
        $cache = [string](Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Provisioning\AutopilotPolicyCache' -ErrorAction SilentlyContinue).PolicyJsonCache
        $match = [regex]::Match($cache, '"DeploymentProfileName"\s*:\s*"([^"]+)"')
        if ($match.Success) { $profileName = $match.Groups[1].Value }
    }
    $imageLanguages = @((Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop).MUILanguages)
    ''
    $shownProfileName = if ($UserView) { '(administrators only)' } else { $profileName }
    "Autopilot profile '$shownProfileName': language '$profileLanguage'; language packs in the image (MUILanguages): $($imageLanguages -join ', ')"
    if (-not $profileName) {
        Add-Finding -Level WARN -Text 'No Autopilot profile downloaded (DeploymentProfileName missing): check the profile assignment / group tag and the network during OOBE.'
    }
    if ($profileLanguage -and $profileLanguage -notin '', 'os-default', 'user-select') {
        $pack = switch -Regex ($profileLanguage) { '^de-' { 'de-DE' } '^fr-' { 'fr-FR' } '^it-' { 'it-IT' } default { $profileLanguage } }
        if ($pack -notin $imageLanguages) {
            Add-Finding -Level WARN -Text "Autopilot profile language $profileLanguage needs the language pack $pack, which is not in the image ($($imageLanguages -join ', ')): OOBE stays in the image language and the pack must be downloaded during the ESP (about 30 minutes, needs Windows Update)."
        }
    }
}

# ------------------------------------------------------------------------------------------------
Add-Section '3. Processes and services that compete with Install-Language'
Invoke-Safe 'Processes' {
    $pattern = 'TiWorker|TrustedInstaller|dism|wusa|msiexec|wuauclt|usocoreworker|UpdateAssistant|MoUsoCoreWorker|SetupHost|IntuneManagementExtension|AgentExecutor|powershell|pwsh|CloudExperienceHost|InstallAgent|musnotification|sihclient|MusNotificationUx'
    $processes = @(Get-CimInstance -ClassName Win32_Process -ErrorAction Stop | Where-Object { $_.Name -match $pattern })
    foreach ($process in $processes) {
        $cmd = "$($process.CommandLine)"
        if ($cmd.Length -gt 300) { $cmd = $cmd.Substring(0, 300) + '...' }
        # User view: command lines of other sessions hold paths, account names and arguments.
        if ($UserView) { $cmd = '(administrators only)' }
        $started = if ($process.CreationDate) { $process.CreationDate.ToString('HH:mm:ss') } else { '' }
        '{0} pid={1} started={2} ws={3}MB cmd={4}' -f $process.Name, $process.ProcessId, $started, [int]($process.WorkingSetSize / 1MB), $cmd
    }
    if (-not $processes.Count) { '(no matching process)' }
}
Invoke-Safe 'CPU' {
    $samples = @(Get-CimInstance -ClassName Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'" -ErrorAction Stop)
    "CPU load now     : $($samples[0].PercentProcessorTime) %"
}
Invoke-Safe 'Services' {
    $names = 'wuauserv', 'TrustedInstaller', 'BITS', 'UsoSvc', 'InstallService', 'CryptSvc', 'DoSvc', 'IntuneManagementExtension', 'Schedule', 'W32Time', 'AppXSvc', 'ClipSVC', 'AppReadiness', 'StateRepository', 'WaaSMedicSvc', 'sppsvc'
    foreach ($name in $names) {
        $service = Get-CimInstance -ClassName Win32_Service -Filter "Name='$name'" -ErrorAction SilentlyContinue
        if ($service) { '{0,-26} state={1}; start mode={2}; account={3}' -f $name, $service.State, $service.StartMode, $service.StartName }
        else { '{0,-26} (not installed)' -f $name }
    }
}

# ------------------------------------------------------------------------------------------------
Add-Section '4. Restart indicators, servicing / Windows Update policy, proxy, time, network'
Invoke-Safe 'Pending restart' {
    $indicators = [ordered]@{
        'CBS RebootPending'            = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending'
        'CBS RebootInProgress'         = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootInProgress'
        'CBS PackagesPending'          = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\PackagesPending'
        'CBS SessionsPending'          = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\SessionsPending'
        'WU RebootRequired'            = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'
        'WU PostRebootReporting'       = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\PostRebootReporting'
        'Updates UpdateExeVolatile'    = 'HKLM:\SOFTWARE\Microsoft\Updates\UpdateExeVolatile'
    }
    foreach ($name in $indicators.Keys) { '{0,-28}: {1}' -f $name, $(if (Test-Path -LiteralPath $indicators[$name]) { 'PRESENT' } else { 'no' }) }
    $session = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -ErrorAction SilentlyContinue
    'PendingFileRenameOperations : ' + $(if ($session.PendingFileRenameOperations) { (@($session.PendingFileRenameOperations | Where-Object { $_ }) | Select-Object -First 10) -join ' | ' } else { 'no' })
    foreach ($file in 'C:\Windows\WinSxS\pending.xml', 'C:\Windows\WinSxS\poqexec.log') { if (Test-Path -LiteralPath $file) { "File present: $file" } }
}
Invoke-Safe 'Servicing policy' {
    Get-RegistryValues -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Servicing'
    Get-RegistryTree -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -MaxLines 60
    Get-RegistryTree -Path 'HKLM:\SOFTWARE\Microsoft\PolicyManager\current\device\Update' -MaxLines 80 -MaxValueLength 200
    Get-RegistryValues -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeviceGuard'
    Get-RegistryValues -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Printers' | Select-Object -First 0
    Get-RegistryTree -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LanguagePackManagement' -MaxLines 20
    Get-RegistryTree -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Control Panel\International' -MaxLines 20
    Get-RegistryTree -Path 'HKLM:\SOFTWARE\Policies\Microsoft\MUI' -MaxLines 20
    Get-RegistryTree -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' -MaxLines 40 | Where-Object { $_ -match 'Language|Locale|Update|Store|Block' }
    Get-RegistryTree -Path 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsStore' -MaxLines 20
}
Invoke-Safe 'Proxy' {
    'netsh winhttp show proxy:'
    @(& "$env:SystemRoot\System32\netsh.exe" winhttp show proxy 2>&1) | Where-Object { $_ } | ForEach-Object { "    $_" }
    Get-RegistryValues -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CurrentVersion\Internet Settings'
    Get-RegistryValues -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' | Where-Object { $_ -match 'Proxy|AutoConfig' }
}
Invoke-Safe 'Time sync' {
    'w32tm /query /status:'
    @(& "$env:SystemRoot\System32\w32tm.exe" /query /status 2>&1) | Where-Object { $_ } | Select-Object -First 12 | ForEach-Object { "    $_" }
}
Invoke-Safe 'Network' {
    'TCP tests (hosts used by Windows Update / language pack download):'
    foreach ($target in @(
            @('download.windowsupdate.com', 80), @('fe2cr.update.microsoft.com', 443), @('fe3cr.delivery.mp.microsoft.com', 443),
            @('dl.delivery.mp.microsoft.com', 80), @('tsfe.trafficshaping.dsp.mp.microsoft.com', 443), @('slscr.update.microsoft.com', 443),
            @('sls.update.microsoft.com', 443), @('login.microsoftonline.com', 443), @('manage.microsoft.com', 443)
        )) { '    ' + (Test-Port -HostName $target[0] -Port $target[1]) }
    'Network adapters up:'
    Get-CimInstance -ClassName Win32_NetworkAdapterConfiguration -Filter 'IPEnabled=true' -ErrorAction SilentlyContinue | ForEach-Object { '    {0}: IP {1}; DNS {2}' -f $_.Description, ($_.IPAddress -join ','), ($_.DNSServerSearchOrder -join ',') }
}

# ------------------------------------------------------------------------------------------------
Add-Section '5. Language state'
Invoke-Safe 'International current' {
    Import-Module International -ErrorAction Stop
    "Context of this report: $($identity.Name)"
    "Get-WinUILanguageOverride          : '$(Get-WinUILanguageOverride)'"
    "Get-Culture                        : $((Get-Culture).Name)"
    "Get-WinDefaultInputMethodOverride  : '$((Get-WinDefaultInputMethodOverride).InputMethodTip)'"
    "Get-WinHomeLocation                : GeoId $((Get-WinHomeLocation).GeoId)"
    $languageList = Get-WinUserLanguageList
    'Get-WinUserLanguageList            : ' + (($languageList | ForEach-Object { '{0}[{1}]' -f $_.LanguageTag, ($_.InputMethodTips -join ',') }) -join '; ')
    "Get-SystemPreferredUILanguage      : $(Get-SystemPreferredUILanguage)"
    "Get-WinSystemLocale                : $((Get-WinSystemLocale).Name)"
}
Invoke-Safe 'HKCU' {
    'Current user hive (HKCU):'
    Get-ProfileSettings -Root 'HKCU:'
}
Invoke-Safe 'Loaded user hives' {
    foreach ($key in @(Get-ChildItem -LiteralPath 'Registry::HKEY_USERS' -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^S-1-(5-21|12-1)-[\d-]+$' -and (-not $UserView -or $_.PSChildName -eq $script:CallerSid) })) {
        "Loaded user hive $($key.PSChildName):"
        Get-ProfileSettings -Root "Registry::HKEY_USERS\$($key.PSChildName)"
    }
}
Invoke-Safe 'HKU .DEFAULT' {
    'Sign-in screen / SYSTEM profile (HKEY_USERS\.DEFAULT):'
    Get-ProfileSettings -Root 'Registry::HKEY_USERS\.DEFAULT'
}
Invoke-Safe 'Installed languages' {
    Import-Module LanguagePackManagement -ErrorAction Stop
    'Get-InstalledLanguage:'
    # Get-InstalledLanguage returns its list as ONE object; enumerate it per language.
    foreach ($item in (Get-InstalledLanguage)) { foreach ($language in @($item)) { '    {0}: packs={1}; features={2}' -f $language.LanguageId, (@($language.LanguagePacks) -join ','), (@($language.LanguageFeatures) -join ',') } }
}
Invoke-Safe 'File based language check' {
    'MUI language folders in C:\Windows\System32 (xx-XX with a *.mui file):'
    foreach ($folder in @(Get-ChildItem -LiteralPath "$env:SystemRoot\System32" -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^[a-z]{2,3}-[A-Za-z0-9-]+$' })) {
        '    {0}  created {1}' -f $folder.Name, $folder.CreationTime.ToString('yyyy-MM-dd HH:mm:ss')
    }
    'C:\Windows\LanguagePacks: ' + $(if (Test-Path "$env:SystemRoot\LanguagePacks") { ((Get-ChildItem "$env:SystemRoot\LanguagePacks" -ErrorAction SilentlyContinue | ForEach-Object Name) -join ', ') } else { '(not present)' })
    Get-RegistryValues -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\MUI\Settings'
    Get-RegistryValues -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Nls\Language'
}
Invoke-Safe 'CBS language packages' {
    $packages = @(Get-ChildItem -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\Packages' -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match 'LanguagePack|Language-Pack|LanguageFeatures|Client-LanguagePack' })
    'CBS packages with language pack / features (registry, name | state | install time):'
    foreach ($package in ($packages | Sort-Object PSChildName)) {
        $values = Get-ItemProperty -LiteralPath $package.PSPath -ErrorAction SilentlyContinue
        $time = ''
        if ($values.InstallTimeHigh -ne $null -and $values.InstallTimeLow -ne $null) {
            try { $time = [DateTime]::FromFileTime([int64]$values.InstallTimeHigh * 4294967296 + [uint32]$values.InstallTimeLow).ToString('yyyy-MM-dd HH:mm:ss') } catch { }
        }
        '    {0} | CurrentState={1} | LastError={2} | {3}' -f $package.PSChildName, $values.CurrentState, $values.LastError, $time
    }
    if (-not $packages.Count) { '    (none found)' }
}
if ($Deep) {
    Invoke-Safe 'Get-WindowsCapability' {
        'Get-WindowsCapability -Online -Name Language.* (Deep):'
        Get-WindowsCapability -Online -Name 'Language.*' -ErrorAction Stop | Where-Object { $_.State -ne 'NotPresent' } | ForEach-Object { '    {0} : {1}' -f $_.Name, $_.State }
    }
    Invoke-Safe 'Get-WindowsPackage' {
        'Get-WindowsPackage -Online (language packs, Deep):'
        Get-WindowsPackage -Online -ErrorAction Stop | Where-Object { $_.PackageName -match 'LanguagePack|Language-Pack' } | ForEach-Object { '    {0} : {1}' -f $_.PackageName, $_.PackageState }
    }
}
else {
    Add-Line 'DISM based queries (Get-WindowsCapability / Get-WindowsPackage) skipped; use -Deep on an idle device.'
}

# ------------------------------------------------------------------------------------------------
Add-Section '6. Intune Management Extension'
Invoke-Safe 'IME log files' {
    "IME log folder: $imeFolder"
    if (Test-Path -LiteralPath $imeFolder) {
        Get-ChildItem -LiteralPath $imeFolder -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | ForEach-Object { '    {0}  {1} bytes  {2}' -f $_.Name, $_.Length, $_.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss') }
    }
    else { '    (not found: the Intune Management Extension is not installed yet, or the folder is not readable)' }
}
Invoke-Safe 'IME app ids' {
    $guidPattern = '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}'
    # Apps that the ESP marked as failed (InstallationState 4) or that are still running (2) were added in section 2
    # (device and user phases).
    foreach ($file in @(Get-ChildItem -LiteralPath $imeFolder -Filter 'IntuneManagementExtension*.log' -File -ErrorAction SilentlyContinue)) {
        foreach ($match in @(Select-FileLines -Path $file.FullName -Pattern 'DeviceLanguage|UserLanguage|Install-Language' -First 300)) {
            foreach ($guid in [regex]::Matches($match.Line, $guidPattern)) { $null = $languageAppIds.Add($guid.Value.ToLowerInvariant()) }
        }
    }
    'App IDs analyzed (language apps and apps the ESP marked as failed / running): ' + $(if ($languageAppIds.Count) { ($languageAppIds -join ', ') } else { '(none)' })
}
# For every failed ESP app: the AppWorkload.log lines BEFORE the failure (download, hash check, install command,
# installer exit code, detection) - the installer lines often do not contain the app ID themselves.
Invoke-Safe 'Failed app context' {
    $files = @(Get-ChildItem -LiteralPath $imeFolder -Filter 'AppWorkload*.log' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime)
    foreach ($app in $script:FailedEspApps) {
        ''
        "--- Failed ESP app $($app.Name) ($($app.Id)), $($app.Phase), error $($app.Error)"
        if (-not $app.Id) { continue }
        if ($UserView) { '    (user view: the IME log lines about this app are not part of this report)'; continue }
        $hit = $null
        # Prefer the ESP failure lines (closest to the installer run); later reporting lines also contain the app ID.
        foreach ($pattern in @("(Setting ErrorHresult .* for application $($app.Id))|(to Error for application $($app.Id))", "(EnforcementErrorCode.*$($app.Id))|($($app.Id).*EnforcementErrorCode)")) {
            foreach ($file in $files) {
                $last = @(Select-FileLines -Path $file.FullName -Pattern $pattern -Before 120 -After 3 -Last 1) | Select-Object -Last 1
                if ($last) { $hit = $last; $hitFile = $file.Name }
            }
            if ($hit) { break }
        }
        if (-not $hit) {
            '    (no failure line for this app in AppWorkload*.log; lines with the app ID:)'
            foreach ($file in $files) {
                @(Select-FileLines -Path $file.FullName -Pattern $app.Id -Last 40) | ForEach-Object {
                    $text = $_.Line; if ($text.Length -gt 400) { $text = $text.Substring(0, 400) + '...' }; "    [$($file.Name):$($_.LineNumber)] $text"
                }
            }
            continue
        }
        "    (120 lines before the failure in $hitFile, line $($hit.LineNumber))"
        foreach ($line in @($hit.Context.PreContext) + @($hit.Line) + @($hit.Context.PostContext)) {
            $text = ($line -replace '<!\[LOG\[', '' -replace '\]LOG\]!><time="([^"]+)" date="([^"]+)".*$', ' | $2 $1')
            if ($text.Length -gt 450) { $text = $text.Substring(0, 450) + '...' }
            "    $text"
        }
    }
    if (-not $script:FailedEspApps.Count) { '(no app failed in the ESP)' }
}
Invoke-Safe 'IME filtered' {
    if ($UserView) {
        # The IME logs contain accounts (UPN), user SIDs, tenant and device IDs and the app runs of every user.
        '(user view: the contents of the Intune Management Extension logs are not part of this report)'
        return
    }
    $files = @(Get-ChildItem -LiteralPath $imeFolder -Filter 'IntuneManagementExtension*.log' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime)
    $idPattern = if ($languageAppIds.Count) { ($languageAppIds -join '|') + '|' } else { '' }
    foreach ($file in $files) {
        Add-FilteredLines -Path $file.FullName -Pattern ($idPattern + 'DeviceLanguage|UserLanguage|0x87D1041C|0x87D1041D|0x80070005') -Last 300 -Title "IME lines about the language apps ($($file.Name))"
    }
    $latest = $files | Select-Object -Last 1
    if ($latest) { Add-FileTail -Path $latest.FullName -Tail 150 }
    # The Win32 app workload (download, detection, install command, exit code) is logged in AppWorkload.log.
    foreach ($name in 'AppWorkload*.log', 'AppActionProcessor*.log') {
        foreach ($file in @(Get-ChildItem -LiteralPath $imeFolder -Filter $name -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 2)) {
            if ($idPattern) { Add-FilteredLines -Path $file.FullName -Pattern $idPattern.TrimEnd('|') -Last 500 -Title "$($file.Name): lines about the language apps (by app ID)" }
            Add-FilteredLines -Path $file.FullName -Pattern 'exit code|ExitCode|Install failed|install error|Error|0x8' -Last 80 -Title "$($file.Name): errors and exit codes"
        }
    }
    foreach ($file in @(Get-ChildItem -LiteralPath $imeFolder -Filter 'AgentExecutor*.log' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 2)) {
        Add-FilteredLines -Path $file.FullName -Pattern ($idPattern + 'DeviceLanguage|UserLanguage|exit|timeout|error') -Last 120 -Title "AgentExecutor ($($file.Name))"
    }
}
Invoke-Safe 'Win32Apps registry' {
    $root = 'HKLM:\SOFTWARE\Microsoft\IntuneManagementExtension\Win32Apps'
    'Win32Apps state of the analyzed apps (ComplianceStateMessage / EnforcementStateMessage contain the error code):'
    $dumped = 0
    foreach ($key in @(Get-ChildItem -LiteralPath $root -Recurse -ErrorAction SilentlyContinue)) {
        # User view: only the keys of the device and of the caller; the user segment of the other keys is the object ID of another user.
        if ($UserView -and ((Test-ForeignUserSid $key.Name) -or -not (Test-OwnWin32AppsKey $key.Name))) { continue }
        $isLanguageApp = $false
        foreach ($id in $languageAppIds) { if ($key.PSChildName -like "*$id*" -or $key.Name -like "*$id*") { $isLanguageApp = $true } }
        if ($isLanguageApp) {
            $dumped++
            Get-RegistryValues -Path $key.PSPath -MaxValueLength 1500 | ForEach-Object { $_ -replace '^Microsoft\.PowerShell\.Core\\Registry::', '' }
        }
    }
    if (-not $dumped) {
        # The user view counts only the own and the device keys: the number of the other keys is the number of the other users.
        $topKeys = @(Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue | Where-Object { -not $UserView -or (Test-OwnWin32AppsKey $_.Name) })
        '(no Win32Apps key for a language app found; apps in the registry: ' + $topKeys.Count + $(if ($UserView) { ' own/device keys)' } else { ' user/device keys)' })
    }
}
Invoke-Safe 'IMECache' {
    foreach ($folder in "$env:SystemRoot\IMECache", "${env:ProgramFiles(x86)}\Microsoft Intune Management Extension\Content\Incoming") {
        "Folder $folder :"
        if (Test-Path -LiteralPath $folder) { Get-ChildItem -LiteralPath $folder -ErrorAction SilentlyContinue | ForEach-Object { '    {0}  {1}' -f $_.Name, $_.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss') } }
        else { '    (not found)' }
    }
}

# ------------------------------------------------------------------------------------------------
Add-Section '7. Windows servicing logs'
$cbs = "$env:SystemRoot\Logs\CBS\CBS.log"
$dism = "$env:SystemRoot\Logs\DISM\dism.log"
if (Test-Path -LiteralPath $cbs) {
    Add-FilteredLines -Path $cbs -Pattern 'Error\s|Failed|HRESULT = 0x8|CBS_E_|\[HRESULT\]' -Last 120 -Title 'CBS.log: errors'
    Add-FilteredLines -Path $cbs -Pattern 'Language-Pack|LanguagePack|Microsoft-Windows-Client-Language' -Last 60 -Title 'CBS.log: language pack lines'
    Add-FileTail -Path $cbs -Tail 200
}
else { Add-Line "Not found: $cbs" }
# CBS.log is rotated into CbsPersist_*.log / .cab after a few MB (the failing session can be in an older file).
Invoke-Safe 'CBS folder' {
    '--- C:\Windows\Logs\CBS (all files; CbsPersist_*.cab are compressed older CBS logs, expand them with: expand -F:* <file>.cab <folder>)'
    Get-ChildItem -LiteralPath "$env:SystemRoot\Logs\CBS" -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | ForEach-Object { '    {0}  {1} bytes  {2}' -f $_.Name, $_.Length, $_.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss') }
}
foreach ($file in @(Get-ChildItem -LiteralPath "$env:SystemRoot\Logs\CBS" -Filter '*.log' -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'CBS.log' } | Sort-Object LastWriteTime | Select-Object -Last 3)) {
    Add-FilteredLines -Path $file.FullName -Pattern 'Error\s|0x800f|0x8007|CBS_E_|Failed to perform operation' -Last 80 -Title "$($file.Name): errors"
}
if (Test-Path -LiteralPath $dism) {
    Add-FilteredLines -Path $dism -Pattern 'Error|Failed|0x8' -Last 80 -Title 'dism.log: errors'
    Add-FileTail -Path $dism -Tail 120
}
else { Add-Line "Not found: $dism" }
foreach ($file in "$env:SystemRoot\Panther\setupact.log", "$env:SystemRoot\Panther\UnattendGC\setupact.log", "$env:SystemRoot\SoftwareDistribution\ReportingEvents.txt", "$env:SystemRoot\Logs\WindowsUpdate\WindowsUpdate.log") {
    if (Test-Path -LiteralPath $file) { Add-FileTail -Path $file -Tail 80 } else { Add-Line "Not found: $file" }
}
Add-Line ''
Add-Line "Other servicing logs present: $((@(Get-ChildItem -LiteralPath "$env:SystemRoot\Logs" -Directory -ErrorAction SilentlyContinue | ForEach-Object Name)) -join ', ')"

# ------------------------------------------------------------------------------------------------
Add-Section "8. Event logs (last $Days days)"
foreach ($summaryLog in @('System', 'Application', 'Microsoft-Windows-WindowsUpdateClient/Operational', 'Microsoft-Windows-DeviceManagement-Enterprise-Diagnostics-Provider/Admin')) {
    Invoke-Safe "Event log summary $summaryLog" { Get-EventCountSummary -LogName $summaryLog -Days $Days }
}
Add-Line ''
Add-Line 'Details of single events:'
foreach ($spec in @(
        @{ Log = 'Setup'; Level = $null; Max = 80 },
        @{ Log = 'Microsoft-Windows-MUI/Admin'; Level = $null; Max = 40 },
        @{ Log = 'Microsoft-Windows-MUI/Operational'; Level = $null; Max = 40 },
        @{ Log = 'Microsoft-Windows-LanguagePackSetup/Operational'; Level = $null; Max = 40 },
        @{ Log = 'Microsoft-Windows-WindowsUpdateClient/Operational'; Level = $null; Max = 80 },
        @{ Log = 'Microsoft-Windows-DeviceManagement-Enterprise-Diagnostics-Provider/Admin'; Level = (1, 2, 3); Max = 80 },
        @{ Log = 'Microsoft-Windows-ModernDeployment-Diagnostics-Provider/Autopilot'; Level = $null; Max = 80 },
        @{ Log = 'Microsoft-Windows-ModernDeployment-Diagnostics-Provider/ManagementService'; Level = $null; Max = 60 },
        @{ Log = 'Microsoft-Windows-TaskScheduler/Operational'; Level = (1, 2, 3); Max = 40 },
        @{ Log = 'Microsoft-Windows-International-RegionalOptionsControlPanel/Operational'; Level = $null; Max = 30 },
        @{ Log = 'Application'; Level = (1, 2); Max = 60 },
        @{ Log = 'System'; Level = (1, 2); Max = 60 },
        @{ Log = 'Microsoft-Windows-Kernel-Power/Thermal-Operational'; Level = $null; Max = 0 }
    )) {
    if ($spec.Max -le 0) { continue }
    Invoke-Safe "Event log $($spec.Log)" { Get-EventSummary -LogName $spec.Log -Level $spec.Level -Max $spec.Max }
}
Invoke-Safe 'Event log: servicing providers' {
    Get-EventSummary -LogName 'System' -Level $null -Max 40 -ProviderLike 'TrustedInstaller|Servicing|WindowsUpdateClient|Microsoft-Windows-Kernel-General|User32|Microsoft-Windows-Kernel-Power|EventLog'
}

# ------------------------------------------------------------------------------------------------
Add-Section '9. Crash reports (WER) of servicing / PowerShell processes'
# Users can create folders and files here: the section has a time limit, follows no link and reads at most 64 KB of a file.
Invoke-SafeLimited -Label 'WER' -Seconds 60 -Variables @{ Days = $Days; UserView = [bool]$UserView } -Script {
    $limit = (Get-Date).AddDays(-$Days)
    $reports = @()
    foreach ($folder in "$env:ProgramData\Microsoft\Windows\WER\ReportArchive", "$env:ProgramData\Microsoft\Windows\WER\ReportQueue") {
        if (Test-Path -LiteralPath $folder) { $reports += @(Get-ChildItem -LiteralPath $folder -Directory -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -gt $limit -and -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) }) }
    }
    "WER reports in the last $Days days: $($reports.Count)"
    foreach ($report in @($reports | Sort-Object LastWriteTime -Descending | Select-Object -First 25)) { '    {0}  {1}' -f $report.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'), $report.Name }
    foreach ($report in @($reports | Where-Object { $_.Name -match 'dism|TiWorker|powershell|TrustedInstaller|LanguagePack|CloudExperienceHost|AppCrash' } | Sort-Object LastWriteTime -Descending | Select-Object -First 4)) {
        $wer = Join-Path $report.FullName 'Report.wer'
        if ($UserView) { '    (user view: the contents of the crash reports are not part of this report)'; break }
        $werFile = Get-Item -LiteralPath $wer -Force -ErrorAction SilentlyContinue
        if ($werFile -and -not $werFile.PSIsContainer -and -not ($werFile.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            ''
            "--- $wer"
            try {
                $reader = New-Object System.IO.StreamReader([IO.File]::Open($wer, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]'ReadWrite, Delete'))
                try {
                    $buffer = New-Object char[] 32768
                    $count = $reader.ReadBlock($buffer, 0, $buffer.Length)
                }
                finally { $reader.Dispose() }
                (New-Object string($buffer, 0, $count)) -split '\r?\n' | Select-Object -First 60 | ForEach-Object { "    $_" }
            }
            catch { "    not readable: $($_.Exception.Message)" }
        }
    }
}

# ------------------------------------------------------------------------------------------------
# MSIX / AppX apps (e.g. the new Teams installed by teamsbootstrapper.exe as a Win32 app) are deployed to the
# AppX default volume. 0x80073D3F (ERROR_INSTALL_DRIVE_NOT_FOUND) means that this volume or a drive used by the
# deployment does not exist (e.g. "Change where new content is saved" or a policy points to a removed drive).
Add-Section '10. AppX / MSIX deployment (Store and MSIX apps, new Teams)'
$failedAppx = @($script:FailedEspApps | Where-Object { $_.Error -match '0x80073[CD]' }).Count -gt 0
Invoke-Safe 'AppX volumes' {
    Import-Module Appx -ErrorAction Stop
    $default = Get-AppxDefaultVolume -ErrorAction Stop
    $volumes = @(Get-AppxVolume -ErrorAction Stop)
    'AppX volumes (Get-AppxVolume):'
    foreach ($volume in $volumes) {
        '    {0}  PackageStorePath={1}  IsOffline={2}  IsSystemVolume={3}  SupportsHardLinks={4}' -f $volume.Name, $volume.PackageStorePath, $volume.IsOffline, $volume.IsSystemVolume, $volume.SupportsHardLinks
        if ($volume.IsOffline) { Add-Finding -Level ERROR -Text "AppX volume $($volume.PackageStorePath) is offline: MSIX/AppX installations to it fail (0x80073D3F). Remove it (Remove-AppxVolume) or reconnect the drive." }
    }
    "AppX default volume (Get-AppxDefaultVolume): $($default.PackageStorePath)  IsOffline=$($default.IsOffline)  IsSystemVolume=$($default.IsSystemVolume)"
    $root = [System.IO.Path]::GetPathRoot([string]$default.PackageStorePath)
    if ($root -and -not (Test-Path -LiteralPath $root)) {
        Add-Finding -Level ERROR -Text "AppX default volume points to $($default.PackageStorePath), but drive $root does not exist: MSIX/AppX installations fail with 0x80073D3F. Fix: Set-AppxDefaultVolume -Volume (Get-AppxVolume | Where-Object IsSystemVolume)."
    }
    elseif (-not $default.IsSystemVolume) {
        Add-Finding -Level WARN -Text "AppX default volume is not the system volume ($($default.PackageStorePath)); new apps are installed there."
    }
    elseif ($failedAppx) {
        Add-Finding -Level INFO -Text 'An app failed with an AppX deployment error and the AppX default volume is the system volume and online: the volume is not the cause. See the in-box app removal policy and the AppX event logs (section 12).'
    }
}
Invoke-Safe 'AppX registry and policies' {
    ''
    '--- AppX package root and volumes (registry)'
    Get-RegistryValues -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Appx' | Where-Object { $_ -match 'PackageRoot|PackageRepositoryRoot|key not found' }
    Get-RegistryTree -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Appx\PackageVolumes' -MaxLines 30
    ''
    '--- AppX policies (GPO / ADMX registry and Intune PolicyManager)'
    Get-RegistryTree -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Appx' -MaxLines 40
    Get-RegistryTree -Path 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsStore' -MaxLines 20
    Get-RegistryTree -Path 'HKLM:\SOFTWARE\Microsoft\PolicyManager\current\device\ApplicationManagement' -MaxLines 60 -MaxValueLength 300
    Get-RegistryTree -Path 'HKLM:\SOFTWARE\Microsoft\PolicyManager\current\device\Storage' -MaxLines 60 -MaxValueLength 300
    ''
    "WindowsApps folders on the drives (where AppX packages are stored):"
    foreach ($disk in @(Get-CimInstance -ClassName Win32_LogicalDisk -ErrorAction SilentlyContinue)) {
        foreach ($folder in "$($disk.DeviceID)\Program Files\WindowsApps", "$($disk.DeviceID)\WindowsApps") {
            if (Test-Path -LiteralPath $folder -ErrorAction SilentlyContinue) { "    $folder" }
        }
    }
}
Invoke-Safe 'Teams packages' {
    ''
    '--- New Teams (MSTeams) and other packages of failed AppX apps'
    Import-Module Appx -ErrorAction Stop
    if ($isAdmin) {
        $packages = @(Get-AppxPackage -AllUsers -Name '*MSTeams*' -ErrorAction Stop)
        $scope = 'any user (Get-AppxPackage -AllUsers)'
    }
    else {
        $packages = @(Get-AppxPackage -Name '*MSTeams*' -ErrorAction Stop)
        $scope = 'the current user (not elevated: other users are not visible)'
    }
    if (-not $packages.Count) { "    MSTeams is not installed for $scope." }
    foreach ($package in $packages) {
        '    {0} {1} ({2}); status {3}; location {4}' -f $package.Name, $package.Version, $package.Architecture, $package.Status, $package.InstallLocation
        foreach ($user in @($package.PackageUserInformation | Where-Object { -not $UserView -or $_.UserSecurityId.Sid -eq $script:CallerSid })) { "        user $($user.UserSecurityId.Username) ($($user.UserSecurityId.Sid)): $($user.InstallState)" }
    }
    'Provisioned for new users (AppxAllUserStore, registry):'
    $provisioned = @(Get-ChildItem -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Appx\AppxAllUserStore\Applications' -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match 'Teams' })
    if ($provisioned.Count) { $provisioned | ForEach-Object { "    $($_.PSChildName)" } } else { '    (MSTeams is not provisioned)' }
    if ($Deep) {
        'Get-AppxProvisionedPackage -Online (Deep):'
        Get-AppxProvisionedPackage -Online -ErrorAction Stop | Where-Object { $_.DisplayName -match 'Teams' } | ForEach-Object { "    $($_.PackageName) $($_.Version)" }
    }
}
Invoke-SafeLimited -Label 'Teams bootstrapper logs' -Seconds 120 -Functions @('Test-TrustedLogFile', 'Get-FileText') `
    -Variables @{ outFile = $outFile; trustedOwners = $trustedOwners; UserView = [bool]$UserView } -Script {
    ''
    '--- Teams installer logs (teamsbootstrapper, MSTeams), newest first'
    $folders = @("$env:SystemRoot\Temp", "$env:SystemRoot\SystemTemp", "$env:ProgramData\Microsoft\Teams", $env:TEMP, "$env:SystemRoot\IMECache") | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -Unique
    $untrusted = 0
    $logs = @(foreach ($folder in $folders) {
            foreach ($candidate in @(Get-ChildItem -LiteralPath $folder -Recurse -Depth 2 -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -match 'teams' -and $_.Extension -in '.log', '.txt', '.json' -and $_.FullName -ne $outFile })) {
                if (Test-TrustedLogFile -File $candidate -Root $folder -TrustedOwnerSids $trustedOwners) { $candidate } else { $untrusted++ }
            }
        }) | Sort-Object LastWriteTime -Descending
    if (-not $logs.Count) { '    (no Teams installer log found in ' + ($folders -join ', ') + ')' }
    if ($untrusted) { "    ($untrusted file(s) skipped: link, or owner is not SYSTEM, administrators, TrustedInstaller or the running account)" }
    foreach ($log in @($logs | Select-Object -First 15)) { '    {0}  {1} bytes  {2}' -f $log.FullName, $log.Length, $log.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss') }
    if ($UserView -and $logs.Count) { '    (user view: the contents of the Teams installer logs are not part of this report)' }
    foreach ($log in @($logs | Select-Object -First 2)) {
        if ($UserView) { break }
        ''
        try { Get-FileText -Path $log.FullName -Tail 120 } catch { "--- $($log.FullName) : not readable: $($_.Exception.Message)" }
    }
}
Invoke-Safe 'IMECache of failed apps' {
    foreach ($app in $script:FailedEspApps) {
        if (-not $app.Id) { continue }
        foreach ($folder in @(Get-ChildItem -LiteralPath "$env:SystemRoot\IMECache" -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -like "$($app.Id)*" })) {
            "IMECache of $($app.Name): $($folder.FullName)"
            Get-ChildItem -LiteralPath $folder.FullName -Recurse -File -Force -ErrorAction SilentlyContinue | Select-Object -First 30 | ForEach-Object { '    {0}  {1} bytes' -f $_.FullName.Substring($folder.FullName.Length), $_.Length }
        }
    }
}
foreach ($spec in @(
        @{ Log = 'Microsoft-Windows-AppXDeploymentServer/Operational'; Level = (1, 2, 3); Max = 100 },
        @{ Log = 'Microsoft-Windows-AppXDeployment/Operational'; Level = (1, 2, 3); Max = 40 },
        @{ Log = 'Microsoft-Windows-AppxPackaging/Operational'; Level = (1, 2, 3); Max = 40 }
    )) {
    Invoke-Safe "Event log $($spec.Log)" { Get-EventSummary -LogName $spec.Log -Level $spec.Level -Max $spec.Max }
}
Invoke-Safe 'AppX events about Teams' {
    Get-EventSummary -LogName 'Microsoft-Windows-AppXDeploymentServer/Operational' -Level $null -Max 60 -MessageLike 'MSTeams|0x80073D3F'
}
# Policy "Remove default Microsoft Store packages from the system" (RemoveDefaultMicrosoftStorePackages, Windows 11
# Enterprise/Education): selected apps are removed AND blocked from reinstallation while they stay selected. A blocked
# installation fails with 0x80073D3F and AppXDeploymentServer event 762 "RemoveDefaultPackages uninstall override
# policy successfully blocked package <family>".
Invoke-Safe 'In-box app removal policy' {
    ''
    '--- Policy "Remove default Microsoft Store packages" (RemoveDefaultMicrosoftStorePackages)'
    $policyPath = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Appx\RemoveDefaultMicrosoftStorePackages'
    $policy = Get-ItemProperty -LiteralPath $policyPath -ErrorAction SilentlyContinue
    $removed = New-Object System.Collections.Generic.List[string]
    if (-not $policy) { '    not configured' }
    else {
        "    Enabled=$($policy.Enabled); DynamicRemovalList='$($policy.DynamicRemovalList)'"
        foreach ($key in @(Get-ChildItem -LiteralPath $policyPath -ErrorAction SilentlyContinue)) {
            $remove = (Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction SilentlyContinue).RemovePackage
            if ("$remove" -eq '1') { $removed.Add($key.PSChildName) }
        }
        foreach ($family in @("$($policy.DynamicRemovalList)" -split '[;,\s]+' | Where-Object { $_ })) { $removed.Add($family) }
        '    Removed and blocked from (re)installation: ' + $(if ($removed.Count) { $removed -join ', ' } else { '(none)' })
        if ("$($policy.Enabled)" -eq '1' -and ($removed -match '^MSTeams_')) {
            Add-Finding -Level ERROR -Text 'Policy "Remove default Microsoft Store packages" removes MSTeams_8wekyb3d8bbwe (new Teams for work or school) and blocks its installation: a Teams app deployment fails with 0x80073D3F. Fix in Intune: set MSTeams to false / deselect "Microsoft Teams" in that policy (Settings catalog: Windows Components > App Package Deployment), sync, then reinstall Teams.'
        }
    }
    $blocked = @(Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-AppXDeploymentServer/Operational'; Id = 762; StartTime = (Get-Date).AddDays(-$Days) } -MaxEvents 500 -ErrorAction SilentlyContinue)
    $families = @($blocked | ForEach-Object { ([regex]::Match("$($_.Message)".Trim(), 'blocked package (\S+?)\.?$')).Groups[1].Value } | Where-Object { $_ } | Select-Object -Unique)
    "    Event 762 (installation blocked by this policy) in the last $Days days: $($blocked.Count)" + $(if ($families.Count) { " - packages: $($families -join ', ')" } else { '' })
    foreach ($family in $families) {
        if ($family -notmatch '^MSTeams_' -or -not ($removed -match '^MSTeams_')) {
            Add-Finding -Level ERROR -Text "Installation of $family was blocked by the policy ""Remove default Microsoft Store packages"" (AppXDeploymentServer event 762, error 0x80073D3F). Deselect the app in that policy, sync, then reinstall."
        }
    }
}
}
catch {
    Add-Line "[collector] aborted: $($_.Exception.Message)"
    $script:Problems.Add("aborted: $($_.Exception.Message)")
}
finally {
    # Findings at the end of the report (the report is written while it is collected) and on the console.
    Add-Line ''
    Add-Line ('=' * 110)
    Add-Line 'AUTOMATIC FINDINGS (summary of the sections above; not exhaustive - read the sections for details)'
    Add-Line ('=' * 110)
    if (-not $script:Findings.Count) { Add-Line '(no automatic finding)' }
    foreach ($finding in $script:Findings) { Add-Line $finding }
    Add-Line ''
    Add-Line ('=' * 110)
    Add-Line "End of report. Duration $([int]((Get-Date) - $startedAt).TotalSeconds) seconds. Collector problems: $($script:Problems.Count)"
    foreach ($problem in $script:Problems) { Add-Line "    $problem" }
    $writer.Flush()
    $writer.Dispose()
}

Write-Host ''
if ($script:Findings.Count) {
    Write-Host 'Automatic findings:' -ForegroundColor Cyan
    foreach ($finding in $script:Findings) {
        $color = if ($finding -like '`[ERROR`]*') { 'Red' } elseif ($finding -like '`[WARN`]*') { 'Yellow' } else { 'Gray' }
        Write-Host "  $(Hide-OtherUsers $finding)" -ForegroundColor $color
    }
}
Write-Host "Done. Send this file for analysis: $outFile ($([math]::Round((Get-Item -LiteralPath $outFile).Length / 1KB)) KB)" -ForegroundColor Green
if (-not $isAdmin) { Write-Host 'The report is incomplete because the script did not run elevated.' -ForegroundColor Yellow }
