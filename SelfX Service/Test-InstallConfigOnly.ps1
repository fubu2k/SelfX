<#
.SYNOPSIS
    Tests Install.ps1 -ConfigOnly: the configuration package replaces only the folder Config of an existing installation.

.DESCRIPTION
    Takes the functions of the mode -ConfigOnly out of Install.ps1 (the script itself is never run) and runs them in a temporary folder with a
    fake installation and fake packages. Commands that change the system are replaced: icacls (rights), the delete helper
    (Invoke-SelfXSafeDelete deletes inside the temporary folder only). Positive tests: the folder Config is exchanged, the new files are
    there, the work folders are gone, a leftover of an interrupted run is cleaned or put back. Negative tests: a full package, an unknown
    entry, a link, a missing or invalid MinCodeVersion, a code version that is too old, a changed list or file, an unlisted file, a
    catalog in the mode Hash, a package without signature in the mode Signature, a missing trust anchor, changed install-time settings,
    a folder that is in use, a failure after the exchange (the old Config comes back). Static checks of the main flow of Install.ps1.
    Files are created only in a temporary folder. Windows PowerShell 5.1:
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test-InstallConfigOnly.ps1

.NOTES
    Name    : Test-InstallConfigOnly.ps1
    Package : SelfX Service
    Context : Packaging test (run by the administrator before building the package; not installed)
    Version : 3.1.10
    Exit code: 0 = all checks passed, 1 = errors found

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    3.1.0    2026-11-27  fubu2k               Initial version (Install.ps1 -ConfigOnly).
    3.1.0    2026-11-28  fubu2k               Signature check of -ConfigOnly: Detection.ps1 at the top is not checked, a Detection.ps1 below Config is
    3.1.0    2026-11-28  fubu2k               Layout of -ConfigOnly: the package of the wizard with Detection.ps1 is accepted, Detection.ps1 is not installed;
                                              a folder named Detection.ps1 and files with similar names are refused
    3.1.1    2026-12-03  fubu2k               R3: refused while an update did not finish (InstallFolder.UpdateOld); Reset-SelfXConfigFolderRights without /T and /C;
                                              Uninstall.ps1 removes the work folders of an interrupted update
    3.1.2    2026-12-03  fubu2k               R3-R: with UpdateDone next to UpdateOld the configuration package runs
    3.1.3    2026-12-04  fubu2k               P7: loads Get-SelfXFileSha256 (SHA256 through .NET instead of Get-FileHash)
    3.1.4    2026-12-04  fubu2k               P7-R1: checksums through Get-SelfXFileSha256 and Import-SelfXSecurityModule at the start (module path of PowerShell 7)
    3.1.5    2026-12-04  fubu2k               R6b, R6b-R4: a folder of Config in use sets the transient flag; the code too old, a changed file of the list, a
                                              wrong signature, a missing or invalid anchor and a configuration refused after the exchange do not (exit code 1)
    3.1.6    2026-12-05  fubu2k               Layout of -ConfigOnly: the folder Licenses with the licence texts is accepted and not installed; an unknown file,
                                              a script, a sub folder or a link in Licenses, a file named Licenses and a Licenses below Config are refused;
                                              the signature check of -ConfigOnly does not count the licence texts
    3.1.7    2026-12-06  fubu2k               F15/F16/F24: the private copy System\Config is exchanged after Config; a missing private copy, one that Users
                                              can read, a failure of the private copy, an interrupted run (SystemConfigOld, SystemConfigStage) and a lock on
                                              Config before System\Config is changed; Uninstall.ps1 removes the private work folders
    3.1.8    2026-12-08  fubu2k               Folders ProgramFiles\SelfXService and ProgramData\SelfXService
    3.1.9    2026-12-13  fubu2k               F24, F34: the delete helper of -ConfigOnly is taken from the private copy System\App (changed and
                                              missing helper there; the public App\SelfXService.exe is not used); the data folder step clears the
                                              transient flag twice
    3.1.10   2026-12-25  fubu2k               The version and the settings of the installation come from the private copy System; the stage folder
                                              gives users no right.
#>
$ErrorActionPreference = 'Stop'
$script:checks = 0
$script:errors = New-Object System.Collections.Generic.List[string]
function Assert-Equal($Actual, $Expected, $Message) {
	$script:checks++
	if ("$Actual" -ne "$Expected") { $script:errors.Add("$Message (expected '$Expected', found '$Actual')") }
}

