<#
.SYNOPSIS
    Resolves the paths of the configuration files, images and scripts of SelfX (code folder App, configuration folder Config).

.DESCRIPTION
    Dot-sourced by Self_X.ps1, SelfX_Tray.ps1, HealthStatus.ps1, SelfXLog.ps1 and SelfX_Device_CollectLogs.ps1. Windows PowerShell 5.1
    and PowerShell 7. Pure path functions: nothing is changed on the device.

    Layout of an installation (%ProgramFiles%\SelfXService):
      App\     the code: programs, libraries, scripts of the project, bundled language files, default images, SelfX.Code.json
      Config\  the configuration: Tool_Config.xml, Issues_List.xml, Health_Config.xml, Ticket_Config.xml, Network_Test_Config.xml,
               Branding\, own scripts (Scripts_to_run, HealthChecks), own language files (Languages) and text overrides (Texts) of the
               company, SelfX.Config.json
    The configuration folder is the folder Config next to the code folder when the code folder is named App. Otherwise (the folder
    Sources of the repository, a flat test folder) the configuration is in the code folder itself. No environment variable, registry
    value or other input that a user can set takes part in this decision: both folders are protected by Install.ps1 (users can only
    read and execute).

    Rules:
      - Get-SelfXConfigPath accepts only relative names that are allowed in SelfX.Config.json (same placement rule as Install.ps1,
        tools\SelfXPackage.Common.ps1 and the service); a rooted path, a UNC path, a drive, '.', '..' or any other character
        throws. The result always lies below the configuration folder.
      - Get-SelfXImagePath: a value that starts with Branding\ is a configuration file (Config\Branding); another relative value is
        a default image of the code (App); a rooted value is used as it is (as before; Tool_Config.xml can only be changed by
        administrators). A relative value that leaves its folder gives $null.
      - Resolve-SelfXScriptPath: a script of the project (App\Scripts_to_run or App\HealthChecks) wins. An own script of the
        company (Config\Scripts_to_run or Config\HealthChecks) is used only when it is listed in Config\SelfX.Config.json with the
        SHA256 that the file has now, and when neither the file nor its folder is a link. This check does not depend on
        Service_FileCheck (Audit), so an unlisted or changed own script is never started.

.NOTES
    Name    : SelfXPaths.ps1
    Package : SelfX Service
    Context : User and System, dot-sourced
    Version : 3.1.3
    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               Initial version: one resolver for the folders App and Config
    3.1.0    2026-11-27  fubu2k               Text overrides: Texts/<culture>.xml is a configuration file; Get-SelfXTextOverrideFolder
    3.1.0    2026-11-29  fubu2k               Settings file Assist_Config.xml in the list of the configuration files
    3.1.0    2026-11-29  fubu2k               On-premises AI interface removed: Assist_Config.xml is no longer in the list
    3.1.1    2026-12-08  fubu2k               Comments only: folders ProgramFiles\SelfXService and ProgramData\SelfXService
    3.1.2    2026-12-13  fubu2k               F34: Get-SelfXDataRoot (block SELFX-DATAROOT): the data folder ProgramData\SelfXService or the fallback
                                              that Install.ps1 published in the protected service key
    3.1.3    2026-12-13  fubu2k               F34: Get-SelfXLogDataRoot: the name of Get-SelfXDataRoot below %ProgramData% for the logs and reports of
                                              the window and the scripts (as before F34)
#>

# The settings files of SelfX (same list as Install.ps1, tools\SelfXPackage.Common.ps1 and SelfXService.cs).
$Script:SelfXConfigFileNames = @('Health_Config.xml', 'Issues_List.xml', 'Network_Test_Config.xml', 'Ticket_Config.xml', 'Tool_Config.xml')

