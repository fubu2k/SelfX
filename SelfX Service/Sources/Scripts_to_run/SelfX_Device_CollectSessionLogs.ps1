<#
.SYNOPSIS
    Terminal server: builds a package with the logs of the own session and saves it in the folder of the user.

.DESCRIPTION
    Runs as the signed-in user from the SelfX window, in its own process, and only on a terminal server (catalog entries
    Q_/D_Device_SendSessionLogs, Environment TerminalServer). It runs with the rights of the user and never calls the SelfX service: the
    system action "Collect the device logs and send them to the support by e-mail" stays hidden on a terminal server and is refused by the service.
    The package holds only data of the own account and the own session (SessionReport.ps1): SelfX version, mode, Windows build, the
    system information of the session (without the rows of the class Server), and the own SelfX logs of the account (Logs\Users\<own SID>).
    No logs of the machine, no event logs, nothing of another user. The privacy filter (SelfXPrivacy.ps1) runs over every line.
    The package is written to Downloads\<Report_Folder_Name> of the user as SessionLogs-<device>-<time>.zip (.txt with
    DeviceLogs_Compress = False in Tool_Config.xml); own SelfX files in that folder older than 14 days are deleted. The window then
    opens a new e-mail for the file (Post_Action MailSessionReport); nothing is sent automatically.
    DeviceLogs_Days of Tool_Config.xml (1-60, default 7) sets how many days of the own logs are read.
    Logs to ProgramData\SelfXService\Logs\Users\<SID> (SelfXLog.ps1).
    Exit 0 = package written; 1 = the package could not be written; 4 = no usable folder for the package (Get-SelfXSessionNoFolderExitCode
    of SupportReport.ps1; the window shows Report_Folder_Failed_Text for it).

.PARAMETER ReportFolderB64
    Name of the folder in Downloads as Base64 of the UTF-8 text (only A-Z a-z 0-9 + / =). The window takes it from the language file
    (Report_Folder_Name); the name is checked again here (Get-SelfXReportFolderName). Empty or invalid = the English default.

.NOTES
    Name    : SelfX_Device_CollectSessionLogs.ps1
    Package : SelfX Service
    Context : User
    Version : 3.1.5
    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-12-04  fubu2k               R8b: initial version (session report of a terminal server)
    3.1.1    2026-12-04  fubu2k               R8b-R: exit code of the missing folder as a constant of SupportReport.ps1; the selection passes the found number; no empty catch, the log names only the type of an exception
    3.1.2    2026-12-04  fubu2k               R4: Get-SelfXSessionConfigValue: the policy of SelfX (SelfXPolicy.ps1, loaded with SelfXLog.ps1) comes before
                                              Tool_Config.xml
    3.1.3    2026-12-05  fubu2k               Comment only: the name of the system action in the description is the current one
    3.1.4    2026-12-08  fubu2k               Folders ProgramFiles\SelfXService and ProgramData\SelfXService
    3.1.5    2026-12-13  fubu2k               F34: UsersRoot defaults to Logs\Users below Get-SelfXLogDataRoot when SelfXPaths.ps1 is loaded
#>
[CmdletBinding()]
param(
    [ValidatePattern('^[A-Za-z0-9+/]{0,400}={0,2}$')][string]$ReportFolderB64 = ''
)

function Get-SelfXSessionConfigValue {
    # Value of Tool_Config.xml (element below GUI_Config) or the default. The file is read as XML without DTD and without resolver.
    param([string]$ConfigPath, [string]$Name, [string]$Default)
    try {
        Add-SelfXSessionRead -Kind Config -Detail $ConfigPath
        $config = New-Object System.Xml.XmlDocument
        $config.XmlResolver = $null
        $settings = New-Object System.Xml.XmlReaderSettings
        $settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
        $settings.XmlResolver = $null
        $reader = [System.Xml.XmlReader]::Create($ConfigPath, $settings)
        try { $config.Load($reader) } finally { $reader.Dispose() }
        # R4: the policy of SelfX comes before the file (in memory only).
        if (Get-Command -Name Get-SelfXPolicy -CommandType Function -ErrorAction SilentlyContinue) { $null = Add-SelfXPolicyToConfig -Document $config -File 'Tool_Config.xml' -Policy (Get-SelfXPolicy) }
        $node = $config.SelectSingleNode("/GUI_Config/$Name")
        if ($node -and -not [string]::IsNullOrWhiteSpace($node.InnerText)) { return $node.InnerText.Trim() }
    } catch { Write-SelfXLog ('Session report: Tool_Config.xml could not be read, the default of {0} is used ({1}).' -f $Name, $_.Exception.GetType().Name) 'Warning' }
    return $Default
}

function ConvertFrom-SelfXFolderNameBase64 {
    # The folder name of the window: only a Base64 text that decodes to valid UTF-8, otherwise an empty text (the default name is used).
    param([AllowNull()][AllowEmptyString()][string]$Value)
    if ($Value -cnotmatch '^[A-Za-z0-9+/]{1,400}={0,2}\z') { return '' }
    try {
        $encoding = New-Object System.Text.UTF8Encoding($false, $true)
        return $encoding.GetString([Convert]::FromBase64String($Value))
    } catch { return '' }
}