# Load only the functions, never the rest of Install.ps1.
$tokens = $null
$parseErrors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'Install.ps1'), [ref]$tokens, [ref]$parseErrors)
Assert-Equal @($parseErrors).Count 0 'Install.ps1 parses'
# R6b-R4: the exit code block of Install.ps1 (constants and functions); the flag is cleared before every case (Invoke-Config).
. ([scriptblock]::Create([regex]::Match([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Install.ps1')), '(?s)# SELFX-EXITCODES-BEGIN.*?# SELFX-EXITCODES-END').Value))
$names = 'Test-SelfXFolderInUse', 'Get-SelfXFileSha256', 'Import-SelfXSecurityModule', 'Test-SelfXListPlacement', 'Read-SelfXFileList', 'Open-SelfXFileLimited', 'Get-SelfXPackageToolVersion', 'ConvertTo-SelfXTrustedSignerList', 'Test-SelfXFileSignature', 'Test-SelfXPackageCatalog',
	'ConvertTo-SelfXCodeVersion', 'Get-SelfXConfigMinCodeVersion', 'Test-SelfXConfigPackageLayout', 'Test-SelfXConfigFolder', 'Test-SelfXUnsignedPackageFile', 'Test-SelfXConfigPackageSignatures',
	'Test-SelfXConfigListsMatch', 'Read-SelfXXmlFile', 'Get-SelfXInstallTimeSettings', 'Compare-SelfXInstallTimeSettings', 'Get-SelfXInstalledDeleteHelper',
	'Move-SelfXFolderWithRetry', 'Restore-SelfXInterruptedConfig', 'Install-SelfXConfigFolder', 'Invoke-SelfXConfigOnly', 'Get-SelfXUpdateWorkFolder',
	'Get-SelfXPrivateSecurity', 'Get-SelfXPrivateProblem', 'New-SelfXPrivateFolder', 'Copy-SelfXPrivateFile', 'Copy-SelfXPrivateTree', 'Test-SelfXPrivateTree', 'Copy-SelfXSystemCopy'
foreach ($name in $names) {
	$definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }.GetNewClosure(), $true)
	Assert-Equal ($null -ne $definition) $true "Install.ps1 defines $name"
	if (-not $definition) { $script:errors | ForEach-Object { Write-Output "FAIL: $_" }; exit 1 }
	. ([scriptblock]::Create($definition.Extent.Text))
}
# P7-R1: this process may be Windows PowerShell 5.1 with the module path of PowerShell 7 (CI step of service-ci.yml). Like Install.ps1,
# it loads Microsoft.PowerShell.Security from $PSHOME first; checksums of this test use Get-SelfXFileSha256.
Import-SelfXSecurityModule
# Nothing of the system is changed: the rights and the delete helper are replaced by functions that work inside the temporary folder.
function Reset-SelfXConfigFolderRights { param([string]$Path) If($script:FailReset) { throw 'reset of the rights failed (test)' } }
function Invoke-SelfXSafeDelete {
	param([string]$Exe, [string[]]$Arguments)
	$Target = ($Arguments[0] -replace '^/removetree:', '')
	If($Target -notlike "$script:Root*") { throw "test: delete outside the temporary folder: $Target" }
	If(Test-Path -LiteralPath $Target) { Remove-Item -LiteralPath $Target -Recurse -Force }
}
$script:FailReset = $false
# F15/F16/F24: the private copy System is made with the rights of the installation; this test runs without administrator rights, so
# its own account is added to SYSTEM and the administrators (the parameters for the tests of these functions).
$meSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$privateSids = @('S-1-5-18', 'S-1-5-32-544', $meSid)
$PSDefaultParameterValues['Copy-SelfXSystemCopy:FullControlSids'] = $privateSids
$PSDefaultParameterValues['Invoke-SelfXConfigOnly:PrivateSids'] = $privateSids
# A failure of the private copy after Config was exchanged (the copy of the package into System\Config cannot be written).
$script:FailPrivateCopy = $false
$script:CopyPrivateTree = ${function:Copy-SelfXPrivateTree}
function Copy-SelfXPrivateTree { If($script:FailPrivateCopy) { throw 'the private copy cannot be written (test)' }; & $script:CopyPrivateTree @args }

$script:Root = Join-Path ([IO.Path]::GetTempPath()) ('SelfXConfigOnlyTest_' + [guid]::NewGuid().ToString('N'))
$install = Join-Path $script:Root 'ProgramFiles\SelfXService'
$package = Join-Path $script:Root 'package'

function Get-Sha([string]$Path) { (Get-SelfXFileSha256 -LiteralPath $Path) }
function Write-Json([string]$Path, $Object) { [IO.File]::WriteAllText($Path, ($Object | ConvertTo-Json -Depth 5)) }
function New-ToolConfig([string]$Name = 'SelfX Support', [string]$Desktop = 'False', [string]$Privileges = 'Restricted') {
	return "<?xml version=`"1.0`" encoding=`"utf-8`"?><GUI_Config><Shortcut_Name>$Name</Shortcut_Name><Shortcut_Desktop>$Desktop</Shortcut_Desktop><Shortcut_StartMenu>True</Shortcut_StartMenu><Show_Tray_Icon>True</Show_Tray_Icon><Service_Privileges>$Privileges</Service_Privileges></GUI_Config>"
}
function Write-ConfigFolder([string]$Folder, [hashtable]$Content, [string]$MinCode = '3.1.0', [switch]$WithCatalog) {
	if (Test-Path -LiteralPath $Folder) { Remove-Item -LiteralPath $Folder -Recurse -Force }
	New-Item -ItemType Directory -Path $Folder -Force | Out-Null
	$files = [ordered]@{}
	foreach ($name in ($Content.Keys | Sort-Object)) {
		$path = Join-Path $Folder $name.Replace('/', '\')
		New-Item -ItemType Directory -Path (Split-Path -Parent $path) -Force | Out-Null
		[IO.File]::WriteAllText($path, [string]$Content[$name])
		$files[$name] = Get-Sha $path
	}
	$list = [ordered]@{ ManifestVersion = 1; ConfigRevision = '2026-11-27T10:00:00Z' }
	if ($MinCode) { $list['MinCodeVersion'] = $MinCode }
	$list['Files'] = $files
	Write-Json (Join-Path $Folder 'SelfX.Config.json') $list
	if ($WithCatalog) { [IO.File]::WriteAllText((Join-Path $Folder 'SelfX.Config.cat'), 'catalog') }
}
function Reset-Fixture([string]$InstalledVersion = '3.1.0') {
	if (Test-Path -LiteralPath $script:Root) { Remove-Item -LiteralPath $script:Root -Recurse -Force }
	New-Item -ItemType Directory -Path (Join-Path $install 'App') -Force | Out-Null
	[IO.File]::WriteAllText((Join-Path $install 'App\SelfXService.exe'), 'fake service')
	Write-Json (Join-Path $install 'App\SelfX.Code.json') ([ordered]@{ ManifestVersion = 1; ToolVersion = $InstalledVersion; Files = [ordered]@{ 'SelfXService.exe' = (Get-Sha (Join-Path $install 'App\SelfXService.exe')) } })
	Write-ConfigFolder (Join-Path $install 'Config') @{ 'Tool_Config.xml' = (New-ToolConfig); 'Issues_List.xml' = '<Issues version="old" />'; 'Branding/old.png' = 'old logo' }
	$null = Copy-SelfXSystemCopy -InstallFolder $install
	New-Item -ItemType Directory -Path $package -Force | Out-Null
	[IO.File]::WriteAllText((Join-Path $package 'Install.ps1'), '# package script')
	Write-ConfigFolder (Join-Path $package 'Config') @{ 'Tool_Config.xml' = (New-ToolConfig); 'Issues_List.xml' = '<Issues version="new" />'; 'Branding/new.png' = 'new logo' }
}
$hashAnchor = [pscustomobject]@{ Mode = 'Hash'; Signers = @() }
function Invoke-Config($Anchor = $hashAnchor) {
	$script:SelfXTransientFailure = $false
	try { $null = Invoke-SelfXConfigOnly -PackageFolder $package -InstallFolder $install -Anchor $Anchor -Attempts 2 -DelaySeconds 0 6>$null; return 'accepted' }
	catch { return 'refused: ' + $_.Exception.Message }
}
# The licence texts that the configuration package of the wizard carries in Licenses (the names of Test-SelfXConfigPackageLayout).
$licenceNames = @('LICENSE.md', 'NOTICE.en.md', 'NOTICE.md', 'THIRD-PARTY-NOTICES.txt', 'System.Diagnostics.EventLog.LICENSE.txt',
	'System.ServiceProcess.ServiceController.LICENSE.txt', 'dotnet-runtime.LICENSE.TXT', 'dotnet-runtime.THIRD-PARTY-NOTICES.TXT', 'dotnet-library.LICENSE.txt')
function Write-LicenceFolder([string[]]$Names) {
	$folder = Join-Path $package 'Licenses'
	New-Item -ItemType Directory -Path $folder -Force | Out-Null
	foreach ($name in $Names) { [IO.File]::WriteAllText((Join-Path $folder $name), "licence text $name") }
}
function Get-InstalledText([string]$Name) { [IO.File]::ReadAllText((Join-Path $install ('Config\' + $Name))) }
function Get-PrivateText([string]$Name) { [IO.File]::ReadAllText((Join-Path $install ('System\Config\' + $Name))) }
function Test-NothingChanged([string]$Message) {
	Assert-Equal (Get-InstalledText 'Issues_List.xml') '<Issues version="old" />' "${Message}: Config is unchanged"
	If(Test-Path -LiteralPath (Join-Path $install 'System\Config\Issues_List.xml')) { Assert-Equal (Get-PrivateText 'Issues_List.xml') '<Issues version="old" />' "${Message}: System\Config is unchanged" }
	Assert-Equal ((Test-Path -LiteralPath ($install + '.SystemConfigStage')) -or (Test-Path -LiteralPath ($install + '.SystemConfigOld'))) $false "${Message}: no private work folder is left"
	Assert-Equal (Test-Path -LiteralPath ($install + '.ConfigStage')) $false "${Message}: no stage folder is left"
	Assert-Equal (Test-Path -LiteralPath ($install + '.ConfigOld')) $false "${Message}: no old folder is left"
}

try {
	# ---- the version rule
	foreach ($case in @(@('3.1.0', $true), @('3.1', $true), @('10.20.30.40', $true), @('3', $false), @('3.1.0-beta', $false), @(' 3.1.0', $false), @('3.1.0.1.2', $false), @('3.x', $false), @('', $false), @('300000.1', $false))) {
		Assert-Equal ($null -ne (ConvertTo-SelfXCodeVersion -Text $case[0])) $case[1] "Version text '$($case[0])'"
	}
	Assert-Equal ((ConvertTo-SelfXCodeVersion -Text '3.10.0') -gt (ConvertTo-SelfXCodeVersion -Text '3.9.9')) $true 'Versions are compared as numbers (3.10.0 is newer than 3.9.9)'

	# ---- positive: Hash mode
	Reset-Fixture
	Assert-Equal (Invoke-Config) 'accepted' 'Hash mode: a matching configuration package is accepted'
	Assert-Equal (Get-InstalledText 'Issues_List.xml') '<Issues version="new" />' 'Hash mode: the new Issues_List.xml is installed'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $install 'Config\Branding\new.png')) $true 'Hash mode: the new logo is installed'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $install 'Config\Branding\old.png')) $false 'Hash mode: a file of the old configuration that is not in the package is gone'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $install 'App\SelfXService.exe')) $true 'Hash mode: App is untouched'
	Assert-Equal (Test-Path -LiteralPath ($install + '.ConfigStage')) $false 'Hash mode: the stage folder is removed'
	Assert-Equal (Test-Path -LiteralPath ($install + '.ConfigOld')) $false 'Hash mode: the old folder is removed'
	Assert-Equal (@(Get-ChildItem -LiteralPath $install -Force | ForEach-Object { $_.Name } | Sort-Object) -join ',') 'App,Config,System' 'Hash mode: the install folder holds App, Config and System only'
	Assert-Equal (Invoke-Config) 'accepted' 'Hash mode: the same package can be installed again'

	# ---- F15/F16/F24: the private copy System\Config that the service reads
	Reset-Fixture
	Assert-Equal (Invoke-Config) 'accepted' 'Private copy: accepted'
	Assert-Equal (Get-PrivateText 'Issues_List.xml') '<Issues version="new" />' 'Private copy: System\Config gets the new Issues_List.xml'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $install 'System\Config\Branding\old.png')) $false 'Private copy: a file of the old configuration is gone from System\Config'
	Assert-Equal (Test-SelfXPrivateTree -Path (Join-Path $install 'System') -TrustedSids $privateSids) '' 'Private copy: System is private after the exchange'
	Assert-Equal ((Test-Path -LiteralPath ($install + '.SystemConfigStage')) -or (Test-Path -LiteralPath ($install + '.SystemConfigOld'))) $false 'Private copy: no private work folder is left'
	# The owner is the account of the test, or Administrators when the test runs elevated (CI): it is left out of the trusted identities.
	$systemOwner = (Get-Acl -LiteralPath (Join-Path $install 'System')).GetOwner([Security.Principal.SecurityIdentifier]).Value
	Assert-Equal (Test-SelfXPrivateTree -Path (Join-Path $install 'System') -TrustedSids @($privateSids | Where-Object { $_ -ne $systemOwner })) "the folder itself: its owner is $systemOwner" 'Private copy: an owner outside the trusted identities is refused'
	Reset-Fixture
	Remove-Item -LiteralPath (Join-Path $install 'System') -Recurse -Force
	Assert-Equal ((Invoke-Config) -like 'refused: The private copy System of the installation cannot be used*Install the full package first. Nothing was changed.') $true 'Private copy missing (installation before 3.1.2): refused'
	Test-NothingChanged 'Private copy missing'
	Reset-Fixture
	$file = [IO.FileInfo](Join-Path $install 'System\Config\Issues_List.xml')
	# Only the DACL is read and written (Set-Acl would also write the SACL, which needs SeSecurityPrivilege).
	$sections = [Security.AccessControl.AccessControlSections]::Access
	$acl = $(if ($PSVersionTable.PSEdition -eq 'Desktop') { $file.GetAccessControl($sections) } else { [IO.FileSystemAclExtensions]::GetAccessControl($file, $sections) })
	$acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule((New-Object Security.Principal.SecurityIdentifier('S-1-5-32-545')), 'Read', 'Allow')))
	if ($PSVersionTable.PSEdition -eq 'Desktop') { $file.SetAccessControl($acl) } else { [IO.FileSystemAclExtensions]::SetAccessControl($file, $acl) }
	Assert-Equal ((Invoke-Config) -like 'refused: The private copy System of the installation cannot be used*S-1-5-32-545*') $true 'Private copy readable by Users: refused'
	Test-NothingChanged 'Private copy readable by Users'
	Reset-Fixture
	Move-Item -LiteralPath (Join-Path $install 'System\Config') -Destination ($install + '.SystemConfigOld')
	Assert-Equal (Invoke-Config) 'accepted' 'Private copy: System\Config missing, SystemConfigOld present (run stopped between the renames): put back and updated'
	Assert-Equal (Get-PrivateText 'Issues_List.xml') '<Issues version="new" />' 'Private copy: after the recovery System\Config is new'
	Assert-Equal (Test-Path -LiteralPath ($install + '.SystemConfigOld')) $false 'Private copy: the old private folder is gone'
	Reset-Fixture
	New-Item -ItemType Directory -Path ($install + '.SystemConfigStage\old') -Force | Out-Null
	Assert-Equal (Invoke-Config) 'accepted' 'Private copy: a leftover SystemConfigStage is cleaned, accepted'
	Assert-Equal (Test-Path -LiteralPath ($install + '.SystemConfigStage')) $false 'Private copy: the leftover stage is gone'
	Reset-Fixture
	$script:FailPrivateCopy = $true
	try { $result = Invoke-Config } finally { $script:FailPrivateCopy = $false }
	Assert-Equal ($result -like 'refused: The configuration of the window was replaced, but its private copy for the service (System\Config) was not:*the private copy cannot be written (test)*') $true 'Private copy cannot be written: reported'
	Assert-Equal (Get-PrivateText 'Issues_List.xml') '<Issues version="old" />' 'Private copy cannot be written: System\Config keeps the configuration of before'
	Assert-Equal ((Test-Path -LiteralPath ($install + '.SystemConfigStage')) -or (Test-Path -LiteralPath ($install + '.SystemConfigOld'))) $false 'Private copy cannot be written: no private work folder is left'
	# A user who holds a file of Config open stops the run before System\Config is changed (Config goes first).
	Reset-Fixture
	$lock = [IO.File]::Open((Join-Path $install 'Config\Issues_List.xml'), 'Open', 'Read', 'None')
	try { $null = Invoke-Config } finally { $lock.Dispose() }
	Assert-Equal (Get-PrivateText 'Issues_List.xml') '<Issues version="old" />' 'Private copy: a lock on Config stops the run before System\Config is changed'

	# ---- MinCodeVersion
	Reset-Fixture '3.1.0'
	Write-ConfigFolder (Join-Path $package 'Config') @{ 'Tool_Config.xml' = (New-ToolConfig); 'Issues_List.xml' = '<Issues version="new" />' } -MinCode '3.2.0'
	Assert-Equal (Invoke-Config) 'refused: This configuration needs code version 3.2.0 or newer; installed is 3.1.0. Install the full package first. Nothing was changed.' 'Code too old: refused'
	Assert-Equal (Get-SelfXFailureExitCode) 1 'R6b-R4: MinCodeVersion too new: not transient (exit code 1)'
	Test-NothingChanged 'Code too old'
	Reset-Fixture '3.2.0'
	Write-ConfigFolder (Join-Path $package 'Config') @{ 'Tool_Config.xml' = (New-ToolConfig); 'Issues_List.xml' = '<Issues version="new" />' } -MinCode '3.1.0'
	Assert-Equal (Invoke-Config) 'accepted' 'Newer code than needed: accepted'
	Reset-Fixture
	Write-ConfigFolder (Join-Path $package 'Config') @{ 'Tool_Config.xml' = (New-ToolConfig) } -MinCode ''
	Assert-Equal ((Invoke-Config) -like 'refused: Config\SelfX.Config.json has no valid MinCodeVersion*') $true 'No MinCodeVersion (a list of a full package): refused'
	Test-NothingChanged 'No MinCodeVersion'
	Reset-Fixture
	Write-ConfigFolder (Join-Path $package 'Config') @{ 'Tool_Config.xml' = (New-ToolConfig) } -MinCode '3.1.0-beta'
	Assert-Equal ((Invoke-Config) -like 'refused: Config\SelfX.Config.json has no valid MinCodeVersion*') $true 'MinCodeVersion with a suffix: refused'
	Reset-Fixture '3.1.0-beta'
	Assert-Equal ((Invoke-Config) -like 'refused: The installed code version*cannot be compared*') $true 'Installed version that cannot be compared: refused (fail closed)'

	# ---- the package layout
	Reset-Fixture
	New-Item -ItemType Directory -Path (Join-Path $package 'App') | Out-Null
	Assert-Equal ((Invoke-Config) -like "refused: -ConfigOnly: the package holds 'App': it is a full package*") $true 'Full package (App): refused'
	Test-NothingChanged 'Full package'
	Reset-Fixture
	[IO.File]::WriteAllText((Join-Path $package 'Uninstall.ps1'), '# x')
	Assert-Equal ((Invoke-Config) -like "refused: -ConfigOnly: the package holds 'Uninstall.ps1'*") $true 'Full package (Uninstall.ps1): refused'
	Reset-Fixture
	[IO.File]::WriteAllText((Join-Path $package 'extra.txt'), 'x')
	Assert-Equal ((Invoke-Config) -like "refused: -ConfigOnly: the package holds the unexpected entry 'extra.txt'*") $true 'Unknown entry at the top: refused'
	# Detection.ps1 at the top: the configuration package of the wizard keeps it (Convert-SelfXPackageToConfigOnly); it is neither run nor installed.
	Reset-Fixture
	[IO.File]::WriteAllText((Join-Path $package 'Detection.ps1'), '# detection script of the configuration package')
	Assert-Equal (Invoke-Config) 'accepted' 'Package of the wizard (Install.ps1, Detection.ps1, Config): accepted'
	Assert-Equal (Get-InstalledText 'Issues_List.xml') '<Issues version="new" />' 'Package with Detection.ps1: the new configuration is installed'
	Assert-Equal @(Get-ChildItem -LiteralPath $install -Recurse -Force -Filter 'Detection.ps1').Count 0 'Package with Detection.ps1: Detection.ps1 is not installed'
	Reset-Fixture
	[IO.File]::WriteAllText((Join-Path $package 'DETECTION.PS1'), '# other spelling')
	Assert-Equal (Invoke-Config) 'accepted' 'Detection.ps1 in another case: accepted (Windows compares file names without case)'
	Reset-Fixture
	New-Item -ItemType Directory -Path (Join-Path $package 'Detection.ps1') | Out-Null
	Assert-Equal ((Invoke-Config) -like "refused: -ConfigOnly: the package holds the unexpected entry 'Detection.ps1'*") $true 'A folder named Detection.ps1: refused'
	Test-NothingChanged 'Folder named Detection.ps1'
	foreach ($name in 'Detection2.ps1', 'Detection.ps1.ps1', 'XDetection.ps1', 'Detection.psm1', 'Detection.txt') {
		Reset-Fixture
		[IO.File]::WriteAllText((Join-Path $package $name), '# x')
		Assert-Equal ((Invoke-Config) -like "refused: -ConfigOnly: the package holds the unexpected entry '$name'*") $true "A file with a similar name ($name): refused"
	}
	# Licenses at the top: the licence texts that the configuration package of the wizard carries (Convert-SelfXPackageToConfigOnly);
	# they are neither run nor installed.
	Reset-Fixture
	[IO.File]::WriteAllText((Join-Path $package 'Detection.ps1'), '# detection script of the configuration package')
	Write-LicenceFolder $licenceNames
	Assert-Equal (Invoke-Config) 'accepted' 'Package of the wizard with Licenses (the nine licence texts): accepted'
	Assert-Equal (Get-InstalledText 'Issues_List.xml') '<Issues version="new" />' 'Package with Licenses: the new configuration is installed'
	Assert-Equal (@(Get-ChildItem -LiteralPath $install -Force | ForEach-Object { $_.Name } | Sort-Object) -join ',') 'App,Config,System' 'Package with Licenses: the install folder holds App, Config and System only (Licenses is not installed)'
	Assert-Equal @(Get-ChildItem -LiteralPath $install -Recurse -Force -Filter 'THIRD-PARTY-NOTICES.txt').Count 0 'Package with Licenses: -ConfigOnly copies no licence text into the installation'
	Reset-Fixture
	Write-LicenceFolder @('LICENSE.md', 'third-party-notices.TXT')
	Assert-Equal (Invoke-Config) 'accepted' 'Licenses with a part of the texts, names in another case: accepted (Windows compares file names without case)'
	Reset-Fixture
	Write-LicenceFolder @()
	Assert-Equal (Invoke-Config) 'accepted' 'An empty folder Licenses: accepted (nothing in it is run or installed)'
	foreach ($name in 'evil.ps1', 'LICENSE.md.ps1', 'LICENSE.txt', 'NOTICE.de.md', 'Install.ps1', 'SelfX.Config.json') {
		Reset-Fixture
		Write-LicenceFolder @('LICENSE.md', $name)
		Assert-Equal ((Invoke-Config) -like "refused: -ConfigOnly: the folder Licenses of the package holds the unexpected entry '$name'*") $true "A file with another name in Licenses ($name): refused"
		Test-NothingChanged "Unexpected file $name in Licenses"
	}
	Reset-Fixture
	Write-LicenceFolder @('LICENSE.md')
	New-Item -ItemType Directory -Path (Join-Path $package 'Licenses\LICENSE.md.d') | Out-Null
	Assert-Equal ((Invoke-Config) -like "refused: -ConfigOnly: the folder Licenses of the package holds the unexpected entry 'LICENSE.md.d'*") $true 'A sub folder in Licenses: refused'
	Reset-Fixture
	Write-LicenceFolder @()
	New-Item -ItemType Directory -Path (Join-Path $package 'Licenses\NOTICE.md') | Out-Null
	Assert-Equal ((Invoke-Config) -like "refused: -ConfigOnly: the folder Licenses of the package holds the unexpected entry 'NOTICE.md'*") $true 'A folder with the name of a licence text in Licenses: refused'
	Reset-Fixture
	[IO.File]::WriteAllText((Join-Path $package 'Licenses'), 'not a folder')
	Assert-Equal ((Invoke-Config) -like "refused: -ConfigOnly: the package holds the unexpected entry 'Licenses'*") $true 'A file named Licenses: refused'
	Reset-Fixture
	Write-LicenceFolder @('LICENSE.md')
	$licenceOutside = Join-Path $script:Root 'licence-outside'
	New-Item -ItemType Directory -Path $licenceOutside | Out-Null
	& cmd.exe /c mklink /J ('"' + (Join-Path $package 'Licenses\linked') + '"') ('"' + $licenceOutside + '"') | Out-Null
	Assert-Equal ((Invoke-Config) -like 'refused: -ConfigOnly: the package contains a link*') $true 'A junction in Licenses: refused'
	Test-NothingChanged 'Junction in Licenses'
	[IO.Directory]::Delete((Join-Path $package 'Licenses\linked'))
	# Licenses belongs to the top of the package only: below Config it is a file of the configuration and must be listed.
	Reset-Fixture
	New-Item -ItemType Directory -Path (Join-Path $package 'Config\Licenses') | Out-Null
	[IO.File]::WriteAllText((Join-Path $package 'Config\Licenses\LICENSE.md'), 'licence')
	Assert-Equal ((Invoke-Config) -like 'refused: Config/Licenses/LICENSE.md in the package is not listed in SelfX.Config.json*') $true 'Licenses below Config (not listed): refused'
	Test-NothingChanged 'Licenses below Config'
	Reset-Fixture
	Remove-Item -LiteralPath (Join-Path $package 'Config') -Recurse -Force
	Assert-Equal ((Invoke-Config) -like 'refused: -ConfigOnly: the folder Config is missing*') $true 'No Config folder: refused'
	Reset-Fixture
	$outside = Join-Path $script:Root 'outside'
	New-Item -ItemType Directory -Path $outside | Out-Null
	[IO.File]::WriteAllText((Join-Path $outside 'secret.txt'), 'must stay')
	& cmd.exe /c mklink /J ('"' + (Join-Path $package 'Config\Branding\link') + '"') ('"' + $outside + '"') | Out-Null
	Assert-Equal ((Invoke-Config) -like 'refused: -ConfigOnly: the package contains a link*') $true 'A junction in the package: refused'
	Test-NothingChanged 'Junction'
	Assert-Equal (Test-Path -LiteralPath (Join-Path $outside 'secret.txt')) $true 'Junction: the folder it points to is untouched'

	# ---- the list against the files
	Reset-Fixture
	[IO.File]::WriteAllText((Join-Path $package 'Config\Issues_List.xml'), '<Issues version="manipulated" />')
	Assert-Equal ((Invoke-Config) -like 'refused: Issues_List.xml does not match its SHA256*') $true 'Changed file (hash differs): refused'
	Assert-Equal (Get-SelfXFailureExitCode) 1 'R6b-R4: a changed file of the list: not transient (exit code 1)'
	Test-NothingChanged 'Changed file'
	Reset-Fixture
	[IO.File]::WriteAllText((Join-Path $package 'Config\unlisted.xml'), '<x />')
	Assert-Equal ((Invoke-Config) -like 'refused: Config/unlisted.xml in the package is not listed*') $true 'Unlisted file: refused'
	Reset-Fixture
	Remove-Item -LiteralPath (Join-Path $package 'Config\Branding\new.png')
	Assert-Equal ((Invoke-Config) -like 'refused: Branding/new.png is listed in SelfX.Config.json but missing*') $true 'Listed file missing: refused'
	Reset-Fixture
	Remove-Item -LiteralPath (Join-Path $package 'Config\SelfX.Config.json')
	Assert-Equal ((Invoke-Config) -like 'refused: Config\SelfX.Config.json is missing*') $true 'List missing: refused'
	Reset-Fixture
	Write-ConfigFolder (Join-Path $package 'Config') @{ 'Issues_List.xml' = '<x />' }
	Assert-Equal ((Invoke-Config) -like 'refused: Tool_Config.xml is not listed*') $true 'No Tool_Config.xml: refused'
	Reset-Fixture
	$list = Get-Content -LiteralPath (Join-Path $package 'Config\SelfX.Config.json') -Raw | ConvertFrom-Json
	$list.Files | Add-Member -NotePropertyName 'SelfXService.exe' -NotePropertyValue ('A' * 64)
	Write-Json (Join-Path $package 'Config\SelfX.Config.json') $list
	Assert-Equal ((Invoke-Config) -like 'refused: SelfXService.exe must not be listed in SelfX.Config.json*') $true 'A program in the configuration list: refused'
	Reset-Fixture
	[IO.File]::WriteAllText((Join-Path $package 'Config\SelfX.Config.json'), '{ not json')
	Assert-Equal ((Invoke-Config) -like 'refused: Config\SelfX.Config.json is not valid JSON*' -or (Invoke-Config) -like 'refused: SelfX.Config.json in the package is not valid JSON*') $true 'Invalid JSON: refused'

	# ---- trust modes
	Reset-Fixture
	Write-ConfigFolder (Join-Path $package 'Config') @{ 'Tool_Config.xml' = (New-ToolConfig); 'Issues_List.xml' = '<Issues version="new" />' } -WithCatalog
	Assert-Equal ((Invoke-Config) -like 'refused: Config\SelfX.Config.cat is present in the package but the trust mode of the device is Hash*') $true 'Signed package on a device in the mode Hash: refused'
	Test-NothingChanged 'Catalog in mode Hash'
	Reset-Fixture
	$signatureAnchor = [pscustomobject]@{ Mode = 'Signature'; Signers = @('A' * 40) }
	Assert-Equal ((Invoke-Config $signatureAnchor) -like 'refused: Trust mode Signature: * of * scripts of the package have no valid signature*') $true 'Unsigned package on a device in the mode Signature: refused'
	Assert-Equal (Get-SelfXFailureExitCode) 1 'R6b-R4: a wrong signature: not transient (exit code 1)'
	Test-NothingChanged 'Unsigned package in mode Signature'
	# Detection.ps1 at the top needs no embedded signature (it is neither run nor installed): only Install.ps1 is counted and named.
	[IO.File]::WriteAllText((Join-Path $package 'Detection.ps1'), '# detection')
	try { $null = Test-SelfXConfigPackageSignatures -PackageFolder $package -AllowedThumbprint @('A' * 40); $answer = 'accepted' } catch { $answer = "refused: $($_.Exception.Message)" }
	Assert-Equal ($answer -like 'refused: Trust mode Signature: 1 of 1 scripts*Install.ps1 (NotSigned)*' -and $answer -notlike '*Detection.ps1*') $true "Signature check of -ConfigOnly: Detection.ps1 at the top is not checked, Install.ps1 is ($answer)"
	# The licence texts in Licenses are text files, not scripts: they are not counted (only Install.ps1 is).
	Write-LicenceFolder $licenceNames
	try { $null = Test-SelfXConfigPackageSignatures -PackageFolder $package -AllowedThumbprint @('A' * 40); $answer = 'accepted' } catch { $answer = "refused: $($_.Exception.Message)" }
	Assert-Equal ($answer -like 'refused: Trust mode Signature: 1 of 1 scripts*Install.ps1 (NotSigned)*' -and $answer -notlike '*Licenses*') $true "Signature check of -ConfigOnly: the licence texts are not counted as scripts ($answer)"
	Remove-Item -LiteralPath (Join-Path $package 'Licenses') -Recurse -Force
	New-Item -ItemType Directory -Path (Join-Path $package 'Config\Sub') -Force | Out-Null
	[IO.File]::WriteAllText((Join-Path $package 'Config\Sub\Detection.ps1'), '# not at the top')
	try { $null = Test-SelfXConfigPackageSignatures -PackageFolder $package -AllowedThumbprint @('A' * 40); $answer = 'accepted' } catch { $answer = "refused: $($_.Exception.Message)" }
	Assert-Equal ($answer -like 'refused: Trust mode Signature: 2 of 2 scripts*Config\Sub\Detection.ps1 (NotSigned)*') $true "Signature check of -ConfigOnly: a Detection.ps1 below Config is checked ($answer)"
	Reset-Fixture
	Assert-Equal ((Invoke-Config ([pscustomobject]@{ Mode = 'Signature'; Signers = @() })) -like 'refused: -TrustedSigner is empty*') $true 'Mode Signature with an empty signer list: refused (never "allow all")'
	Assert-Equal ((Invoke-Config $null) -like 'refused: -ConfigOnly needs an installed SelfX with a trust anchor*') $true 'No trust anchor: refused'
	Assert-Equal (Get-SelfXFailureExitCode) 1 'R6b-R4: no trust anchor: not transient (exit code 1)'
	Assert-Equal ((Invoke-Config ([pscustomobject]@{ Mode = 'Other'; Signers = @() })) -like 'refused: The trust anchor of the device has no valid mode*') $true 'Unknown mode in the anchor: refused'
	Assert-Equal (Get-SelfXFailureExitCode) 1 'R6b-R4: an invalid trust anchor: not transient (exit code 1)'

	# ---- settings that only the full package applies
	foreach ($case in @(
		@{ Name = 'Shortcut_Name'; Config = (New-ToolConfig -Name 'Other name') },
		@{ Name = 'Shortcut_Desktop'; Config = (New-ToolConfig -Desktop 'True') },
		@{ Name = 'Service_Privileges'; Config = (New-ToolConfig -Privileges 'Default') })) {
		Reset-Fixture
		Write-ConfigFolder (Join-Path $package 'Config') @{ 'Tool_Config.xml' = $case.Config; 'Issues_List.xml' = '<Issues version="new" />' }
		$result = Invoke-Config
		Assert-Equal ($result -like "refused: These settings are applied only by the full package*$($case.Name)*") $true "Changed $($case.Name): refused"
		Test-NothingChanged "Changed $($case.Name)"
	}
	Reset-Fixture
	Write-ConfigFolder (Join-Path $package 'Config') @{ 'Tool_Config.xml' = ((New-ToolConfig) -replace '<GUI_Config>', '<GUI_Config><Support_Mail>help@example.com</Support_Mail>'); 'Issues_List.xml' = '<Issues version="new" />' }
	Assert-Equal (Invoke-Config) 'accepted' 'A changed setting that the service reads at run time (support mail): accepted'
	Reset-Fixture
	$dtd = '<?xml version="1.0"?><!DOCTYPE GUI_Config [<!ENTITY x "y">]><GUI_Config><Shortcut_Name>&x;</Shortcut_Name></GUI_Config>'
	Write-ConfigFolder (Join-Path $package 'Config') @{ 'Tool_Config.xml' = $dtd; 'Issues_List.xml' = '<Issues version="new" />' }
	Assert-Equal ((Invoke-Config) -like 'refused:*') $true 'Tool_Config.xml with a DTD: refused'
	Test-NothingChanged 'DTD'

	# ---- the installation
	Reset-Fixture
	# F24: the delete helper and its list come from the private copy System\App (users cannot hold them with an oplock).
	Remove-Item -LiteralPath (Join-Path $install 'System\App\SelfXService.exe')
	Assert-Equal ((Invoke-Config) -like 'refused: The installation is incomplete*') $true 'No service program in the private copy: refused'
	Reset-Fixture
	[IO.File]::WriteAllText((Join-Path $install 'System\App\SelfXService.exe'), 'changed program')
	Assert-Equal ((Invoke-Config) -like 'refused: System\App\SelfXService.exe does not match System\App\SelfX.Code.json*') $true 'Delete helper that does not match its list: not used, refused'
	Test-NothingChanged 'Changed delete helper'
	Reset-Fixture
	[IO.File]::WriteAllText((Join-Path $install 'App\SelfXService.exe'), 'changed program')
	Assert-Equal ((Invoke-Config) -like 'refused: App\SelfXService.exe*') $false 'F24: the public App\SelfXService.exe is not used as the delete helper'
	Reset-Fixture
	Remove-Item -LiteralPath (Join-Path $install 'Config') -Recurse -Force
	Assert-Equal ((Invoke-Config) -like 'refused: The folder Config of the installation is missing or a link*') $true 'No installed configuration: refused'
	Reset-Fixture
	Remove-Item -LiteralPath (Join-Path $install 'System\Config\Tool_Config.xml')
	Assert-Equal ((Invoke-Config) -like 'refused: The installation has no System\Config\Tool_Config.xml*') $true 'No installed settings in the private copy: refused'
	Test-NothingChanged 'No installed settings in the private copy'
	# The version and the settings of the installation come from the private copy: a changed or held public file has no effect on the checks.
	Reset-Fixture
	Write-Json (Join-Path $install 'App\SelfX.Code.json') ([ordered]@{ ManifestVersion = 1; ToolVersion = '1.0.0'; Files = [ordered]@{} })
	$lock = [IO.File]::Open((Join-Path $install 'App\SelfX.Code.json'), 'Open', 'Read', 'None')
	try { $result = Invoke-Config } finally { $lock.Dispose() }
	Assert-Equal $result 'accepted' 'App\SelfX.Code.json held by another program: the version is read from the private copy, accepted'

	# ---- work folders of an interrupted run
	Reset-Fixture
	New-Item -ItemType Directory -Path ($install + '.ConfigStage\old') -Force | Out-Null
	[IO.File]::WriteAllText(($install + '.ConfigStage\old\x.txt'), 'x')
	New-Item -ItemType Directory -Path ($install + '.ConfigOld') -Force | Out-Null
	Assert-Equal (Invoke-Config) 'accepted' 'Leftover stage and old folders (Config exists): cleaned, accepted'
	Assert-Equal ((Test-Path -LiteralPath ($install + '.ConfigStage')) -or (Test-Path -LiteralPath ($install + '.ConfigOld'))) $false 'Leftover folders are gone'
	Reset-Fixture
	Move-Item -LiteralPath (Join-Path $install 'Config') -Destination ($install + '.ConfigOld')
	Assert-Equal (Invoke-Config) 'accepted' 'Config missing, old folder present (run stopped between the renames): put back and updated'
	Assert-Equal (Get-InstalledText 'Issues_List.xml') '<Issues version="new" />' 'After the recovery the new configuration is installed'
	Reset-Fixture
	Move-Item -LiteralPath (Join-Path $install 'Config') -Destination ($install + '.ConfigOld')
	Remove-Item -LiteralPath (Join-Path $package 'Config\SelfX.Config.json')
	$null = Invoke-Config
	Assert-Equal (Test-Path -LiteralPath (Join-Path $install 'Config\Tool_Config.xml')) $true 'Config missing and the new package refused: the old configuration is back in place first'

	# ---- a folder that is in use, a failure after the exchange
	Reset-Fixture
	$lock = [IO.File]::Open((Join-Path $install 'Config\Issues_List.xml'), 'Open', 'Read', 'None')
	try { $result = Invoke-Config } finally { $lock.Dispose() }
	Assert-Equal ($result -like 'refused: The folder*is in use and cannot be exchanged*') $true 'A script of Config is open: the exchange is refused after the retries'
	Assert-Equal (Get-SelfXFailureExitCode) 1618 'A script of Config is open: the failure counts as transient (exit code 1618)'
	Test-NothingChanged 'Folder in use'
	Reset-Fixture
	$script:FailReset = $true
	try { $result = Invoke-Config } finally { $script:FailReset = $false }
	Assert-Equal ($result -like 'refused: reset of the rights failed*') $true 'Failure after the exchange: reported'
	Assert-Equal (Get-SelfXFailureExitCode) 1 'R6b-R4: the new configuration refused after the exchange (old one back): not transient (exit code 1)'
	Test-NothingChanged 'Failure after the exchange'
	# The stage folder gives users no right: nobody can hold a file of the new configuration before it is checked and in place.
	Reset-Fixture
	$script:StageSids = ''
	$checkFolder = ${function:Test-SelfXConfigFolder}
	function Test-SelfXConfigFolder {
		param([string]$Folder, [string]$Where, [switch]$SignedPackage)
		If($Folder -like '*.ConfigStage') { $script:StageSids = (@((Get-Acl -LiteralPath $Folder).GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]) | ForEach-Object { $_.IdentityReference.Value }) | Sort-Object -Unique) -join ',' }
		& $checkFolder -Folder $Folder -Where $Where -SignedPackage:$SignedPackage
	}
	try { $result = Invoke-Config } finally { ${function:Test-SelfXConfigFolder} = $checkFolder }
	Assert-Equal "$result|$($script:StageSids)" "accepted|$((@($privateSids) | Sort-Object -Unique) -join ',')" 'ConfigStage: only SYSTEM, Administrators (and the test account) have rights'
	Reset-Fixture
	$script:FailReset = $true
	try { $null = Invoke-Config } finally { $script:FailReset = $false }
	Assert-Equal (Test-Path -LiteralPath (Join-Path $install 'Config\Branding\old.png')) $true 'Failure after the exchange: the old configuration is back'

	# ---- R3: an update that did not finish (InstallFolder.UpdateOld) is finished or undone only by the full package
	Reset-Fixture
	New-Item -ItemType Directory -Path ($install + '.UpdateOld') | Out-Null
	Assert-Equal (Invoke-Config) 'refused: An update of SelfX did not finish on this device. Install the full package first. Nothing was changed.' 'R3: an unfinished update: refused'
	Test-NothingChanged 'Unfinished update'
	# R3-R6: with the mark of a complete update (UpdateDone) the update counts as finished: the configuration package runs.
	New-Item -ItemType Directory -Path ($install + '.UpdateDone') | Out-Null
	Assert-Equal (Invoke-Config) 'accepted' 'R3-R6: UpdateOld with UpdateDone: the configuration package runs'
	Remove-Item -LiteralPath ($install + '.UpdateOld'), ($install + '.UpdateDone') -Recurse -Force
	# ---- the reset of the rights of Config never uses /T (it would follow a junction below Config as SYSTEM) nor /C (errors would be hidden)
	$resetText = ($ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Reset-SelfXConfigFolderRights' }, $true).Extent.Text -split "`r?`n" | Where-Object { $_ -notmatch '^\s*#' }) -join ' '
	Assert-Equal ($resetText -match '(?i)\s/T\b') $false 'Reset-SelfXConfigFolderRights: no /T'
	Assert-Equal ($resetText -match '(?i)\s/C\b') $false 'Reset-SelfXConfigFolderRights: no /C'
	Assert-Equal ($resetText.Contains('/reset /Q')) $true 'Reset-SelfXConfigFolderRights: /reset of the folder Config only'

	# ---- main flow of Install.ps1 (static)
	$installText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Install.ps1'))
	Assert-Equal $installText.Contains('[switch]$ConfigOnly') $true 'Install.ps1 has the switch -ConfigOnly'
	Assert-Equal $installText.Contains("-ConfigOnly cannot be combined with -TrustedSigner or -AllowHashMode") $true '-ConfigOnly refuses -TrustedSigner and -AllowHashMode (the anchor is not changed)'
	$branchStart = $installText.IndexOf('If($ConfigOnly)')
	$branch = $installText.Substring($branchStart, $installText.IndexOf('exit $ConfigOnlyExit') - $branchStart)
	Assert-Equal ($branch -match 'Set-SelfXTrustAnchor|Start-Service|Stop-Service|Restart-Service|New-Service|sc\.exe|Stop-Process') $false 'The -ConfigOnly branch does not touch the service, the anchor or processes'
	Assert-Equal $branch.Contains('Test-SelfXTrustAnchorState') $true 'The -ConfigOnly branch checks the trust anchor for safe rights'
	Assert-Equal ($installText.IndexOf('If($ConfigOnly)') -lt $installText.IndexOf('$TrustMode = Resolve-SelfXTrustMode')) $true 'The -ConfigOnly branch comes before the trust mode of the full installation'
	$uninstallText = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Uninstall.ps1'))
	Assert-Equal ($uninstallText.Contains('.ConfigStage') -and $uninstallText.Contains('.ConfigOld')) $true 'Uninstall.ps1 removes the work folders of an interrupted -ConfigOnly'
	foreach ($suffix in '.SystemConfigStage', '.SystemConfigOld', '.SystemConfigStage.Failed') { Assert-Equal $uninstallText.Contains("'$suffix'") $true "Uninstall.ps1 removes the private work folder $suffix of an interrupted -ConfigOnly" }
	Assert-Equal ($branch.IndexOf('Invoke-SelfXConfigOnly') -ge 0 -or $installText.Contains('Invoke-SelfXConfigOnly -PackageFolder')) $true 'The -ConfigOnly branch runs Invoke-SelfXConfigOnly (with the private copy)'
	foreach ($suffix in '.UpdateStage', '.UpdateOld', '.UpdateDone', '.UpdateFailed') { Assert-Equal $uninstallText.Contains("'$suffix'") $true "R3: Uninstall.ps1 removes the work folder $suffix of an interrupted update" }
}
finally {
	if (Test-Path -LiteralPath $script:Root) { Remove-Item -LiteralPath $script:Root -Recurse -Force -ErrorAction SilentlyContinue }
}

if ($script:errors.Count -gt 0) {
	$script:errors | ForEach-Object { Write-Output "FAIL: $_" }
	Write-Output "$($script:errors.Count) of $($script:checks) checks failed."
	exit 1
}
Write-Output "All $($script:checks) checks passed."
exit 0