function Get-SelfXCodeRoot {
	# The code folder: the folder of this file (App on a device, Sources in the repository), or the given folder.
	param([string]$CodeRoot = '')
	If([string]::IsNullOrWhiteSpace($CodeRoot)) { $CodeRoot = $Script:SelfXPathsRoot }
	If([string]::IsNullOrWhiteSpace($CodeRoot)) { throw 'The code folder of SelfX is not known.' }
	Return [IO.Path]::GetFullPath($CodeRoot).TrimEnd('\')
}

function Get-SelfXConfigRoot {
	# The configuration folder: <parent>\Config when the code folder is named App, otherwise the code folder itself.
	param([string]$CodeRoot = '')
	$Code = Get-SelfXCodeRoot -CodeRoot $CodeRoot
	If([IO.Path]::GetFileName($Code) -ieq 'App')
	{
		$Parent = [IO.Path]::GetDirectoryName($Code)
		If([string]::IsNullOrEmpty($Parent)) { throw 'The folder App has no parent folder.' }
		Return (Join-Path $Parent 'Config')
	}
	Return $Code
}

function Test-SelfXSplitLayout {
	# True when code and configuration are in two folders (App and Config).
	param([string]$CodeRoot = '')
	Return ((Get-SelfXConfigRoot -CodeRoot $CodeRoot) -ne (Get-SelfXCodeRoot -CodeRoot $CodeRoot))
}

function Test-SelfXConfigFileName {
	# May this relative name be used below the configuration folder? Same rule as the configuration list (SelfX.Config.json):
	# a settings file, a file below Branding, an own script in Scripts_to_run or HealthChecks, an own language file or a text override.
	param([string]$Name)
	If([string]::IsNullOrEmpty($Name)) { return $false }
	$Relative = $Name.Replace('\', '/')
	If($Relative -notmatch '^[A-Za-z0-9_][A-Za-z0-9_ .()\-]*(/[A-Za-z0-9_][A-Za-z0-9_ .()\-]*)*\z' -or $Relative -match '(^|/)\.\.?(/|$)') { return $false }
	If($Script:SelfXConfigFileNames -contains $Relative) { return $true }
	If($Relative -match '^Branding/.+') { return $true }
	If($Relative -match '^(Scripts_to_run|HealthChecks)/[A-Za-z0-9._-]+\.ps1\z') { return $true }
	If($Relative -match '^Languages/[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}\.xml\z') { return $true }
	If($Relative -match '^Texts/[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,2}\.xml\z') { return $true }
	Return $false
}

function Get-SelfXConfigPath {
	# Full path of a configuration file, for example Get-SelfXConfigPath Tool_Config.xml or Get-SelfXConfigPath Branding\logo.png.
	# Throws for a name that is not allowed (fail closed); the file need not exist.
	param(
		[Parameter(Mandatory = $true)][string]$Name,
		[string]$CodeRoot = ''
	)
	If(-not (Test-SelfXConfigFileName -Name $Name)) { throw "'$Name' is not a configuration file of SelfX." }
	$Root = Get-SelfXConfigRoot -CodeRoot $CodeRoot
	$Full = [IO.Path]::GetFullPath((Join-Path $Root $Name.Replace('/', '\')))
	If(-not $Full.StartsWith($Root + '\', [StringComparison]::OrdinalIgnoreCase)) { throw "'$Name' is outside the configuration folder." }
	Return $Full
}

function Get-SelfXImagePath {
	# Path of an image named in Tool_Config.xml (Brand_Logo, Brand_Icon, About_Logo). Branding\... = configuration folder,
	# another relative value = code folder (default images), a rooted value is used as it is. $null for an empty value or a
	# relative value that is not allowed.
	param(
		[string]$Value,
		[string]$CodeRoot = ''
	)
	$Text = "$Value".Trim()
	If($Text -eq '') { return $null }
	If([IO.Path]::IsPathRooted($Text)) { return $Text }
	If($Text -match '^Branding[\\/]')
	{
		Try { return (Get-SelfXConfigPath -Name $Text -CodeRoot $CodeRoot) } Catch { return $null }
	}
	$Relative = $Text.Replace('\', '/')
	If($Relative -notmatch '^[A-Za-z0-9_][A-Za-z0-9_ .()\-]*(/[A-Za-z0-9_][A-Za-z0-9_ .()\-]*)*\z' -or $Relative -match '(^|/)\.\.?(/|$)') { return $null }
	$Root = Get-SelfXCodeRoot -CodeRoot $CodeRoot
	$Full = [IO.Path]::GetFullPath((Join-Path $Root $Relative.Replace('/', '\')))
	If(-not $Full.StartsWith($Root + '\', [StringComparison]::OrdinalIgnoreCase)) { return $null }
	Return $Full
}

function Get-SelfXLanguageFolders {
	# Folders with language files: the bundled files of the code first, then own files of the company (only in the layout App/Config).
	param([string]$CodeRoot = '')
	$Folders = @(Join-Path (Get-SelfXCodeRoot -CodeRoot $CodeRoot) 'Languages')
	If(Test-SelfXSplitLayout -CodeRoot $CodeRoot) { $Folders += (Join-Path (Get-SelfXConfigRoot -CodeRoot $CodeRoot) 'Languages') }
	Return ,([string[]]$Folders)
}

function Get-SelfXTextOverrideFolder {
	# Folder with the optional text overrides of the company (Texts\<culture>.xml): Config\Texts. The folder need not exist. The files
	# are read by Initialize-SelfXLanguage (Localization.ps1), which accepts only culture names as file names.
	param([string]$CodeRoot = '')
	Return (Join-Path (Get-SelfXConfigRoot -CodeRoot $CodeRoot) 'Texts')
}

function Test-SelfXConfigListed {
	# True when the configuration file is listed in SelfX.Config.json of the configuration folder with the SHA256 it has now. False
	# for a missing, broken or unknown list, a missing entry, a different hash and a link at the file or at a folder below the
	# configuration folder (fail closed).
	param(
		[Parameter(Mandatory = $true)][string]$Name,
		[string]$CodeRoot = ''
	)
	Try
	{
		$Path = Get-SelfXConfigPath -Name $Name -CodeRoot $CodeRoot
		$Root = Get-SelfXConfigRoot -CodeRoot $CodeRoot
		$ListPath = Join-Path $Root 'SelfX.Config.json'
		If(-not (Test-Path -LiteralPath $ListPath -PathType Leaf) -or -not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $false }
		$Item = Get-Item -LiteralPath $Path -Force
		While($Item -and ($Item.FullName.TrimEnd('\').Length -ge $Root.Length))
		{
			If($Item.Attributes -band [IO.FileAttributes]::ReparsePoint) { return $false }
			$Item = $(If($Item -is [IO.FileInfo]) { $Item.Directory } Else { $Item.Parent })
		}
		If((Get-Item -LiteralPath $ListPath -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { return $false }
		$List = Get-Content -LiteralPath $ListPath -Raw | ConvertFrom-Json
		If(-not $List -or "$($List.ManifestVersion)" -ne '1' -or -not $List.Files) { return $false }
		$Key = $Name.Replace('\', '/')
		$Expected = $null
		ForEach($Property in @($List.Files.PSObject.Properties)) { If($Property.Name -ceq $Key) { $Expected = "$($Property.Value)" } }
		If($Expected -notmatch '^[0-9A-Fa-f]{64}\z') { return $false }
		Return ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -eq $Expected.ToUpperInvariant())
	}
	Catch { return $false }
}

function Resolve-SelfXScriptPath {
	# Full path of a script named in the catalog or in Health_Config.xml, or $null when it may not be started.
	# Folder is Scripts_to_run or HealthChecks; FileName is a plain file name. The script of the project (code folder) wins; an own
	# script of the company (configuration folder) only counts when Test-SelfXConfigListed accepts it.
	param(
		[Parameter(Mandatory = $true)][ValidateSet('Scripts_to_run', 'HealthChecks')][string]$Folder,
		[Parameter(Mandatory = $true)][string]$FileName,
		[string]$CodeRoot = ''
	)
	If($FileName -notmatch '^[A-Za-z0-9_-][A-Za-z0-9_.-]{0,90}\.ps1\z' -or $FileName.Contains('..')) { return $null }
	$Code = Get-SelfXCodeRoot -CodeRoot $CodeRoot
	$CodePath = Join-Path (Join-Path $Code $Folder) $FileName
	If(Test-Path -LiteralPath $CodePath -PathType Leaf) { return $CodePath }
	If(-not (Test-SelfXSplitLayout -CodeRoot $CodeRoot)) { return $null }
	$Name = "$Folder/$FileName"
	If(Test-SelfXConfigListed -Name $Name -CodeRoot $CodeRoot) { return (Get-SelfXConfigPath -Name $Name -CodeRoot $CodeRoot) }
	Return $null
}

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

function Get-SelfXLogDataRoot {
	# The data folder for the logs and reports that the window, the status icon and the scripts write and read: the name of
	# Get-SelfXDataRoot (SelfXService or the published fallback) below the folder that %ProgramData% names, as SelfXLog.ps1 did before
	# F34 (the tests point ProgramData to a test folder). A process of a user can change its own variables anyway; the service starts its
	# scripts with its own environment. SYSTEM code that judges the folder uses Get-SelfXDataRoot.
	return (Join-Path $env:ProgramData (Split-Path -Leaf (Get-SelfXDataRoot)))
}

$Script:SelfXPathsRoot = $PSScriptRoot