function Invoke-SelfXSessionLogs {
    # Builds the package and returns the exit code (0, 1 or 4). ReportFolder, UsersRoot and LocalRoot are only for tests.
    param(
        [Parameter(Mandatory = $true)][string]$CodeRoot,
        [string]$ReportFolderB64 = '',
        [string]$ReportFolder = '',
        [string]$UsersRoot = $(if (Get-Command -Name Get-SelfXLogDataRoot -CommandType Function -ErrorAction Ignore) { Join-Path (Get-SelfXLogDataRoot) 'Logs\Users' } else { Join-Path $env:ProgramData 'SelfXService\Logs\Users' }),
        [string]$LocalRoot = (Join-Path $env:LOCALAPPDATA 'SelfX\Logs'),
        [string]$ConfigPath = ''
    )
    $ErrorActionPreference = 'Stop'
    try {
        Clear-SelfXSessionReadLog
        $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        if (-not $ConfigPath) { $ConfigPath = Get-SelfXConfigPath -Name 'Tool_Config.xml' -CodeRoot $CodeRoot }

        # Folder of the user: Downloads\<name> with the checks of B-2 (no link, no network drive, not in OneDrive), else the folder of SelfX.
        if (-not $ReportFolder) {
            $name = Get-SelfXReportFolderName (ConvertFrom-SelfXFolderNameBase64 $ReportFolderB64)
            $resolved = Resolve-SelfXUserReportFolder -Name $name
            if ($resolved.Fallback) { Write-SelfXLog "Session report: the folder in Downloads cannot be used ($($resolved.Reason)); the folder of SelfX in the profile is used." 'Warning' }
            if (-not "$($resolved.Path)") {
                Write-SelfXLog "Session report: no usable folder for the package ($($resolved.Reason))." 'Error'
                Write-Output 'No usable folder for the package.'
                return (Get-SelfXSessionNoFolderExitCode)
            }
            $ReportFolder = "$($resolved.Path)"
        }
        $deleted = Remove-SelfXOldReportFiles -Folder $ReportFolder -Sid $sid
        if ($deleted) { Write-SelfXLog "Session report: $deleted old file(s) removed from the report folder." }

        $days = ConvertTo-SelfXLogDays (Get-SelfXSessionConfigValue -ConfigPath $ConfigPath -Name 'DeviceLogs_Days' -Default '7')
        $compress = (Get-SelfXSessionConfigValue -ConfigPath $ConfigPath -Name 'DeviceLogs_Compress' -Default 'True') -ne 'False'

        $facts = Get-SelfXSessionFacts -CodeRoot $CodeRoot
        # The system information of the session: the rows a normal user sees on a terminal server (no rows of the class Server, also not
        # for an administrator), no connection kinds.
        $items = @()
        try {
            Add-SelfXSessionRead -Kind SystemInfo -Detail 'Get-SelfXSystemInfo -TerminalServer -ServerRows $false'
            $items = @(Get-SelfXSystemInfo -TerminalServer -ServerRows $false)
        } catch { Write-SelfXLog "Session report: the system information could not be collected ($($_.Exception.GetType().Name))." 'Warning' }

        $selection = Get-SelfXSessionLogSelection -UsersRoot $UsersRoot -LocalRoot $LocalRoot -Sid $sid -Days $days
        $context = New-SelfXSessionPrivacyContext -Sid $sid
        $roots = @((Join-Path $UsersRoot $sid), $LocalRoot)
        $report = New-SelfXSessionReport -Folder $ReportFolder -Facts $facts -InfoItems $items -LogFiles @($selection.Files) -FoundLogs $selection.Found `
            -Context $context -AllowedRoots $roots -Sid $sid -Compress $compress
        Write-SelfXLog ('Session report written: {0} log(s), {1} KB of log text, {2} note(s).' -f $report.Logs, [Math]::Round($report.Bytes / 1KB), @($report.Notes).Count)
        Write-Output ('Report: {0}' -f (Split-Path -Leaf $report.Path))
        return 0
    } catch {
        Write-SelfXLog "Session report failed: $($_.Exception.GetType().Name)" 'Error'
        Write-Output 'The session report could not be written.'
        return 1
    }
}

# Dot-sourcing (tests) only defines the functions; the window starts the script with -File.
if ($MyInvocation.InvocationName -ne '.') {
    $CodeRoot = Split-Path -Parent $PSScriptRoot
    # Logging to ProgramData\SelfXService\Logs\Users\<SID> (SelfXLog.ps1 in the install folder); the action also works without it.
    $SelfXLogScript = Join-Path $CodeRoot 'SelfXLog.ps1'
    if (Test-Path -LiteralPath $SelfXLogScript) { . $SelfXLogScript; Initialize-SelfXLog -Component ([IO.Path]::GetFileNameWithoutExtension($PSCommandPath)) }
    else { function Write-SelfXLog { param($Message, $Level) } }
    $exitCode = 1
    try {
        foreach ($helper in 'SelfXPaths.ps1', 'SelfXEnvironment.ps1', 'SelfXNetwork.ps1', 'SystemInfo.ps1', 'SelfXPrivacy.ps1', 'SupportReport.ps1', 'SessionReport.ps1') {
            $helperPath = Join-Path $CodeRoot $helper
            if (-not (Test-Path -LiteralPath $helperPath -PathType Leaf)) { throw "$helper is missing in the installation folder." }
            . $helperPath
        }
        $exitCode = [int](Invoke-SelfXSessionLogs -CodeRoot $CodeRoot -ReportFolderB64 $ReportFolderB64 | Select-Object -Last 1)
    } catch {
        Write-SelfXLog "Session report failed: $($_.Exception.GetType().Name)" 'Error'
    }
    Write-SelfXLog "Finished with exit code $exitCode." $(if ($exitCode) { 'Error' } else { 'Info' })
    exit $exitCode
}
